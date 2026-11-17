#requires -Version 7.0
<#
.SYNOPSIS
    Lists every ported file whose FastMediaSorter source changed since it was ported - the to-do list
    for carrying a fix across.

.DESCRIPTION
    Handoff section 6a, mechanism 2. Re-hashes the source of every ledger row and compares it with the
    hash recorded at port time. Runs at the start of every release of this product.

    A row is one of:
      in step      the source still hashes to the recorded value
      decided      the source changed, and a decision written for exactly this source version covers it
      DRIFT        the source changed and nobody carried it or wrote a decision
      SOURCE GONE  the source file no longer exists (removed or moved) and no decision covers that
      NO DEST      the destination file is missing from this repository - the ledger is wrong
    NEW SOURCE   (S0052, PORT-LEDGER 0.1 rule 5) a FastMediaSorter file inside the scope file (docs/port-scope.json,
                 beside the ledger) that has no ledger row and no exclusion: functionality or a class added to the kit's
                 packages after the port, which no row could report. Resolved by porting it (record-port.ps1) or by
                 excluding it with a reason (exclude-source.ps1). A product with no scope file has no NEW SOURCE: the
                 report then says that it is blind to a file added to the source.

    A row of kind `partial` (PORT-LEDGER 0.1 rule 6) names the destination that holds the ported part and the part
    in `region`; when its source drifts, the report says that only part of the file is carried.

    A row that carries destinationSha256 is also checked on this side: when the destination file no longer
    hashes to it (a line-ending-only difference does not count), the row is listed as LOCAL EDIT. That is
    informational and never changes the exit code (PORT-LEDGER rule 4); report-local.ps1 lists every local
    edit with its classification and the open carry-back requests.

    An empty (or absent) ledger is in step by definition: nothing has been ported yet.

    Every uncarried DRIFT or SOURCE GONE row also carries the date its current source version appeared
    and that date's age in days (Get-SourceChangeDate: the last commit that touched the file, or the
    last-write date of an uncommitted edit). The age is information in the release form; it is the
    measure of the lag budget in the between-releases form (S0044).

    Every uncarried DRIFT or SOURCE GONE row also prints `affected help:` (S0049): the help pages its `docs` field
    names (PORT-LEDGER 0.1 rule 2), each with its prose source and the number of strings it names, so the carry
    list is also the documentation to-do list; a row with no `docs` says "none mapped". -Json adds, per uncarried
    row, `affectedHelp` (page, prose, strings) and `locales`. The exit code never depends on it.

    Exit code, release form (no -MaxAgeDays): 0 nothing uncarried; 1 at least one DRIFT, SOURCE GONE, NO DEST or
    NEW SOURCE; 2 the check could not run (no source root, malformed ledger or scope file).

    Exit code, between-releases form (-MaxAgeDays N, run by tools/fast-check.ps1 -Area drift): 0 nothing
    uncarried, or every uncarried row is at most N days old (reported, not failed); 1 at least one
    uncarried row older than N days, of unknown age, or NO DEST (a ledger fault has no age); 2 as above.
    A NEW SOURCE is as old as the current version of the file in FastMediaSorter (Get-SourceChangeDate).

    Excluded files are counted, never failed: an exclusion carrying a `ticket` is a known gap (a file that is to be
    ported by that ticket) and is listed as such; an exclusion that covers no file is listed as unused.

.PARAMETER History
    For every DRIFT row also print the FastMediaSorter commits that touched the file since its port
    date (needs git and a git checkout at the source root).
.PARAMETER Json
    Print one JSON object with the counts and the uncarried rows instead of the text report.
.PARAMETER MaxAgeDays
    The lag budget: the greatest age in days an uncarried row may reach without failing the check.
    -1 (default) means no budget, so any uncarried row fails - the form the release runs.
.PARAMETER Scope
    The scope file; defaults to port-scope.json beside the ledger (docs/port-scope.json). Absent file: no NEW SOURCE.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $SourceRoot,
    [string] $Ledger,
    [switch] $History,
    [switch] $Json,
    [string] $DestinationRoot,
    [ValidateRange(-1, 3650)][int] $MaxAgeDays = -1,
    [string] $Scope
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "check-drift: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

$ledgerPath = Get-LedgerFile $Ledger
$sourceRootResolved = Get-SourceRoot $SourceRoot
$destinationRootResolved = Get-DestinationRoot $DestinationRoot
$rows = Get-LedgerRows $ledgerPath

