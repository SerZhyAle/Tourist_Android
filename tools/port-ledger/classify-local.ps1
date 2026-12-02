#requires -Version 7.0
<#
.SYNOPSIS
    Classifies a local edit of a ported file once, or resolves the request a carry-back opened.

.DESCRIPTION
    S0045. An edit made on this side to a ported file (or to a seam file that adapts ported behaviour) is
    either `local-by-design` (a decision with a reason) or `carry-back` (FastMediaSorter should get it).
    The classification is written to docs/local-divergence.jsonl and is pinned to the destination content
    it was made about: the hash is computed here, never typed, and the classification stops covering the
    file the moment the file changes again - the next edit is unclassified until it is classified too.

      classify-local.ps1 -Destination <path> -Class local-by-design -Note "<why>" [-Ticket S0019]
          the edit stays here on purpose; the note is the reason

      classify-local.ps1 -Destination <path> -Class carry-back -Note "<why>" -Pack PLAN/<ticket>/requests/fms-<topic>.md
          the edit must reach FastMediaSorter. The request pack (S0028 form: the exact change, the files, the
          tests, the reason) must exist already. The pack is delivered to FastMediaSorter's own session by
          the owner and is never applied from here; the request stays `open` until FastMediaSorter answers.

      classify-local.ps1 -Resolve LD0001 -State applied|declined -Evidence "<FastMediaSorter's answer>"
          closes the request. The evidence is FastMediaSorter's response and must name its ticket (S4560) or
          its commit; this session's own observation of this repository is not evidence. A refresh of the
          port ledger never closes a request.

    Exit code: 0 recorded; 2 refused or the tool could not run.

.PARAMETER Destination
    Path of the edited file relative to this repository's root; it must exist.
.PARAMETER Class
    `local-by-design` or `carry-back`.
.PARAMETER Note
    The reason, in words (at least 12 characters; never "n/a").
.PARAMETER Ticket
    The ticket of this repository that made the edit, `TOURST-nnnn` (or the `Snnnn` of a ticket closed before the prefix migration).
.PARAMETER Pack
    carry-back only: the request pack, repo-relative, `PLAN/<ticket>/requests/fms-<topic>.md`.
.PARAMETER Resolve
    The id (LDnnnn) of the record whose request is being closed.
.PARAMETER State
    With -Resolve: `applied` or `declined`.
.PARAMETER Evidence
    With -Resolve: FastMediaSorter's answer, naming its ticket or commit.
.PARAMETER Date
    yyyy-MM-dd to record; defaults to today.
#>
[CmdletBinding(PositionalBinding = $false, DefaultParameterSetName = 'Classify')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Classify')][string] $Destination,
    [Parameter(Mandatory, ParameterSetName = 'Classify')][ValidateSet('local-by-design', 'carry-back')][string] $Class,
    [Parameter(Mandatory, ParameterSetName = 'Classify')][string] $Note,
    [Parameter(ParameterSetName = 'Classify')][string] $Ticket,
    [Parameter(ParameterSetName = 'Classify')][string] $Pack,
    [Parameter(Mandatory, ParameterSetName = 'Resolve')][string] $Resolve,
    [Parameter(Mandatory, ParameterSetName = 'Resolve')][ValidateSet('applied', 'declined')][string] $State,
    [Parameter(Mandatory, ParameterSetName = 'Resolve')][string] $Evidence,
    [string] $Date = (Get-Date -Format 'yyyy-MM-dd'),
    [string] $DestinationRoot,
    [string] $Divergence
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "classify-local: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

Assert-Date $Date '-Date'
$divergencePath = Get-DivergenceFile $Divergence
$destinationRootResolved = Get-DestinationRoot $DestinationRoot
$rows = Get-DivergenceRows $divergencePath

if ($PSCmdlet.ParameterSetName -eq 'Resolve') {
    $hit = @($rows | Where-Object { $_['id'] -eq $Resolve })
    if ($hit.Count -ne 1) { throw "No record $Resolve in $divergencePath." }
    $row = $hit[0]
    if ($row['class'] -ne 'carry-back') { throw "$Resolve is local-by-design: it has no request to resolve." }
    if ($row['request']['state'] -ne 'open') { throw "The request of $Resolve is already $($row['request']['state'])." }
    if ($Evidence.Trim().Length -lt 12) { throw 'The evidence is mandatory: FastMediaSorter''s answer, in words.' }
    if ($Evidence -cnotmatch '(\bS\d{4}\b|\b[0-9a-f]{7,40}\b)') {
        throw 'The evidence must name FastMediaSorter''s ticket (S4560) or its commit (7 or more hex digits).'
    }
    $row['request']['state'] = $State
    $row['request']['resolvedOn'] = $Date
    $row['request']['evidence'] = $Evidence.Trim()
    Save-DivergenceRows $divergencePath $rows
    Write-Host "classify-local: $Resolve $($row['destination']) - request $State on $Date."
    exit 0
}

if ($Note.Trim().Length -lt 12) { throw 'The note is mandatory and is the reason, in words; "n/a" is silence.' }
if ($Ticket -and $Ticket -notmatch '^(?:TOURST-|S)\d{4}$') { throw "-Ticket '$Ticket' is not TOURST-nnnn or Snnnn." }
$destinationRel = ConvertTo-RelativeLedgerPath $Destination 'Destination'
$destinationFile = Join-Path $destinationRootResolved $destinationRel
if (-not (Test-Path -LiteralPath $destinationFile -PathType Leaf)) { throw "Destination file '$destinationRel' does not exist." }
$hash = Get-FileSha256 $destinationFile

if ($Class -eq 'carry-back') {
    if (-not $Pack) { throw 'carry-back needs -Pack: the request pack must exist before the request is opened.' }
    $packRel = ConvertTo-RelativeLedgerPath $Pack 'Pack'
    if ($packRel -notmatch $script:PackPattern) { throw "Pack '$packRel' is not PLAN/<ticket>/requests/fms-<topic>.md." }
    if (-not (Test-Path -LiteralPath (Join-Path $destinationRootResolved $packRel) -PathType Leaf)) { throw "Pack '$packRel' does not exist." }
}
elseif ($Pack) { throw '-Pack belongs to carry-back; a local-by-design edit opens no request.' }

foreach ($existing in $rows) {
    if ($existing['destination'] -eq $destinationRel -and $existing['destinationSha256'] -eq $hash) {
        throw "$destinationRel is already classified at this content as $($existing['id']) ($($existing['class'])). Classify it again only after it changes."
    }
}

$next = 1 + [int](@($rows | ForEach-Object { [int]($_['id'].Substring(2)) }) + 0 | Measure-Object -Maximum).Maximum
$record = @{
    id = 'LD{0:D4}' -f $next; destination = $destinationRel; destinationSha256 = $hash
    class = $Class; note = $Note.Trim(); decidedOn = $Date
}
if ($Ticket) { $record['ticket'] = $Ticket }
if ($Class -eq 'carry-back') { $record['request'] = @{ pack = $packRel; state = 'open'; openedOn = $Date } }
$rows.Add($record)
Save-DivergenceRows $divergencePath $rows
Write-Host "classify-local: $($record['id']) $destinationRel at $($hash.Substring(0, 12)) - $Class$(if ($Class -eq 'carry-back') { ", request open ($packRel)" })."
exit 0
