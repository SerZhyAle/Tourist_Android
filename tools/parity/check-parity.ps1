#requires -Version 7.0
<#
.SYNOPSIS
    Lists every active FastMediaSorter feature record inside the kit scope that has no row in the parity map -
    new FastMediaSorter functionality nobody has decided on - and checks that every row of the map is sound.

.DESCRIPTION
    S0051, CLAUDE.md section 2 rule 3. The port ledger records what was ported; this check answers the question
    one level up: does the kit have what FastMediaSorter ships? It reads FastMediaSorter's docs/ALL_FEATURES.jsonl
    (read-only), selects the records the committed scope file docs/kit-parity-scope.json puts in the kit scope
    (areas, id patterns, explicit ids), and compares them with docs/kit-parity.jsonl. It prints:

      NEW      an active record in scope with no row: new FastMediaSorter functionality. Resolve it with
               record-parity.ps1: present (surface and proof), absent-by-design (a group of the scope file), or
               gap (a port ticket).
      INVALID  a row that breaks the rules of _parity.ps1: a surface or proof file that does not exist, an
               absent-by-design row whose group is not in the scope file, a gap row whose ticket is not in the
               journal, a duplicate row, a variant gap on a row that is not a gap.
      STALE    a row whose record is gone from the inventory or no longer active (informational).
      GAP      with -FailOnGap, each open gap row (the release form) that has no owner exception (S0053); an accepted gap is`n               listed as ACCEPTED and counted, never failed; without -FailOnGap`n               the count is a line of the summary.

    The last line is the verdict, `OK:`, `NEW FUNCTIONALITY:` or `INVALID ROWS:`, with the counts.

    Exit codes (PORT-LEDGER rule 7 convention): 0 every in-scope record has a sound row (open gaps are counted, not
    failed); 1 at least one NEW or INVALID, or with -FailOnGap at least one open gap without an active owner exception; 2 the check could not run (no
    source root, no inventory, malformed scope, map or inventory).

.PARAMETER SourceRoot
    The FastMediaSorter root; else $env:TOURIST_FMS_ROOT; else the workstation default (Get-SourceRoot of the port ledger).
.PARAMETER MapFile
    The parity map, default docs/kit-parity.jsonl.
.PARAMETER ScopeFile
    The scope file, default docs/kit-parity-scope.json.
.PARAMETER DestinationRoot
    The root the surface and proof paths are relative to; default this repository.
.PARAMETER Journal
    The ticket journal the gap rows are checked against, default PLAN/spec-catalog.jsonl.
.PARAMETER FailOnGap
    Count an open gap row as a failure, unless the row carries an owner exception (an acceptance has no end date, S0086)\n    (record-parity.ps1 -AcceptGap). The release form (S0053); the between-releases form only reports the count.
.PARAMETER Json
    Print one JSON object with the counts and the lists instead of the text report.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $SourceRoot,
    [string] $MapFile,
    [string] $ScopeFile,
    [string] $DestinationRoot,
    [string] $Journal,
    [switch] $FailOnGap,
    [switch] $Json
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_parity.ps1')

try {
    $source = Get-SourceRoot -SourceRoot $SourceRoot
    $dest = Get-DestinationRoot -DestinationRoot $DestinationRoot
    $scope = Get-ParityScope -ScopeFile $ScopeFile
    $inventory = Get-FeatureInventory -SourceRoot $source -Scope $scope
    $rows = Get-ParityRows -MapFile $MapFile
    $tickets = Get-JournalTicketIds -Journal $Journal
}
catch {
    Write-Host "check-parity: could not run: $($_.Exception.Message)"
    exit 2
}

$byId = @{}
$invalid = [System.Collections.Generic.List[object]]::new()
foreach ($row in $rows) {
    $id = [string](Get-Prop $row 'id')
    if (-not $id) { $invalid.Add([pscustomobject]@{ id = "(line $($row._line))"; problems = @('no id') }); continue }
    if ($byId.ContainsKey($id)) { $invalid.Add([pscustomobject]@{ id = $id; problems = @("duplicate row (lines $($byId[$id]._line) and $($row._line))") }); continue }
    $byId[$id] = $row
    $problems = Test-ParityRow -Row $row -Scope $scope -DestinationRoot $dest -TicketIds $tickets
    if ($problems.Count) { $invalid.Add([pscustomobject]@{ id = $id; problems = @($problems) }) }
}