$states = foreach ($row in $rows) {
    $sourceFile = Join-Path $sourceRootResolved $row['source']
    $destinationFile = Join-Path $destinationRootResolved $row['destination']
    $current = if (Test-Path -LiteralPath $sourceFile -PathType Leaf) { Get-FileSha256 $sourceFile } else { 'missing' }
    $destinationCurrent = if (Test-Path -LiteralPath $destinationFile -PathType Leaf) { Get-FileSha256 $destinationFile } else { 'missing' }
    $localEdit = $destinationCurrent -ne 'missing' -and $row.ContainsKey('destinationSha256') -and
        -not (Test-FileMatchesSha256 $destinationFile $row['destinationSha256'])
    $decision = if ($row.ContainsKey('decision')) { $row['decision'] } else { $null }
    $covered = $null -ne $decision -and $decision['sourceSha256'] -eq $current

    $state = if (-not (Test-Path -LiteralPath $destinationFile -PathType Leaf)) { 'NO DEST' }
             elseif ($current -eq $row['sourceSha256']) { 'in step' }
             elseif ($covered) { 'decided' }
             elseif ($current -eq 'missing') { 'SOURCE GONE' }
             else { 'DRIFT' }

    [pscustomobject]@{
        State       = $state
        Source      = $row['source']
        Destination = $row['destination']
        AnchoredOn  = if ($row.ContainsKey('carriedOn')) { $row['carriedOn'] } else { $row['portedOn'] }
        Recorded    = $row['sourceSha256']
        Current     = $current
        LocalEdit   = $localEdit
        DestinationRecorded = if ($row.ContainsKey('destinationSha256')) { $row['destinationSha256'] } else { $null }
        DestinationCurrent = $destinationCurrent
        Note        = if ($covered) { $decision['note'] } else { $null }
        Docs        = Get-RowDocs $row
        Kind        = Get-RowKind $row
        Region      = if ($row.ContainsKey('region')) { [string]$row['region'] } else { $null }
    }
}
$states = @($states)

# The scope (S0052): a source file the kit draws from that has no row and no exclusion is NEW SOURCE. It joins the
# uncovered rows, so the exit code, the lag budget and the JSON treat it as they treat a DRIFT row.
$scopePath = Get-ScopeFile $Scope $ledgerPath
$scopeDocument = Get-PortScope $scopePath
$scopeFindings = $null
$newSourceStates = @()
if ($null -ne $scopeDocument) {
    $ledgerSources = [System.Collections.Generic.HashSet[string]]::new([string[]]@($rows | ForEach-Object { $_['source'] }))
    $scopeFindings = Get-ScopeFindings $scopeDocument $sourceRootResolved $ledgerSources
    $newSourceStates = @($scopeFindings.NewSource | ForEach-Object {
        [pscustomobject]@{
            State = 'NEW SOURCE'; Source = $_.Source; Destination = $null; AnchoredOn = $null; Recorded = $null; Current = $null
            LocalEdit = $false; DestinationRecorded = $null; DestinationCurrent = $null; Note = $_.Note; Docs = @()
            Kind = 'full'; Region = $null
        }
    })
}
$gapExcluded = @(if ($null -ne $scopeFindings) { $scopeFindings.Excluded | Where-Object { $null -ne $_.Ticket } })
$uncarried = @(@($states | Where-Object { $_.State -in 'DRIFT', 'SOURCE GONE', 'NO DEST' }) + $newSourceStates)
$localEdits = @($states | Where-Object LocalEdit)

# The lag of every uncarried row (S0044). Without a budget every uncarried row fails, as before. With one, a row
# fails only when it is older than the budget; a row whose age cannot be found fails too (never silently young), and
# so does NO DEST, which is a fault of this ledger and not a lag behind FastMediaSorter.
$budgetOn = $MaxAgeDays -ge 0
$today = (Get-Date).Date
foreach ($open in $uncarried) {
    $changedOn = if ($open.State -in 'DRIFT', 'SOURCE GONE', 'NEW SOURCE') { Get-SourceChangeDate $sourceRootResolved $open.Source } else { $null }
    $ageDays = if ($null -ne $changedOn) { [int]($today - $changedOn).Days } else { $null }
    $past = (-not $budgetOn) -or ($null -eq $ageDays) -or ($ageDays -gt $MaxAgeDays)
    # The documentation half of the carry (S0049): the help pages the row is mapped to, with the strings they name.
    $affected = Get-AffectedHelp @{ docs = @($open.Docs) } $destinationRootResolved
    $open | Add-Member -NotePropertyMembers @{ ChangedOn = $changedOn; AgeDays = $ageDays; PastBudget = $past; AffectedHelp = $affected } -Force
}
$failing = @($uncarried | Where-Object PastBudget)
$shippedLocales = Get-ShippedLocaleNames $destinationRootResolved

