#requires -Version 7.0
<#
.SYNOPSIS
    Records a ported file in the port ledger, or records that a later FastMediaSorter change was carried.

.DESCRIPTION
    Handoff section 6a, mechanism 2: every file ported from FastMediaSorter has a row - source path,
    the source's SHA-256 at port time, destination path, port date. The hash is always computed from the
    source file as it is now; nobody types one.

      record-port.ps1 -Source app_v2/src/main/java/.../Foo.kt -Destination phone/src/main/java/.../Foo.kt
          adds the row; refused if the pair is already in the ledger, and refused if the destination
          already has a row from another source (one destination has one source)

      record-port.ps1 -Source .../Foo.kt -Destination .../Foo.kt -Refresh
          the destination now carries FastMediaSorter's newer version: the row takes the source's
          current hash, gains carriedOn, and drops any decision made about an older version

    Run it after the destination file is in place. The destination must exist.

.PARAMETER Source
    Path of the source file relative to the FastMediaSorter root.
.PARAMETER Destination
    Path of the ported file relative to this repository's root.
.PARAMETER Refresh
    Record a carried change on an existing row instead of adding one.
.PARAMETER Docs
    The help pages (by name, or by repo-relative path) that describe the file's behaviour, written as the row's
    `docs` field (S0049, PORT-LEDGER 0.1 rule 2). On a new row it sets the field; with -Refresh it replaces the
    row's list; without it a refresh keeps what the row has. map-docs.ps1 maps many rows at once.
.PARAMETER Region
    A new row only: the destination holds only a part of the source file (a seam). The row becomes `kind: partial` with this
    text as its `region` (PORT-LEDGER 0.1 rule 6, S0052). mark-partial.ps1 does it for a row that exists; a refresh keeps
    the row's kind and region.
.PARAMETER Date
    yyyy-MM-dd to record; defaults to today.
.PARAMETER SourceRoot
    FastMediaSorter root; defaults to $env:TOURIST_FMS_ROOT, then P:\ANDROID\FastMediaSorter_mob_v2.
.PARAMETER Ledger
    Ledger file; defaults to docs/port-ledger.jsonl.
.PARAMETER DestinationRoot
    Root the destination paths are relative to; defaults to this repository (the self-test points it
    at a throw-away tree).
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][string] $Source,
    [Parameter(Mandatory)][string] $Destination,
    [switch] $Refresh,
    [string[]] $Docs,
    [string] $Region,
    [string] $Date = (Get-Date -Format 'yyyy-MM-dd'),
    [string] $SourceRoot,
    [string] $Ledger,
    [string] $DestinationRoot
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "record-port: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

if ($Date -notmatch '^\d{4}-\d{2}-\d{2}$') { throw "-Date '$Date' is not yyyy-MM-dd." }

$ledgerPath = Get-LedgerFile $Ledger
$sourceRootResolved = Get-SourceRoot $SourceRoot
$destinationRootResolved = Get-DestinationRoot $DestinationRoot
$sourceRel = ConvertTo-RelativeLedgerPath $Source 'Source'
$destinationRel = ConvertTo-RelativeLedgerPath $Destination 'Destination'

$sourceFile = Join-Path $sourceRootResolved $sourceRel
if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) {
    throw "Source file '$sourceRel' does not exist under $sourceRootResolved."
}
$destinationFile = Join-Path $destinationRootResolved $destinationRel
if (-not (Test-Path -LiteralPath $destinationFile -PathType Leaf)) {
    throw "Destination file '$destinationRel' does not exist yet; port the file first, then record it."
}

$docsList = $null
if ($PSBoundParameters.ContainsKey('Docs')) { $docsList = Assert-DocsList @($Docs) '-Docs' }
if ($Region -and $Refresh) { throw '-Region applies to a new row; use mark-partial.ps1 to change the kind of an existing row.' }
if ($PSBoundParameters.ContainsKey('Region') -and [string]::IsNullOrWhiteSpace($Region)) { throw '-Region is empty: name the ported part.' }

$rows = Get-LedgerRows $ledgerPath
$existing = Find-Rows $rows $sourceRel $destinationRel
$hash = Get-FileSha256 $sourceFile
$destinationHash = Get-FileSha256 $destinationFile

if ($Refresh) {
    if ($existing.Count -ne 1) { throw "-Refresh needs exactly one ledger row for $sourceRel -> $destinationRel, found $($existing.Count)." }
    $previousHash = $existing[0]['sourceSha256']
    $existing[0]['sourceSha256'] = $hash
    $existing[0]['destinationSha256'] = $destinationHash
    $existing[0]['carriedOn'] = $Date
    $existing[0].Remove('decision')
    if ($null -ne $docsList) { $existing[0]['docs'] = $docsList }
    Save-LedgerRows $ledgerPath $rows
    if ($previousHash -eq $hash) {
        Write-Host "record-port: $sourceRel was already at $($hash.Substring(0, 12)); carriedOn set to $Date."
    }
    else {
        Write-Host "record-port: $sourceRel carried, $($previousHash.Substring(0, 12)) -> $($hash.Substring(0, 12))."
    }
    # A carry is complete only with its documentation (CLAUDE.md section 2 rule 2, S0049): say what is still owed.
    $mapped = Get-RowDocs $existing[0]
    if ($mapped.Count -gt 0) {
        Write-Host "record-port: affected help: $($mapped -join ', ') - the carry is complete only when its prose and the strings it names are updated in every shipped locale."
    }
    else {
        Write-Host 'record-port: affected help: none mapped - confirm that no help page, string, README or listing sentence describes this behaviour (map-docs.ps1 maps a row).'
    }
    exit 0
}

if ($existing.Count -gt 0) {
    throw "The ledger already has $sourceRel -> $destinationRel. Use -Refresh to record a carried change."
}
$conflicts = @($rows | Where-Object { $_['destination'] -eq $destinationRel })
if ($conflicts.Count -gt 0) {
    throw "The ledger already ports $($conflicts[0]['source']) to $destinationRel; one destination has one source."
}

$newRow = @{ source = $sourceRel; sourceSha256 = $hash; destination = $destinationRel; destinationSha256 = $destinationHash; portedOn = $Date }
if ($null -ne $docsList) { $newRow['docs'] = $docsList }
if ($Region) { $newRow['kind'] = 'partial'; $newRow['region'] = $Region.Trim() }
$rows.Add($newRow)
Save-LedgerRows $ledgerPath $rows
Write-Host "record-port: $sourceRel -> $destinationRel at $($hash.Substring(0, 12))."
if ($null -eq $docsList) {
    Write-Host 'record-port: no -Docs given - if a help page describes this behaviour, name it (-Docs <page>, or map-docs.ps1 later).'
}
exit 0