$inventoryById = @{}
foreach ($r in $inventory) { $inventoryById[$r.id] = $r }
$new = @($inventory | Where-Object { (Test-InParityScope -Record $_ -Scope $scope) -and -not $byId.ContainsKey($_.id) } | Sort-Object area, id)
$stale = @($byId.Keys | Where-Object { -not $inventoryById.ContainsKey($_) } | Sort-Object)
$allGaps = @($rows | Where-Object { (Get-Prop $_ 'state') -eq 'gap' })
$acceptedGaps = @($allGaps | Where-Object { (Get-GapAcceptance $_) -eq 'active' })
$gaps = @($allGaps | Where-Object { (Get-GapAcceptance $_) -ne 'active' })
$counts = [ordered]@{
    inventoryActive = @($inventory).Count
    inScope = @($inventory | Where-Object { Test-InParityScope -Record $_ -Scope $scope }).Count
    rows = @($rows).Count
    present = @($rows | Where-Object { (Get-Prop $_ 'state') -eq 'present' }).Count
    absentByDesign = @($rows | Where-Object { (Get-Prop $_ 'state') -eq 'absent-by-design' }).Count
    gap = $gaps.Count
    gapAccepted = $acceptedGaps.Count
    new = $new.Count
    invalid = $invalid.Count
    stale = $stale.Count
}
$failed = $new.Count -gt 0 -or $invalid.Count -gt 0 -or ($FailOnGap -and $gaps.Count -gt 0)

if ($Json) {
    [ordered]@{
        counts = $counts
        new = @($new | ForEach-Object { [ordered]@{ id = $_.id; area = $_.area; spec = Get-Prop $_ 'spec'; name = $_.name } })
        invalid = @($invalid)
        stale = $stale
        gaps = @($gaps | ForEach-Object { [ordered]@{ id = $_.id; ticket = Get-Prop $_ 'ticket' } })
        acceptedGaps = @($acceptedGaps | ForEach-Object { $x = Get-Prop $_ 'exception'; [ordered]@{ id = $_.id; ticket = Get-Prop $_ 'ticket'; evidence = Get-Prop $x 'evidence' } })
        exit = [int]$failed
    } | ConvertTo-Json -Depth 6
    exit ([int]$failed)
}

foreach ($r in $new) {
    $spec = Get-Prop $r 'spec'
    Write-Host ("NEW      {0} [{1}]{2} - {3}" -f $r.id, $r.area, $(if ($spec) { " $spec" } else { '' }), $r.name)
    Write-Host ("         resolve: pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id {0} -State <present|absent-by-design|gap> .." -f $r.id)
}
foreach ($i in $invalid) { Write-Host ("INVALID  {0}: {1}" -f $i.id, ($i.problems -join '; ')) }
foreach ($s in $stale) { Write-Host ("STALE    {0}: the record is gone or no longer active in the inventory (informational)" -f $s) }
if ($FailOnGap) {
    foreach ($g in $gaps) { Write-Host ("GAP      {0}: ticket {1}" -f $g.id, (Get-Prop $g 'ticket')) }
    foreach ($g in $acceptedGaps) {
        $x = Get-Prop $g 'exception'
        Write-Host ("ACCEPTED {0}: ticket {1}, owner exception, no end date ({2})" -f $g.id, (Get-Prop $g 'ticket'), (Get-Prop $x 'evidence'))
    }
}

$summary = "$($counts.rows) row(s) for $($counts.inScope) in-scope record(s) of $($counts.inventoryActive) active: $($counts.present) present, $($counts.absentByDesign) absent-by-design, $($counts.gap) gap (open)$(if ($counts.gapAccepted) { ", $($counts.gapAccepted) gap accepted by the owner" }); $($counts.new) new, $($counts.invalid) invalid, $($counts.stale) stale"
if ($new.Count) { Write-Host "NEW FUNCTIONALITY: $summary" }
elseif ($invalid.Count) { Write-Host "INVALID ROWS: $summary" }
elseif ($FailOnGap -and $gaps.Count) { Write-Host "OPEN GAPS: $summary" }
else { Write-Host "OK: $summary" }
exit ([int]$failed)
