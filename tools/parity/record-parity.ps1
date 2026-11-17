#requires -Version 7.0
<#
.SYNOPSIS
    Writes or replaces the parity-map row of one FastMediaSorter feature record.

.DESCRIPTION
    S0051. The row takes name, area and spec from the record in FastMediaSorter's docs/ALL_FEATURES.jsonl (read-only),
    the rest from the parameters, and is validated by the same rules check-parity.ps1 applies before anything is
    written. The map is rewritten atomically, sorted by id, UTF-8 without BOM, so a decision is a one-line diff.

      -State present           -Surface <files> [-Proof <test files>] [-Note <text>]   (no proof needs a note)
      -State absent-by-design  -Group <key of docs/kit-parity-scope.json> [-Note <text>]
      -State gap               -Ticket <Sxxxx> [-Note <text>]

    -Variant takes name=state pairs, for example -Variant store=gap,noLegal=present; a gap variant makes the row a gap.

      -State gap -AcceptGap -Evidence <where> -Reason <why>   (S0053)
    records that the OWNER accepted shipping with this gap: the release form of check-parity.ps1
    (-FailOnGap) then stops counting the row. The exception has no end date (S0086, the catalog's
    no-deadlines rule): it stands until the ticket closes the gap. Run it only on the owner's word;
    -Evidence names where the acceptance is written (a ticket section, or the owner's message with
    its date) and is never invented.
    Exit codes: 0 written; 1 the row is invalid (nothing written); 2 could not run (unknown or inactive record, no
    source root, malformed scope or map).

.EXAMPLE
    pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id wear.example -State gap -Ticket S0070 -Form watch
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][string] $Id,
    [Parameter(Mandatory)][ValidateSet('present', 'absent-by-design', 'gap')][string] $State,
    [ValidateSet('phone', 'watch', 'both')][string] $Form,
    [string[]] $Surface = @(),
    [string[]] $Proof = @(),
    [string] $Group,
    [string] $Ticket,
    [string[]] $Variant = @(),
    [string] $Note,
    [switch] $AcceptGap,
    [string] $Evidence,
    [string] $Reason,
    [string] $SourceRoot,
    [string] $MapFile,
    [string] $ScopeFile,
    [string] $DestinationRoot,
    [string] $Journal
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_parity.ps1')

try {
    $source = Get-SourceRoot -SourceRoot $SourceRoot
    $dest = Get-DestinationRoot -DestinationRoot $DestinationRoot
    $scope = Get-ParityScope -ScopeFile $ScopeFile
    $inventory = Get-FeatureInventory -SourceRoot $source -Scope $scope
    $rows = [System.Collections.Generic.List[object]](Get-ParityRows -MapFile $MapFile)
    $tickets = Get-JournalTicketIds -Journal $Journal
}
catch {
    Write-Host "record-parity: could not run: $($_.Exception.Message)"
    exit 2
}

$rec = $inventory | Where-Object { $_.id -eq $Id } | Select-Object -First 1
if (-not $rec) { Write-Host "record-parity: '$Id' is not an active record of the inventory."; exit 2 }

if (-not $Form) { $Form = if ($rec.area -eq 'Wear OS') { 'watch' } else { 'phone' } }
$row = [ordered]@{ id = $rec.id; name = $rec.name; area = $rec.area }
$spec = Get-Prop $rec 'spec'
if ($spec) { $row.spec = $spec }
$row.state = $State
$row.form = $Form
if ($State -eq 'present') { $row.surface = @($Surface); $row.proof = @($Proof) }
if ($State -eq 'absent-by-design' -and $Group) { $row.group = $Group }
if ($State -eq 'gap' -and $Ticket) { $row.ticket = $Ticket }
if ($Variant.Count) {
    $v = [ordered]@{}
    foreach ($pair in $Variant) {
        $kv = $pair -split '=', 2
        if ($kv.Count -ne 2 -or -not $kv[0]) { Write-Host "record-parity: -Variant expects name=state, got '$pair'."; exit 2 }
        $v[$kv[0]] = $kv[1]
    }
    $row.variants = [pscustomobject]$v
}
if ($AcceptGap) {
    if ($State -ne 'gap') { Write-Host 'record-parity: -AcceptGap belongs to -State gap.'; exit 2 }
    if (-not $Evidence -or -not $Reason) { Write-Host 'record-parity: -AcceptGap needs -Evidence and -Reason.'; exit 2 }
    $row.exception = [pscustomobject][ordered]@{ acceptedOn = (Get-Date).ToString('yyyy-MM-dd'); by = 'owner'; evidence = $Evidence; note = $Reason }
}
if ($Note) { $row.note = $Note }
$row.reviewedOn = (Get-Date).ToString('yyyy-MM-dd')

$obj = [pscustomobject]$row
$problems = Test-ParityRow -Row $obj -Scope $scope -DestinationRoot $dest -TicketIds $tickets
if ($problems.Count) {
    foreach ($p in $problems) { Write-Host "record-parity: INVALID $Id`: $p" }
    exit 1
}

$existing = @($rows | Where-Object { (Get-Prop $_ 'id') -eq $Id })
foreach ($e in $existing) { [void]$rows.Remove($e) }
$rows.Add($obj)
Save-ParityRows -Rows $rows -MapFile $MapFile
Write-Host ("record-parity: {0} {1} ({2})" -f $(if ($existing.Count) { 'replaced' } else { 'added' }), $Id, $State)
exit 0