if ($Json) {
    [ordered]@{
        ledger    = $ledgerPath
        rows      = $states.Count
        inStep    = @($states | Where-Object State -eq 'in step').Count
        decided   = @($states | Where-Object State -eq 'decided').Count
        lagBudgetDays = if ($budgetOn) { $MaxAgeDays } else { $null }
        pastBudget = $failing.Count
        scope     = if ($null -eq $scopeFindings) { $null } else {
            [ordered]@{
                file = $scopePath; files = $scopeFindings.Files; newSource = $scopeFindings.NewSource.Count
                excluded = $scopeFindings.Excluded.Count; gaps = $gapExcluded.Count
                unusedExcludes = @($scopeFindings.UnusedExcludes)
                gapSources = @($gapExcluded | ForEach-Object { [ordered]@{ source = $_.Source; ticket = $_.Ticket } })
            } }
        localEdits = @($localEdits | ForEach-Object {
            [ordered]@{ state = 'LOCAL EDIT'; source = $_.Source; destination = $_.Destination
                        recorded = $_.DestinationRecorded; current = $_.DestinationCurrent }
        })
        uncarried = @($uncarried | ForEach-Object {
            [ordered]@{ state = $_.State; source = $_.Source; destination = $_.Destination
                        kind = $_.Kind; region = $_.Region; note = $_.Note
                        since = $_.AnchoredOn; recorded = $_.Recorded; current = $_.Current
                        changedOn = if ($null -ne $_.ChangedOn) { $_.ChangedOn.ToString('yyyy-MM-dd') } else { $null }
                        ageDays = $_.AgeDays; pastBudget = $_.PastBudget
                        affectedHelp = @($_.AffectedHelp | ForEach-Object { [ordered]@{ page = $_.Entry; prose = $_.Prose; strings = @($_.Strings) } })
                        locales = @($shippedLocales) }
        })
    } | ConvertTo-Json -Depth 5
    if ($failing.Count) { exit 1 } else { exit 0 }
}

