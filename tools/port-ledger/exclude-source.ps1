#requires -Version 7.0
<#
.SYNOPSIS
    Resolves a NEW SOURCE by excluding it from the port scope, with a reason - the other way out besides porting it.

.DESCRIPTION
    S0052, PORT-LEDGER 0.1 rule 5. check-drift.ps1 reports `NEW SOURCE <path>` for a FastMediaSorter file that
    lies inside docs/port-scope.json, has no ledger row and no exclusion. A NEW SOURCE ends in one of two ways:

      record-port.ps1 -Source <path> -Destination <path here>     the file is ported: it gets a row
      exclude-source.ps1 -Source <path> -Reason "<why>" [-Pin]    the file is not the kit's, or not ported yet

    The reason is required and is the decision. Two forms:

      exact path + -Pin   the decision is pinned to the hash of the file as it is now (computed here, never typed):
                          it covers that version only, and the next change to the file is NEW SOURCE again
      glob or exact path  a standing exclusion (no hash): `app_v2/src/**/*SensorSeries*.kt`; use it for a family of files
                          that is not the kit's by design, never to silence a single file whose later change matters

    -Ticket Snnnn marks the exclusion as a known gap: the file is to be ported by that ticket. The check lists it as a
    `gap` and does not fail on it; the ticket removes the exclusion in the edit that ports the file.

    Refused: an empty reason; a path or glob that matches no file of the scope that needs an exclusion; -Pin on a glob;
    a second exclusion with the same glob (an exact path already pinned to an older version is re-decided instead:
    its entry is replaced). The scope file is rewritten in its fixed shape (UTF-8, LF, one entry per line).

.PARAMETER Source
    An exact path relative to the FastMediaSorter root, or a glob over such paths (`*`, `?`, `**`).
.PARAMETER Reason
    Why the file is not carried. Required.
.PARAMETER Pin
    Pin the exclusion to the file's current SHA-256. Exact paths only.
.PARAMETER Ticket
    The port ticket of a known gap (Snnnn of this repository).
.PARAMETER Date
    yyyy-MM-dd of the decision; defaults to today.
.PARAMETER SourceRoot
    FastMediaSorter root; defaults to $env:TOURIST_FMS_ROOT, then P:\ANDROID\FastMediaSorter_mob_v2.
.PARAMETER Ledger
    Ledger file; defaults to docs/port-ledger.jsonl.
.PARAMETER Scope
    Scope file; defaults to port-scope.json beside the ledger.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][string] $Source,
    [Parameter(Mandatory)][string] $Reason,
    [switch] $Pin,
    [string] $Ticket,
    [string] $Date = (Get-Date -Format 'yyyy-MM-dd'),
    [string] $SourceRoot,
    [string] $Ledger,
    [string] $Scope
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "exclude-source: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

if ($Date -notmatch '^\d{4}-\d{2}-\d{2}$') { throw "-Date '$Date' is not yyyy-MM-dd." }
if ([string]::IsNullOrWhiteSpace($Reason) -or $Reason.Trim().Length -lt 12) { throw 'A reason is required and must say why (at least a short sentence).' }
if ($Ticket -and $Ticket -notmatch '^(?:TOURST-|S)\d{4}$') { throw "-Ticket '$Ticket' is not TOURST-nnnn or Snnnn." }

$glob = ConvertTo-RelativeLedgerPath $Source 'Source'
Assert-ScopeGlob $glob '-Source'
$isGlob = $glob -match '[*?]'
if ($Pin -and $isGlob) { throw '-Pin pins one file version; a glob cannot be pinned. Name the exact path.' }

$ledgerPath = Get-LedgerFile $Ledger
$scopePath = Get-ScopeFile $Scope $ledgerPath
if (-not (Test-Path -LiteralPath $scopePath)) { throw "No scope file at $scopePath - there is nothing to exclude from." }
$sourceRootResolved = Get-SourceRoot $SourceRoot

$raw = Read-PortScopeRaw $scopePath
$scopeDocument = Get-PortScope $scopePath
$rows = Get-LedgerRows $ledgerPath
$ledgerSources = [System.Collections.Generic.HashSet[string]]::new([string[]]@($rows | ForEach-Object { $_['source'] }))
$findings = Get-ScopeFindings $scopeDocument $sourceRootResolved $ledgerSources

# What this entry would resolve: a file inside the scope that is NEW SOURCE now, or one already excluded by a pin that
# went stale (that one comes back as NEW SOURCE), matching the glob.
$matcher = [regex]::new((ConvertTo-GlobRegex $glob))
$targets = @($findings.NewSource | Where-Object { $matcher.IsMatch($_.Source) })
$alreadyUnderThisEntry = ($raw.PSObject.Properties.Name -contains 'exclude') -and (@($raw.exclude | Where-Object { $_.glob -eq $glob }).Count -gt 0)
if ($targets.Count -eq 0 -and -not $alreadyUnderThisEntry) {
    $covered = @($findings.Excluded | Where-Object { $matcher.IsMatch($_.Source) })
    if ($covered.Count -gt 0) { throw "'$glob' matches $($covered.Count) file(s), all already excluded ($($covered[0].Glob))." }
    $hasRow = @($ledgerSources | Where-Object { $matcher.IsMatch($_) })
    if ($hasRow.Count -gt 0) { throw "'$glob' matches only ported files (a ledger row exists for $($hasRow[0])); a ported file is not excluded." }
    throw "'$glob' matches no file of the port scope that needs an exclusion (a typo, or the file lies outside the scope)."
}
if ($Pin) {
    $file = Join-Path $sourceRootResolved ($glob -replace '/', '\')
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Source file '$glob' does not exist under $sourceRootResolved." }
}

$entry = [ordered]@{ glob = $glob; reason = $Reason.Trim() }
if ($Ticket) { $entry['ticket'] = $Ticket }
if ($Pin) { $entry['sourceSha256'] = Get-FileSha256 (Join-Path $sourceRootResolved ($glob -replace '/', '\')) }
$entry['decidedOn'] = $Date

$existing = if ($raw.PSObject.Properties.Name -contains 'exclude') { @($raw.exclude) } else { @() }
$replaced = $false
$kept = foreach ($old in $existing) {
    if ($old.glob -eq $glob) {
        if ($null -eq $old.PSObject.Properties['sourceSha256'] -and -not $Pin) { throw "The scope already excludes '$glob'; edit its reason in the file, or remove the entry first." }
        $replaced = $true
        continue
    }
    $old
}
$updated = @($kept) + @([pscustomobject]$entry)
if ($raw.PSObject.Properties.Name -contains 'exclude') { $raw.exclude = $updated } else { $raw | Add-Member -NotePropertyName exclude -NotePropertyValue $updated }
Save-PortScope $scopePath $raw
$count = if ($isGlob) { "$($targets.Count) file(s) now excluded" } else { 'the file is now excluded' }
$verb = if ($replaced) { 're-decided' } else { 'added' }
Write-Host "exclude-source: $verb '$glob'$(if ($Pin) { " pinned at $($entry['sourceSha256'].Substring(0, 12))" })$(if ($Ticket) { " as a gap of $Ticket" }); $count."
exit 0
