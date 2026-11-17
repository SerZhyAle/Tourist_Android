#requires -Version 7.0
<#
.SYNOPSIS
    Static family-look comparison of this product with FastMediaSorter (S0048). Read-only on both trees.

.DESCRIPTION
    Two sections, one verdict word per file; nothing is written and nothing is built.

      Resources - every phone resource file of the families layout, layout-land, drawable, menu, color, xml and
                  mipmap-anydpi-v26 against the file of the same name in FastMediaSorter's app_v2 module.
                  SAME      identical once the package and style names are renamed, XML comments removed and
                            whitespace folded
                  DIFFERS   the content differs; -Show <res/dir/file.xml> prints the changed lines
                  NO-COUNTERPART  FastMediaSorter has no file of that name
      Palette   - values/colors.xml and values-night/colors.xml compared by colour name.
      Ledger    - every ported file under a ui/ folder (phone and wear) against its source named by the port
                  ledger, with the package renamed and comments, imports and blank lines removed.

    It proves source properties only: a SAME file is not a rendered capture. The captures are the release's
    (tools/ui/run-ui-contracts.ps1, tools/help/capture-help.ps1). docs/ui/FAMILY_LOOK.md holds the
    classification of every DIFFERS and NO-COUNTERPART row; a change of the counts printed here is the signal
    to re-read it.

    Exit code: 0 reading printed; 2 the FastMediaSorter tree is absent or a file is unreadable.

.PARAMETER Show
    A path relative to phone/src/main (for example res/layout/activity_sos.xml): print its changed lines
    (T+ added or changed here, F- as FastMediaSorter has it) instead of the summary.
.PARAMETER SourceRoot
    FastMediaSorter root; defaults to $env:TOURIST_FMS_ROOT, then P:\ANDROID\FastMediaSorter_mob_v2.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Show,
    [string] $SourceRoot
)

