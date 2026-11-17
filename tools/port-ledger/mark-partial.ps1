#requires -Version 7.0
<#
.SYNOPSIS
    Marks a ledger row as partial - the destination holds only a part of the source file - or back to full.

.DESCRIPTION
    S0052, PORT-LEDGER 0.1 rule 6. A seam file is a FastMediaSorter file of which only a part was ported (the camera
    torch out of DeviceActionHandler, the SOS routes out of PhoneWearListenerService, one field of a settings payload).
    Its row always watched the whole source file; marking it partial adds `kind: partial` and a `region` that names the
    ported part, so that when the source drifts the report says "only part of this file is carried here" and names the
    part, and the carrier reads the change against that part first.

      mark-partial.ps1 -Source <fms path> -Destination <path here> -Region "<what is ported>"
      mark-partial.ps1 -Source <fms path> -Destination <path here> -Full       the row is a whole-file port again

    Only `kind` and `region` change: no hash, no date, no decision, no docs. The exit code of the drift check is not
    affected by the kind. Run it for a row that exists; it never adds a row (record-port.ps1 does).

.PARAMETER Source
    Path of the source file relative to the FastMediaSorter root, as the row holds it.
.PARAMETER Destination
    Path of the ported file relative to this repository's root, as the row holds it.
.PARAMETER Region
    The ported part, in words: a class, a function, a field, a set of routes. Required unless -Full.
.PARAMETER Full
    Remove `kind` and `region`: the row is a whole-file port.
.PARAMETER Ledger
    Ledger file; defaults to docs/port-ledger.jsonl.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][string] $Source,
    [Parameter(Mandatory)][string] $Destination,
    [string] $Region,
    [switch] $Full,
    [string] $Ledger
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "mark-partial: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

if ($Full -and $Region) { throw '-Full and -Region exclude each other.' }
if (-not $Full -and [string]::IsNullOrWhiteSpace($Region)) { throw 'A partial row needs -Region: say which part of the source file is ported.' }

$ledgerPath = Get-LedgerFile $Ledger
$sourceRel = ConvertTo-RelativeLedgerPath $Source 'Source'
$destinationRel = ConvertTo-RelativeLedgerPath $Destination 'Destination'
$rows = Get-LedgerRows $ledgerPath
$found = Find-Rows $rows $sourceRel $destinationRel
if ($found.Count -ne 1) { throw "Needs exactly one ledger row for $sourceRel -> $destinationRel, found $($found.Count)." }

$row = $found[0]
if ($Full) {
    $row.Remove('kind'); $row.Remove('region')
    Save-LedgerRows $ledgerPath $rows
    Write-Host "mark-partial: $sourceRel is a whole-file port again."
    exit 0
}
$row['kind'] = 'partial'
$row['region'] = $Region.Trim()
$null = Assert-RowKind $row $sourceRel
Save-LedgerRows $ledgerPath $rows
Write-Host "mark-partial: $sourceRel -> $destinationRel is partial: $($row['region'])"
exit 0
