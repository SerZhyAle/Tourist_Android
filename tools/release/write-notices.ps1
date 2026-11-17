#requires -Version 7.0
<#
.SYNOPSIS
    Writes THIRD-PARTY-NOTICES.txt into the assets of the phone and the watch app (canon invariant 12), from the components
    Gradle resolves for their release builds.

.DESCRIPTION
    For each module it runs `gradlew -q :<module>:dependencies --configuration <variant>ReleaseRuntimeClasspath` for the
    store and the noLegal variant, takes the union of the resolved coordinates (constraint and not-resolved lines are left
    out, project modules are this product's own code), names each component's license from the group table below, and
    writes <module>/src/main/assets/THIRD-PARTY-NOTICES.txt: the component list, then the full text of the Apache License
    2.0 (tools/release/licenses/Apache-2.0.txt) and the address of the Android Software Development Kit License.

    The pre-flight's `notices` row reads the file inside every package; the `notices-review` row stays a manual reading of
    the result. A group missing from the table stops the script (exit 1) and names the coordinate, so a new dependency
    gets its license written down on purpose, never guessed. The watch face carries its font notices in its own
    res/raw/third_party_notices.txt and has no code to list.

    Release tier: it runs Gradle (TESTING_AND_QA section 2). Run it at the release after a dependency change, and commit
    the files with the candidate.

    Exit codes: 0 written (or, with -Check, current); 1 a group has no license in the table, or with -Check a file is
    stale; 2 could not run.

.PARAMETER Module
    The modules to write; default phone and wear.
.PARAMETER Check
    Compare instead of writing: exit 1 when a file differs from what would be written.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string[]] $Module = @('phone', 'wear'),
    [switch] $Check
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$gradlew = Join-Path $root 'gradlew.bat'
$apacheFile = Join-Path $PSScriptRoot 'licenses\Apache-2.0.txt'
$variants = @('store', 'noLegal')

$apache = 'Apache License 2.0'
$androidSdk = 'Android Software Development Kit License'
# Group prefix -> license, as each project's own POM declares it. Longest prefix wins.
$licenseByGroup = [ordered]@{
    'androidx.'                 = $apache
    'com.google.accompanist'    = $apache
    'com.google.android.gms'    = $androidSdk
    'com.google.android.material' = $apache
    'com.google.code.findbugs'  = $apache
    'com.google.code.gson'      = $apache
    'com.google.dagger'         = $apache
    'com.google.errorprone'     = $apache
    'com.google.guava'          = $apache
    'com.jakewharton.timber'    = $apache
    'com.squareup.okhttp3'      = $apache
    'com.squareup.okio'         = $apache
    'jakarta.inject'            = $apache
    'javax.inject'              = $apache
    'org.jetbrains'             = $apache
    'org.jspecify'              = $apache
}

function Get-License([string] $group) {
    $hit = $licenseByGroup.Keys | Where-Object { $group -eq $_.TrimEnd('.') -or $group.StartsWith($_.TrimEnd('.') + '.') -or ($_.EndsWith('.') -and $group.StartsWith($_)) } |
        Sort-Object Length -Descending | Select-Object -First 1
    if ($hit) { return $licenseByGroup[$hit] }
    return $null
}

try {
    if (-not (Test-Path -LiteralPath $gradlew)) { throw "no gradlew.bat at $root" }
    if (-not (Test-Path -LiteralPath $apacheFile)) { throw "no license text at $apacheFile" }
    $apacheText = (Get-Content -LiteralPath $apacheFile -Raw -Encoding UTF8).Replace("`r`n", "`n").TrimEnd("`n")
} catch { Write-Host "write-notices: could not run: $($_.Exception.Message)"; exit 2 }

$failed = 0
$stale = 0
foreach ($m in $Module) {
    $coords = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($v in $variants) {
        $config = "${v}ReleaseRuntimeClasspath"
        Push-Location $root
        try { $lines = @(& $gradlew -q ":${m}:dependencies" --configuration $config --console=plain 2>&1 | ForEach-Object { "$_" }) }
        finally { Pop-Location }
        if ($LASTEXITCODE -ne 0) { Write-Host "write-notices: could not run: gradle :${m}:dependencies $config exit $LASTEXITCODE"; exit 2 }
        foreach ($line in $lines) {
            if ($line -match '\((c|n)\)\s*$') { continue }
            if ($line -notmatch '--- ([\w.\-]+):([\w.\-]+):([\w.\-+]+)(?:\s+->\s+([\w.\-+]+))?') { continue }
            $version = if ($Matches[4]) { $Matches[4] } else { $Matches[3] }
            [void]$coords.Add("$($Matches[1]):$($Matches[2]):$version")
        }
    }
    if ($coords.Count -eq 0) { Write-Host "write-notices: could not run: no component resolved for $m"; exit 2 }

    $rows = foreach ($c in $coords) {
        $license = Get-License ($c.Split(':')[0])
        if (-not $license) { Write-Host "write-notices: $m - no license in the group table for $c"; $failed++; continue }
        "  $c - $license"
    }
    if ($failed) { continue }

    $text = @(
        'Tourist - third-party notices'
        ''
        "The $(if ($m -eq 'wear') { 'Wear OS' } else { 'phone' }) app of Tourist bundles the open-source components below, as Gradle resolves them for"
        'its release builds. Each component is distributed under the license named next to it. The full text of the'
        'Apache License 2.0 follows the list; the Android Software Development Kit License is published at'
        'https://developer.android.com/studio/terms. Native libraries in this package come from the AndroidX components'
        'listed here.'
        ''
        "Components ($($coords.Count))"
        ''
    ) + @($rows) + @(
        ''
        '--------------------------------------------------------------------------------'
        ''
        $apacheText
    )
    $content = ($text -join "`n") + "`n"
    $target = Join-Path $root "$m\src\main\assets\THIRD-PARTY-NOTICES.txt"
    if ($Check) {
        $now = if (Test-Path -LiteralPath $target) { (Get-Content -LiteralPath $target -Raw -Encoding UTF8) } else { '' }
        if ($now -ne $content) { Write-Host "write-notices: STALE $m ($target)"; $stale++ } else { Write-Host "write-notices: current $m ($($coords.Count) components)" }
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        [System.IO.File]::WriteAllText($target, $content, [System.Text.UTF8Encoding]::new($false))
        Write-Host "write-notices: wrote $m ($($coords.Count) components) -> $target"
    }
}
if ($failed) { Write-Host "write-notices: FAIL ($failed component(s) with no license in the table)"; exit 1 }
if ($stale) { Write-Host "write-notices: FAIL ($stale stale file(s))"; exit 1 }
Write-Host "write-notices: $(if ($Check) { 'PASS' } else { 'done' })"
exit 0