$ErrorActionPreference = 'Stop'
trap { Write-Host "compare-family-look: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $SourceRoot) { $SourceRoot = if ($env:TOURIST_FMS_ROOT) { $env:TOURIST_FMS_ROOT } else { 'P:\ANDROID\FastMediaSorter_mob_v2' } }
$mine = Join-Path $root 'phone\src\main'
$theirs = Join-Path $SourceRoot 'app_v2\src\main'
if (-not (Test-Path -LiteralPath $theirs)) { throw "No FastMediaSorter app_v2 tree at $theirs." }

function Read-Text([string] $path) { [IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n" }

function ConvertTo-Lines([string] $path, [string] $kind) {
    $t = Read-Text $path
    $t = $t -replace 'com\.sza\.tourist', 'com.sza.fastmediasorter'
    $t = $t -replace '(Widget|Theme)\.Tourist', '$1.FastMediaSorter'
    if ($kind -eq 'xml') { $t = [regex]::Replace($t, '<!--.*?-->', '', 'Singleline') }
    else {
        $t = [regex]::Replace($t, '/\*.*?\*/', '', 'Singleline')
        $t = ($t -split "`n" | Where-Object { $_ -notmatch '^\s*(import |//)' }) -join "`n"
    }
    @($t -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Get-Verdict([string] $mineFile, [string] $theirFile, [string] $kind) {
    if (-not (Test-Path -LiteralPath $theirFile)) { return @{ Word = 'NO-COUNTERPART'; Count = 0 } }
    $a = ConvertTo-Lines $mineFile $kind
    $b = ConvertTo-Lines $theirFile $kind
    $d = @(Compare-Object $b $a -SyncWindow 3)
    if ($d.Count -eq 0) { return @{ Word = 'SAME'; Count = 0 } }
    @{ Word = 'DIFFERS'; Count = $d.Count }
}

if ($Show) {
    $rel = $Show -replace '/', '\'
    $kind = if ($rel -like '*.xml') { 'xml' } else { 'kt' }
    $a = ConvertTo-Lines (Join-Path $mine $rel) $kind
    $b = ConvertTo-Lines (Join-Path $theirs $rel) $kind
    Compare-Object $b $a -SyncWindow 3 | ForEach-Object { '{0} {1}' -f $(if ($_.SideIndicator -eq '=>') { 'T+' } else { 'F-' }), $_.InputObject }
    exit 0
}

$total = @{ SAME = 0; DIFFERS = 0; 'NO-COUNTERPART' = 0 }
Write-Host '== Resources (phone/src/main/res against app_v2/src/main/res)'
foreach ($dir in 'layout', 'layout-land', 'drawable', 'menu', 'color', 'xml', 'mipmap-anydpi-v26') {
    $d = Join-Path $mine "res\$dir"
    if (-not (Test-Path -LiteralPath $d)) { continue }
    foreach ($f in Get-ChildItem -LiteralPath $d -File -Filter '*.xml' | Sort-Object Name) {
        $v = Get-Verdict $f.FullName (Join-Path $theirs "res\$dir\$($f.Name)") 'xml'
        $total[$v.Word]++
        if ($v.Word -ne 'SAME') { '{0,-15} res/{1}/{2}{3}' -f $v.Word, $dir, $f.Name, $(if ($v.Count) { "  ($($v.Count) lines)" }) | Write-Host }
    }
}
Write-Host ("resources: SAME {0} | DIFFERS {1} | NO-COUNTERPART {2}" -f $total.SAME, $total.DIFFERS, $total.'NO-COUNTERPART')

Write-Host '== Palette (colour name -> value)'
foreach ($rel in 'values\colors.xml', 'values-night\colors.xml') {
    $load = {
        param($p)
        $h = @{}
        ([xml](Read-Text $p)).resources.color | ForEach-Object { if ($_.name) { $h[$_.name] = $_.InnerText.Trim() } }
        $h
    }
    $a = & $load (Join-Path $mine "res\$rel"); $b = & $load (Join-Path $theirs "res\$rel")
    $same = @($a.Keys | Where-Object { $b.ContainsKey($_) -and $a[$_] -eq $b[$_] }).Count
    $diff = @($a.Keys | Where-Object { $b.ContainsKey($_) -and $a[$_] -ne $b[$_] } | Sort-Object)
    $only = @($a.Keys | Where-Object { -not $b.ContainsKey($_) } | Sort-Object)
    Write-Host ("{0}: same value {1} | differing value {2} | only here {3}" -f $rel, $same, $diff.Count, $only.Count)
    $diff | ForEach-Object { Write-Host ("  differs   {0}: here {1}, FastMediaSorter {2}" -f $_, $a[$_], $b[$_]) }
    $only | ForEach-Object { Write-Host ("  only here {0} = {1}" -f $_, $a[$_]) }
}

Write-Host '== Ledger (ported files under ui/, package renamed, comments and imports removed)'
$rows = Get-Content -LiteralPath (Join-Path $root 'docs\port-ledger.jsonl') -Encoding utf8 | ForEach-Object { $_ | ConvertFrom-Json }
$same = 0; $differs = 0
foreach ($r in $rows) {
    if ($r.destination -notmatch '/ui/' -or $r.destination -match '/src/test' -or $r.destination -notlike '*.kt') { continue }
    $dest = Join-Path $root ($r.destination -replace '/', '\')
    $src = Join-Path $SourceRoot ($r.source -replace '/', '\')
    if (-not (Test-Path -LiteralPath $dest) -or -not (Test-Path -LiteralPath $src)) { Write-Host "MISSING         $($r.destination)"; continue }
    $v = Get-Verdict $dest $src 'kt'
    if ($v.Word -eq 'SAME') { $same++ } else { $differs++; Write-Host ('DIFFERS         {0}  ({1} lines)' -f $r.destination, $v.Count) }
}
Write-Host ("ledger ui files: SAME {0} | DIFFERS {1}" -f $same, $differs)
exit 0
