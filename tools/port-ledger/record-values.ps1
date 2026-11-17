#requires -Version 7.0
<#
.SYNOPSIS
    Writes the anchors of the value-table key watch (docs/port-values.jsonl, S0071); never typed by hand.

.DESCRIPTION
    Three forms, each computing the hash from the FastMediaSorter table and never taking one as input:

      record-values.ps1
          Anchors every watched key that has no anchor (UNANCHORED) at its current source value and removes the anchors
          no ported file uses any more. A drifted or gone anchor is left as it is: that is a carry or a decision.
      record-values.ps1 -Refresh -Key phone/string:foo[, ..]
          The carry: the key's current FastMediaSorter value was read and carried (or found to need nothing); the anchor
          takes the current hash, carriedOn is today and a decision is dropped. Refused for a key the source no longer defines.
      record-values.ps1 -Decide -Key phone/string:foo[, ..] -Note "<why it is not carried>"
          A decision pinned to the current source value (or to the key's absence, for VALUE GONE); the next change of that
          value is drift again.

    A key is <module>/<type>:<name> as check-values.ps1 prints it (module phone or wear; a style's dots as underscores).

    Exit code: 0 written (or nothing to write); 1 a named key is not watched or not anchored; 2 the tool could not run.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $SourceRoot,
    [string] $Ledger,
    [string] $DestinationRoot,
    [string] $Values,
    [switch] $Refresh,
    [switch] $Decide,
    [string[]] $Key,
    [string] $Note
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
. (Join-Path $PSScriptRoot '_values.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "record-values: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

if ($Refresh -and $Decide) { throw 'Use -Refresh or -Decide, not both.' }
if (($Refresh -or $Decide) -and -not $Key) { throw '-Refresh and -Decide need -Key.' }
if ($Key -and -not ($Refresh -or $Decide)) { throw '-Key needs -Refresh or -Decide.' }
if ($Decide -and [string]::IsNullOrWhiteSpace($Note)) { throw '-Decide needs -Note with the reason.' }

$sourceRootPath = Get-SourceRoot $SourceRoot
$destinationRootPath = Get-DestinationRoot $DestinationRoot
$rows = Get-LedgerRows (Get-LedgerFile $Ledger)
$valuesPath = Get-ValuesFile $Values
$anchors = Get-ValueAnchors $valuesPath
$today = (Get-Date).ToString('yyyy-MM-dd')

$watched = @{}
$referenced = [System.Collections.Generic.HashSet[string]]::new()
foreach ($module in $script:ValueModules.Keys) {
    $result = Get-WatchedValueKeys -Module $module -SourceRoot $sourceRootPath -DestinationRoot $destinationRootPath -LedgerRows $rows
    foreach ($entry in $result.Watched.GetEnumerator()) { $watched["$module|$($entry.Key)"] = $entry.Value }
    foreach ($name in $result.Referenced) { [void]$referenced.Add("$module|$name") }
}

if (-not $Key) {
    $added = 0; $removed = 0
    foreach ($id in $watched.Keys) {
        if ($anchors.Contains($id)) { continue }
        $module, $name = $id -split '\|', 2
        $anchors[$id] = @{ module = $module; key = $name; source = $watched[$id].File; sourceSha256 = $watched[$id].Sha256; anchoredOn = $today }
        $added++
    }
    $tables = @{}
    foreach ($id in @($anchors.Keys)) {
        if ($watched.ContainsKey($id)) { continue }
        # A gone key is still named here: it stays until it is decided or its reference is removed.
        $module = [string]$anchors[$id]['module']
        if (-not $tables.ContainsKey($module)) {
            $tables[$module] = @{
                Source      = Read-ValueTables -Root $sourceRootPath -Directory $script:ValueModules[$module].Source
                Destination = Read-ValueTables -Root $destinationRootPath -Directory $script:ValueModules[$module].Destination
            }
        }
        $name = [string]$anchors[$id]['key']
        if ($referenced.Contains($id) -and -not (Test-SourceDefinesKey -Key $name -SourceTable $tables[$module].Source) -and $tables[$module].Destination.ContainsKey($name)) { continue }
        $anchors.Remove($id); $removed++
    }
    Save-ValueAnchors -Path $valuesPath -Anchors $anchors
    Write-Host "record-values: $added anchor(s) added, $removed unused anchor(s) removed; $($anchors.Count) anchor(s) in $((Split-Path -Leaf $valuesPath))."
    exit 0
}

$missing = @()
foreach ($spec in $Key) {
    if ($spec -notmatch '^(phone|wear)/([a-z]+:[A-Za-z0-9_]+)$') { throw "Key '$spec' is not <module>/<type>:<name>." }
    $id = "$($Matches[1])|$($Matches[2])"
    if (-not $anchors.Contains($id)) { $missing += $spec; continue }
    $anchor = $anchors[$id]
    if ($Refresh) {
        if (-not $watched.ContainsKey($id)) { $missing += $spec; continue }
        $anchor['sourceSha256'] = $watched[$id].Sha256
        $anchor['source'] = $watched[$id].File
        $anchor['carriedOn'] = $today
        $anchor.Remove('decision')
    }
    else {
        $hash = if ($watched.ContainsKey($id)) { $watched[$id].Sha256 } else { '0' * 64 }
        $anchor['decision'] = [ordered]@{ sourceSha256 = $hash; note = $Note.Trim(); decidedOn = $today }
    }
}
if ($missing.Count) {
    Write-Host "record-values: not anchored or not watched: $($missing -join ', ') - nothing written." -ForegroundColor Red
    exit 1
}
Save-ValueAnchors -Path $valuesPath -Anchors $anchors
Write-Host "record-values: $(if ($Refresh) { 'carried' } else { 'decided' }) $($Key.Count) key(s)."
exit 0
