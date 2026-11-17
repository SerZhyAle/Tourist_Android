#requires -Version 7.0
<#
.SYNOPSIS
    Lists the ported files edited on this side, how each edit is classified, and the open carry-back requests.

.DESCRIPTION
    S0045, the other direction of check-drift.ps1. check-drift finds what FastMediaSorter changed after a
    port; this report finds what was changed here. It reads the port ledger, docs/port-history-baseline.jsonl
    and docs/local-divergence.jsonl, and never touches FastMediaSorter.

    Each ledger row is compared with the best baseline it has:
      LOCAL EDIT              the row carries destinationSha256 (written at port or carry, or seeded from a
                              same-day committed snapshot) and the destination no longer hashes to it
      EDITED SINCE SNAPSHOT   no destinationSha256, but a committed snapshot taken after the row's port or
                              carry exists and the destination differs from it. The snapshot is an import
                              or a later commit, not the port itself: edits made before it are invisible
      (not listed)            baseline unknown - counted, never claimed as in step
    A line-ending-only difference is never an edit (a Windows working copy may hold CRLF where git holds LF).

    Every listed edit is CLASSIFIED when a record of docs/local-divergence.jsonl was made about exactly the
    current content of the file, else UNCLASSIFIED. Every record is also listed on its own, as current,
    stale (the file changed since) or missing, and as ported or seam (a destination with no ledger row,
    which only a record can bring into the report). Open carry-back requests are listed in full whether
    or not their file changed since: a refresh of the ledger never closes one. A pack is recorded at the
    path its ticket lived at; when that ticket was archived and the folder moved into the spec archive
    directory (TASK-FLOW rule 70), the pack is resolved there and the report names the path it was found
    at (S0088).

    Exit code: 0 always for a reading (informational, PORT-LEDGER rule 4); with -Strict 1 when an edit is
    UNCLASSIFIED; 2 the report could not run (malformed file).

.PARAMETER Json
    Print one JSON object instead of the text report.
.PARAMETER Strict
    Exit 1 when at least one edit is UNCLASSIFIED.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Ledger,
    [string] $Divergence,
    [string] $History,
    [string] $DestinationRoot,
    [switch] $Json,
    [switch] $Strict
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "report-local: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

$ledgerPath = Get-LedgerFile $Ledger
$divergencePath = Get-DivergenceFile $Divergence
$historyPath = Get-HistoryFile $History
$destinationRootResolved = Get-DestinationRoot $DestinationRoot
$rows = Get-LedgerRows $ledgerPath
$records = Get-DivergenceRows $divergencePath
$snapshots = Get-HistoryBaseline $historyPath

function Find-Classification {
    # The record made about exactly the current content of this file, if any.
    param([string] $Destination, [string] $File)
    foreach ($record in $records) {
        if ($record['destination'] -eq $Destination -and (Test-FileMatchesSha256 $File $record['destinationSha256'])) { return $record }
    }
    return $null
}

$edits = [System.Collections.Generic.List[object]]::new()
$exact = 0; $snapshotOnly = 0; $unknown = 0; $noDest = 0
$ledgerDestinations = @{}
foreach ($row in $rows) {
    $destination = $row['destination']
    $ledgerDestinations[$destination] = $true
    $file = Join-Path $destinationRootResolved $destination
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { $noDest++; continue }
    $anchor = if ($row.ContainsKey('carriedOn')) { $row['carriedOn'] } else { $row['portedOn'] }
    $basis = $null; $baseline = $null; $snapshot = $null
    if ($row.ContainsKey('destinationSha256')) { $basis = 'port'; $baseline = $row['destinationSha256']; $exact++ }
    elseif ($snapshots.ContainsKey($destination) -and ([string]$snapshots[$destination]['snapshotOn']) -gt $anchor) {
        $snapshot = $snapshots[$destination]; $basis = 'snapshot'; $baseline = $snapshot['destinationSha256']; $snapshotOnly++
    }
    else { $unknown++; continue }
    if (Test-FileMatchesSha256 $file $baseline) { continue }
    $record = Find-Classification $destination $file
    $edits.Add([pscustomobject]@{
        State = if ($basis -eq 'port') { 'LOCAL EDIT' } else { 'EDITED SINCE SNAPSHOT' }
        Destination = $destination; Source = $row['source']; Anchor = $anchor
        SnapshotOn = if ($snapshot) { [string]$snapshot['snapshotOn'] } else { $null }
        Commit = if ($snapshot -and $snapshot.ContainsKey('commit')) { ([string]$snapshot['commit']).Substring(0, 7) } else { $null }
        Classification = if ($record) { $record['class'] } else { 'UNCLASSIFIED' }
        RecordId = if ($record) { $record['id'] } else { $null }
    })
}

# Every classification record, ported or seam: whether its file still has the content it was made about.
# A seam file has no ledger row; a ported file whose edit predates its baseline is invisible to the
# comparison above and appears only here.
$classified = foreach ($record in $records) {
    $file = Join-Path $destinationRootResolved $record['destination']
    $state = if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { 'missing' }
             elseif (Test-FileMatchesSha256 $file $record['destinationSha256']) { 'current' } else { 'stale' }
    [pscustomobject]@{
        Id = $record['id']; Destination = $record['destination']; Class = $record['class']; File = $state
        Ported = $ledgerDestinations.ContainsKey($record['destination'])
        Request = if ($record.ContainsKey('request')) { $record['request']['state'] } else { $null }
    }
}
$classified = @($classified)

