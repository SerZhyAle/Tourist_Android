#requires -Version 7.0
<#
.SYNOPSIS
    Checks the source-level unified UI invariants. Does not claim rendered conformance.+.DESCRIPTION
    Exit 0 PASS, 1 FAIL. Run before the device matrix; no Gradle or device is needed.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$main = Join-Path $root 'phone/src/main'
$issues = [Collections.Generic.List[string]]::new()
$android = 'http://schemas.android.com/apk/res/android'
$buttons = 0
$switches = 0
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $main 'res') -Recurse -Filter '*.xml') {
    $xml = [xml](Get-Content -LiteralPath $file.FullName -Raw)
    foreach ($node in $xml.SelectNodes('//com.google.android.material.button.MaterialButton')) {
        $buttons++
        $width = $node.GetAttribute('layout_width', $android)
        if ($width -notin @('wrap_content', '@dimen/touch_target_min_height')) {
            $issues.Add("$($file.Name): command has non-content width $width")
        }
        if ($node.GetAttribute('layout_weight', $android)) { $issues.Add("$($file.Name): weighted command") }
    }
    $switches += $xml.SelectNodes('//com.sza.tourist.ui.common.widget.SettingsToggleRow').Count
    if ($xml.SelectNodes('//com.sza.tourist.ui.common.widget.SettingsCheckboxRow').Count) { $issues.Add("$($file.Name): retired checkbox row") }
}
# SettingsToggleRow nodes in res: 4 before S0070; +1 for the counter's landscape twin (layout-land/activity_tourist_counter.xml, S0070).
if ($buttons -eq 0 -or $switches -ne 5) { $issues.Add("Unexpected surface count: buttons=$buttons switches=$switches") }
$localeConfigPath = Join-Path $main 'res/xml/locales_config.xml'
$localeConfigXml = [xml](Get-Content -LiteralPath $localeConfigPath -Raw -Encoding UTF8)
$declaredTags = @($localeConfigXml.SelectNodes('//locale') | ForEach-Object { $_.GetAttribute('name', $android) } | Where-Object { $_ })
$localeDirs = @($declaredTags | ForEach-Object {
    if ($_ -eq 'en') { 'values' }
    elseif ($_ -match '^([a-z]{2,3})-([A-Za-z0-9]+)$') { "values-b+$($Matches[1])+$($Matches[2])" }
    else { "values-$_" }
})
if ($localeDirs.Count -lt 13 -or $localeDirs -notcontains 'values') {
    $issues.Add("locales_config.xml declared $($localeDirs.Count) locale(s); expected all 13")
}
$localeKeys = @{}
foreach ($locale in $localeDirs) {
    $tablePath = Join-Path $main "res/$locale/strings.xml"
    if (-not (Test-Path -LiteralPath $tablePath -PathType Leaf)) {
        $issues.Add("${locale}: missing strings.xml")
        continue
    }
    $xml = [xml](Get-Content -LiteralPath $tablePath -Raw -Encoding UTF8)
    $keys = @($xml.resources.string | ForEach-Object { $_.name })
    $duplicates = @($keys | Group-Object | Where-Object Count -gt 1)
    if ($duplicates.Count) { $issues.Add("${locale}: duplicate string keys") }
    $localeKeys[$locale] = @($keys | Where-Object { $_ -match '^(settings_|group_state_)' } | Sort-Object)
}
foreach ($locale in ($localeDirs | Where-Object { $_ -ne 'values' })) {
    if ($localeKeys.ContainsKey($locale) -and (Compare-Object $localeKeys.values $localeKeys[$locale])) { $issues.Add("${locale}: settings locale parity differs") }
}
$map = Get-Content -LiteralPath (Join-Path $main 'assets/help/help-map.json') -Raw | ConvertFrom-Json
if (@($map.surfaces | Where-Object id -eq 'settings').Count -ne 1) { $issues.Add('Settings help map entry missing or duplicated') }
$face = [xml](Get-Content -LiteralPath (Join-Path $root 'watchface/src/main/AndroidManifest.xml') -Raw)
if ($face.SelectNodes('//activity').Count) { $issues.Add('Watch-face configuration activity requires a new inventory review') }
foreach ($issue in $issues) { Write-Host "FAIL: $issue" }
Write-Host "Checked $buttons XML command buttons, $switches boolean switch rows, $($localeDirs.Count) declared locales and watch-face applicability."
Write-Host "unified-ui-source: $(if ($issues.Count) { 'FAIL' } else { 'PASS' })"
exit $(if ($issues.Count) { 1 } else { 0 })