Write-Host "Port ledger: $($states.Count) row(s) in $ledgerPath"
Write-Host "Source root: $sourceRootResolved"
foreach ($local in $localEdits) {
    Write-Host ("  LOCAL EDIT   {0}  ->  {1}" -f $local.Source, $local.Destination)
}
if ($localEdits.Count) { Write-Host "  $($localEdits.Count) local edit(s): report-local.ps1 lists them with their classification." }
foreach ($settled in @($states | Where-Object State -eq 'decided')) {
    Write-Host ("  decided      {0}`n               {1}" -f $settled.Source, $settled.Note)
}
foreach ($open in $uncarried) {
    $lagText = if ($null -ne $open.ChangedOn) { "; source changed $($open.ChangedOn.ToString('yyyy-MM-dd')), $($open.AgeDays) day(s) ago" }
               elseif ($open.State -ne 'NO DEST') { '; age unknown' } else { '' }
    $budgetText = if (-not $budgetOn) { '' } elseif ($open.PastBudget) { " - PAST the $MaxAgeDays-day budget" } else { " - within the $MaxAgeDays-day budget" }
    $color = if ($budgetOn -and $open.PastBudget) { 'Red' } else { 'Yellow' }
    if ($open.State -eq 'NEW SOURCE') {
        # No destination and no anchor: the file is inside the scope and nothing here answers for it yet.
        $lagNew = if ($null -ne $open.ChangedOn) { "this version dates from $($open.ChangedOn.ToString('yyyy-MM-dd')), $($open.AgeDays) day(s) ago" } else { 'age unknown' }
        Write-Host ("  {0,-12} {1}  (in the port scope, no ledger row, no exclusion; {2}){3}" -f $open.State, $open.Source, $lagNew, $budgetText) -ForegroundColor $color
        if ($open.Note) { Write-Host "               $($open.Note)" -ForegroundColor DarkYellow }
        Write-Host '               port it (record-port.ps1 -Source <this path> -Destination <path here>) or exclude it with a reason (exclude-source.ps1 -Source <this path> -Reason "<why>" -Pin).' -ForegroundColor DarkYellow
        continue
    }
    Write-Host ("  {0,-12} {1}  ->  {2}  (anchored on {3}{4}){5}" -f $open.State, $open.Source, $open.Destination, $open.AnchoredOn, $lagText, $budgetText) -ForegroundColor $color
    # A partial row (PORT-LEDGER 0.1 rule 6): the destination holds a part of the source, so a change to the source may
    # lie wholly outside what was ported - say which part is ours before anyone carries the whole diff.
    if ($open.Kind -eq 'partial' -and $open.State -in 'DRIFT', 'SOURCE GONE') {
        Write-Host "               PARTIAL: only part of this file is carried here - $($open.Region). Read the change against that part; the rest of the file is not ours." -ForegroundColor DarkYellow
    }
    # The carry list is also the documentation to-do list (S0049): carrying a behaviour change updates these help pages
    # and the strings they name in every shipped locale, in the same edit (CLAUDE.md section 2 rule 2).
    if ($open.State -in 'DRIFT', 'SOURCE GONE') {
        $localesText = $shippedLocales -join ', '
        if ($open.AffectedHelp.Count -eq 0) {
            Write-Host "               affected help: none mapped - read the change and check by hand whether it reaches a help page, a string, the README or a listing sentence ($localesText)" -ForegroundColor DarkYellow
        }
        else {
            $pages = ($open.AffectedHelp | ForEach-Object { "$($_.Entry) ($($_.Prose), $(@($_.Strings).Count) string(s))" }) -join '; '
            Write-Host "               affected help: $pages - update the prose and the strings it names in $localesText" -ForegroundColor DarkYellow
        }
    }
    if ($History -and $open.State -eq 'DRIFT') {
        $commits = git -C $sourceRootResolved log --since=$open.AnchoredOn --format='               %h %ad %s' --date=short -n 8 -- $open.Source 2>$null
        if ($commits) { $commits | ForEach-Object { Write-Host $_ } }
        else { Write-Host '               (no git history available for this file)' }
    }
}
# The scope, in one block (S0052): what it covers, what is a known gap, and the blindness when there is no scope file.
if ($null -eq $scopeFindings) {
    Write-Host "Scope: none ($scopePath is absent) - this check cannot see a file added to FastMediaSorter after the port." -ForegroundColor DarkYellow
}
else {
    Write-Host ("Scope: {0} source file(s) inside {1}; {2} NEW SOURCE, {3} excluded ({4} of them a ticketed gap)." -f $scopeFindings.Files, (Split-Path -Leaf $scopePath), $scopeFindings.NewSource.Count, $scopeFindings.Excluded.Count, $gapExcluded.Count)
    foreach ($gap in $gapExcluded) {
        Write-Host ("  gap          {0}  (not ported here; {1})" -f $gap.Source, $gap.Ticket) -ForegroundColor DarkYellow
    }
    foreach ($unusedGlob in $scopeFindings.UnusedExcludes) {
        Write-Host "  unused       exclusion '$unusedGlob' covers no file of the source - remove it, or the file it named is gone." -ForegroundColor DarkYellow
    }
}
$inStepCount = @($states | Where-Object State -eq 'in step').Count
$decidedCount = @($states | Where-Object State -eq 'decided').Count
$newSourceCount = $newSourceStates.Count
$rowUncarried = $uncarried.Count - $newSourceCount
if ($uncarried.Count -eq 0) {
    $scopeText = if ($null -eq $scopeFindings) { 'no scope file' } else { "scope $($scopeFindings.Files) file(s), $($scopeFindings.Excluded.Count) excluded" }
    Write-Host "OK: nothing uncarried ($inStepCount in step, $decidedCount decided; $scopeText)."
    exit 0
}
$whatText = "$rowUncarried of $($states.Count) row(s)" + $(if ($newSourceCount) { " and $newSourceCount new source file(s)" } else { '' })
if (-not $budgetOn) {
    Write-Host "UNCARRIED: $whatText need a carry (record-port.ps1 -Refresh), a port (record-port.ps1), an exclusion (exclude-source.ps1) or a decision (decide-drift.ps1)." -ForegroundColor Yellow
    exit 1
}
if ($failing.Count -eq 0) {
    $oldest = ($uncarried | Measure-Object -Property AgeDays -Maximum).Maximum
    Write-Host "WITHIN BUDGET: $($uncarried.Count) uncarried item(s) ($whatText), the oldest $oldest day(s) of $MaxAgeDays - carry (record-port.ps1 -Refresh), port, exclude (exclude-source.ps1) or decide (decide-drift.ps1) before the budget runs out." -ForegroundColor Yellow
    exit 0
}
Write-Host "PAST BUDGET: $($failing.Count) of $($uncarried.Count) uncarried item(s) are older than $MaxAgeDays day(s), of unknown age or unmatched here - carry (record-port.ps1 -Refresh), port, exclude (exclude-source.ps1) or decide (decide-drift.ps1)." -ForegroundColor Red
exit 1