function Get-SpecArchiveDir {
    # paths.specArchiveDir of the destination root's .sza-profile.json, or the harness canon default
    # when the profile is absent, unreadable or names none. The report is informational: no problem
    # with the profile may stop it.
    $profilePath = Join-Path $destinationRootResolved '.sza-profile.json'
    if (Test-Path -LiteralPath $profilePath -PathType Leaf) {
        try {
            $profile = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json -AsHashtable
            if ($profile -and $profile.ContainsKey('paths') -and $profile['paths'] -and $profile['paths'].ContainsKey('specArchiveDir')) {
                $dir = [string]$profile['paths']['specArchiveDir']
                if ($dir) { return $dir }
            }
        } catch {
            # A malformed profile falls back to the canon default below.
        }
    }
    return 'PLAN/archive'
}

function Resolve-RequestPack {
    # The path a request's pack exists at: the recorded live path, else under the spec archive
    # directory (TASK-FLOW rule 70 moved the ticket's whole folder there, and the pack travelled
    # with it, S0088), else the recorded path, so a genuinely missing pack still names where it
    # was expected.
    param([Parameter(Mandatory)][string] $Pack, [Parameter(Mandatory)][string] $ArchiveDir)
    if (Test-Path -LiteralPath (Join-Path $destinationRootResolved $Pack) -PathType Leaf) { return $Pack }
    if ($Pack -match '^PLAN/[^/]+/') {
        $archived = $Pack -replace '^PLAN/', "$ArchiveDir/"
        if (Test-Path -LiteralPath (Join-Path $destinationRootResolved $archived) -PathType Leaf) { return $archived }
    }
    return $Pack
}

$specArchiveDir = Get-SpecArchiveDir
$open = foreach ($record in $records | Where-Object { $_['class'] -eq 'carry-back' -and $_['request']['state'] -eq 'open' }) {
    $file = Join-Path $destinationRootResolved $record['destination']
    $state = if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { 'missing' }
             elseif (Test-FileMatchesSha256 $file $record['destinationSha256']) { 'current' } else { 'stale' }
    $pack = Resolve-RequestPack $record['request']['pack'] $specArchiveDir
    [pscustomobject]@{ Id = $record['id']; Destination = $record['destination']; Pack = $pack
                       Since = $record['request']['openedOn']; File = $state
                       PackExists = Test-Path -LiteralPath (Join-Path $destinationRootResolved $pack) -PathType Leaf }
}
$open = @($open)
$unclassified = @($edits | Where-Object Classification -eq 'UNCLASSIFIED')
$resolved = @($records | Where-Object { $_['class'] -eq 'carry-back' -and $_['request']['state'] -ne 'open' }).Count

if ($Json) {
    [ordered]@{
        ledger = $ledgerPath; divergence = $divergencePath; rows = $rows.Count
        baseline = [ordered]@{ port = $exact; snapshot = $snapshotOnly; unknown = $unknown; noDestination = $noDest }
        edits = @($edits | ForEach-Object {
            [ordered]@{ state = $_.State; destination = $_.Destination; source = $_.Source; anchor = $_.Anchor
                        snapshotOn = $_.SnapshotOn; commit = $_.Commit; classification = $_.Classification; record = $_.RecordId }
        })
        unclassified = $unclassified.Count
        classifications = @($classified | ForEach-Object {
            [ordered]@{ id = $_.Id; destination = $_.Destination; class = $_.Class; file = $_.File; ported = $_.Ported; request = $_.Request }
        })
        openRequests = @($open | ForEach-Object {
            [ordered]@{ id = $_.Id; destination = $_.Destination; pack = $_.Pack; since = $_.Since; file = $_.File; packExists = $_.PackExists }
        })
        resolvedRequests = $resolved
    } | ConvertTo-Json -Depth 6
}
else {
    Write-Host "Local divergence: $($rows.Count) ledger row(s), $($records.Count) classification record(s)"
    Write-Host ("Baseline: {0} with a port hash, {1} with a snapshot only, {2} unknown (no baseline - not claimed in step), {3} without destination." -f $exact, $snapshotOnly, $unknown, $noDest)
    foreach ($edit in $edits) {
        $tag = if ($edit.Classification -eq 'UNCLASSIFIED') { 'UNCLASSIFIED' } else { "$($edit.Classification) $($edit.RecordId)" }
        $basis = if ($edit.SnapshotOn) { "snapshot $($edit.SnapshotOn)$(if ($edit.Commit) { " $($edit.Commit)" }); earlier edits invisible" } else { "port hash, anchored $($edit.Anchor)" }
        $line = "  {0,-21} {1}  [{2}]  ({3})" -f $edit.State, $edit.Destination, $tag, $basis
        if ($edit.Classification -eq 'UNCLASSIFIED') { Write-Host $line -ForegroundColor Yellow } else { Write-Host $line }
    }
    Write-Host "Classifications: $($classified.Count)"
    foreach ($item in $classified) {
        Write-Host ("  {0} {1,-15} {2,-7} {3}  ({4}{5})" -f $item.Id, $item.Class, $item.File, $item.Destination,
            $(if ($item.Ported) { 'ported' } else { 'seam' }), $(if ($item.Request) { ", request $($item.Request)" } else { '' }))
    }
    Write-Host "Open carry-back requests: $($open.Count)"
    foreach ($request in $open) {
        Write-Host ("  {0} {1}  since {2}  pack {3}{4}" -f $request.Id, $request.Destination, $request.Since, $request.Pack,
            $(if ($request.PackExists) { '' } else { '  (PACK MISSING)' }))
    }
    Write-Host ("{0} edit(s), {1} unclassified; {2} request(s) open, {3} resolved." -f $edits.Count, $unclassified.Count, $open.Count, $resolved)
}
if ($Strict -and $unclassified.Count) { exit 1 }
exit 0
