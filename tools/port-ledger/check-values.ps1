#requires -Version 7.0
<#
.SYNOPSIS
    Lists every value-table key a ported file uses whose FastMediaSorter value changed since it was anchored (S0071).

.DESCRIPTION
    The per-key watch of _values.ps1 (read its header): the strings, dimens, colours, styles, attrs and the other values
    that the ported files of the phone and the watch reference and that both default tables define, each anchored in
    docs/port-values.jsonl at the hash of its normalised FastMediaSorter element. Reads the FastMediaSorter tree and never
    writes to it. A key is one of:
      in step       the source value still hashes to the anchor
      decided       the source value changed, and a decision written for exactly this value covers it
      VALUE DRIFT   the source value changed and nobody carried it or wrote a decision
      VALUE GONE    the source table no longer defines the key and no decision covers that
      UNANCHORED    a watched key with no anchor: a ported file started to use it (run record-values.ps1); no age
      unused        an anchor of a key no ported file uses any more (informative; record-values.ps1 prunes it)

    An uncarried VALUE DRIFT or VALUE GONE carries the date the defining FastMediaSorter table's current version appeared
    (Get-SourceChangeDate: its last commit, or the last-write date of an uncommitted edit) and its age. The table holds
    many keys, so the age is a lower bound of the key's own. A changed string also lists the help prose that cites it
    as {ui:..} or {wear:..} (CLAUDE.md section 2 rule 7).

    This is a product check beside the PORT-LEDGER contract, not one of its statuses: check-drift.ps1 is unchanged.

    Exit code, release form (no -MaxAgeDays): 0 nothing uncarried; 1 at least one VALUE DRIFT, VALUE GONE or UNANCHORED;
    2 the check could not run (no source root, malformed anchor file, ledger or value table).
    Exit code, between-releases form (-MaxAgeDays N, run by tools/fast-check.ps1 -Area drift): 0 nothing uncarried, or every
    VALUE DRIFT and VALUE GONE is at most N days old; 1 an older or undated one, or any UNANCHORED key; 2 as above.

.PARAMETER Values
    The anchor file; defaults to docs/port-values.jsonl.
.PARAMETER MaxAgeDays
    The lag budget in days; -1 (default) means none, so any uncarried key fails - the form the release runs.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $SourceRoot,
    [string] $Ledger,
    [string] $DestinationRoot,
    [string] $Values,
    [ValidateRange(-1, 3650)][int] $MaxAgeDays = -1
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
. (Join-Path $PSScriptRoot '_values.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "check-values: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

$sourceRootPath = Get-SourceRoot $SourceRoot
$destinationRootPath = Get-DestinationRoot $DestinationRoot
$rows = Get-LedgerRows (Get-LedgerFile $Ledger)
$valuesPath = Get-ValuesFile $Values
$anchors = Get-ValueAnchors $valuesPath
$citations = Get-HelpCitations $destinationRootPath
$today = (Get-Date).Date

$watchedIds = [System.Collections.Generic.HashSet[string]]::new()
$counts = [ordered]@{ watched = 0; inStep = 0; decided = 0; drift = 0; gone = 0; unanchored = 0; unused = 0 }
$uncarried = [System.Collections.Generic.List[object]]::new()
$dateCache = @{}

function Get-TableAge {
    param([string] $Source)
    if (-not $dateCache.ContainsKey($Source)) { $dateCache[$Source] = Get-SourceChangeDate -SourceRoot $sourceRootPath -Source $Source }
    $date = $dateCache[$Source]
    if ($null -eq $date) { return @{ Date = $null; Age = $null } }
    return @{ Date = $date.ToString('yyyy-MM-dd'); Age = [int][Math]::Max(0, ($today - $date).TotalDays) }
}

foreach ($module in $script:ValueModules.Keys) {
    $result = Get-WatchedValueKeys -Module $module -SourceRoot $sourceRootPath -DestinationRoot $destinationRootPath -LedgerRows $rows
    foreach ($key in $result.Watched.Keys) {
        $id = "$module|$key"
        [void]$watchedIds.Add($id)
        $counts.watched++
        $current = $result.Watched[$key]
        if (-not $anchors.Contains($id)) {
            $counts.unanchored++
            $uncarried.Add([pscustomobject]@{ Status = 'UNANCHORED'; Module = $module; Key = $key; Source = $current.File; Date = $null; Age = $null })
            continue
        }
        $anchor = $anchors[$id]
        if ($anchor['sourceSha256'] -eq $current.Sha256) { $counts.inStep++; continue }
        $decision = $anchor['decision']
        if ($decision -and $decision['sourceSha256'] -eq $current.Sha256) { $counts.decided++; continue }
        $counts.drift++
        $age = Get-TableAge $current.File
        $uncarried.Add([pscustomobject]@{ Status = 'VALUE DRIFT'; Module = $module; Key = $key; Source = $current.File; Date = $age.Date; Age = $age.Age })
    }
    # An anchored key the source no longer defines drops out of the watched set; it is gone while a ported file still
    # names it and this product still defines it, and unused otherwise.
    $destinationTable = Read-ValueTables -Root $destinationRootPath -Directory $script:ValueModules[$module].Destination
    foreach ($id in @($anchors.Keys | Where-Object { $_.StartsWith("$module|") -and -not $watchedIds.Contains($_) })) {
        $anchor = $anchors[$id]
        $key = [string]$anchor['key']
        if ($result.Referenced.Contains($key) -and -not (Test-SourceDefinesKey -Key $key -SourceTable $result.SourceTable) -and $destinationTable.ContainsKey($key)) {
            $decision = $anchor['decision']
            if ($decision -and $decision['sourceSha256'] -eq ('0' * 64)) { $counts.decided++; continue }
            $counts.gone++
            $age = Get-TableAge ([string]$anchor['source'])
            $uncarried.Add([pscustomobject]@{ Status = 'VALUE GONE'; Module = $module; Key = $key; Source = [string]$anchor['source']; Date = $age.Date; Age = $age.Age })
        }
        else { $counts.unused++ }
    }
}

foreach ($item in $uncarried) {
    $when = if ($item.Status -eq 'UNANCHORED') { 'no anchor - record-values.ps1' } elseif ($null -eq $item.Age) { 'age unknown' } else { "since $($item.Date), $($item.Age) day(s)" }
    Write-Host ("  {0,-12} {1}/{2}  ({3}; {4})" -f $item.Status, $item.Module, $item.Key, $item.Source, $when)
    $name = ($item.Key -split ':', 2)[1]
    if ($item.Key.StartsWith('string:') -or $item.Key.StartsWith('plurals:') -or $item.Key.StartsWith('array:')) {
        $cited = if ($citations.ContainsKey($name)) { ($citations[$name] -join ', ') } else { 'none' }
        Write-Host "               cited by help: $cited"
    }
}
$unusedNote = if ($counts.unused) { "; $($counts.unused) unused anchor(s) - record-values.ps1 prunes them" } else { '' }
Write-Host ("Values: {0} watched key(s) of the phone and watch tables; {1} in step, {2} decided, {3} VALUE DRIFT, {4} VALUE GONE, {5} UNANCHORED{6}." -f `
        $counts.watched, $counts.inStep, $counts.decided, $counts.drift, $counts.gone, $counts.unanchored, $unusedNote)

if (-not $uncarried.Count) { Write-Host "OK: every watched value is in step or decided ($($counts.watched) key(s))."; exit 0 }
if ($MaxAgeDays -lt 0) {
    Write-Host "UNCARRIED VALUES: $($uncarried.Count) key(s) - carry (record-values.ps1 -Refresh), decide (record-values.ps1 -Decide) or anchor (record-values.ps1)."
    exit 1
}
$late = @($uncarried | Where-Object { $_.Status -eq 'UNANCHORED' -or $null -eq $_.Age -or $_.Age -gt $MaxAgeDays })
if ($late.Count) {
    Write-Host "VALUES PAST BUDGET: $($late.Count) of $($uncarried.Count) uncarried key(s) are older than $MaxAgeDays day(s), undated or unanchored."
    exit 1
}
$oldest = ($uncarried | Measure-Object -Property Age -Maximum).Maximum
Write-Host "VALUES WITHIN BUDGET: $($uncarried.Count) uncarried key(s), the oldest $oldest day(s) of $MaxAgeDays."
exit 0
