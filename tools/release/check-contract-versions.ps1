#requires -Version 7.0
<#
.SYNOPSIS
    Release gate 4 of the family gate (S0053): every contract pointer names the version the catalog registry names, or
    a version exception covers the difference. Read-only on the catalog.

.DESCRIPTION
    The pointers are docs/contracts/README.md (one row per pointer file: contract ids in column 2, versions in
    column 3, positionally) and docs/contracts/UNIFIED-UI.md (one row per unified UI contract). The registry is the
    catalog's _meta/REGISTRY.md, section 1, the `Version` column of each contract id. The catalog is located by the
    sentence of CLAUDE.md "in the catalog at `<path>`", as tools/release/preflight.ps1 does; -Catalog overrides it.

    A pointer whose version differs from the registry's is a FAIL unless docs/contracts/README.md carries a row of
    its section "## Version exceptions" for that contract:

        | Contract | Catalog version decided against | Reason |

    The exception is pinned to the catalog version it was written about, like a drift decision: when the catalog
    moves again the pointer is behind again and the row no longer covers it. An exception has no end date and no
    renewal (the catalog's no-deadlines rule, RULES.md section 7, 2026-11-16; S0084): the Until column and its date
    comparison are gone, and no release is blocked because a date passed. The catalog is never written; a stale
    pointer is brought current by reading the contract's change rows and editing the pointer (S0047), not by this gate.

    Exit codes: 0 PASS; 1 FAIL (a pointer behind the catalog with no covering exception, a pointer naming a contract
    the registry lacks, or a malformed pointer row); 2 could not run (no pointer table, catalog or registry unreadable) -
    the preflight reports that as OPEN, never as PASS.

.PARAMETER Root
    The repository root whose pointers are judged; default: the repository this script belongs to.
.PARAMETER Catalog
    The catalog root (the folder holding _meta/REGISTRY.md); default: read from Root's CLAUDE.md.
.PARAMETER Json
    Print one JSON object instead of the text report.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Root,
    [string] $Catalog,
    [switch] $Json
)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }

function Stop-Run([string] $Message) {
    if ($Json) { [ordered]@{ verdict = 'COULD NOT RUN'; reason = $Message; exit = 2 } | ConvertTo-Json } else { Write-Host "contract-versions: COULD NOT RUN ($Message)" }
    exit 2
}

try {
    $readme = Join-Path $Root 'docs\contracts\README.md'
    $unified = Join-Path $Root 'docs\contracts\UNIFIED-UI.md'
    if (-not (Test-Path -LiteralPath $readme -PathType Leaf)) { Stop-Run 'docs/contracts/README.md is absent' }
    if (-not $Catalog) {
        $claudeFile = Join-Path $Root 'CLAUDE.md'
        if (-not (Test-Path -LiteralPath $claudeFile -PathType Leaf)) { Stop-Run 'CLAUDE.md is absent, so the catalog cannot be located' }
        $claude = [IO.File]::ReadAllText($claudeFile, [Text.Encoding]::UTF8)
        if ($claude -match 'in the catalog at `([^`]+)`') { $Catalog = $Matches[1] } else { Stop-Run 'CLAUDE.md does not name the catalog' }
    }
    $registryFile = Join-Path $Catalog '_meta\REGISTRY.md'
    if (-not (Test-Path -LiteralPath $registryFile -PathType Leaf)) { Stop-Run "the registry is not readable at $registryFile" }

    # The catalog side: id -> version, section 1 of the registry only: from the header `| Id | Folder | Version |` to the
    # next heading. The table may be split by blank lines (a rendered break does not end the section), so only a heading ends it.
    $catalogVersion = @{}
    $inTable = $false
    foreach ($line in [IO.File]::ReadLines($registryFile, [Text.Encoding]::UTF8)) {
        if (-not $inTable) { if ($line -match '^\| Id \| Folder \| Version \|') { $inTable = $true }; continue }
        if ($line -match '^#') { break }
        if ($line -match '^\| `([A-Z][A-Z0-9-]*)` \| [^|]+ \| ([0-9][0-9.]*) \|') { $catalogVersion[$Matches[1]] = $Matches[2] }
    }
    if ($catalogVersion.Count -eq 0) { Stop-Run 'the registry holds no contract table' }

    # The pointer side.
    $pointers = [System.Collections.Generic.List[object]]::new()
    $problems = [System.Collections.Generic.List[string]]::new()
    $inExceptions = $false
    $exceptions = [System.Collections.Generic.List[object]]::new()
    foreach ($line in [IO.File]::ReadLines($readme, [Text.Encoding]::UTF8)) {
        if ($line -match '^#{1,6} Version exceptions\s*$') { $inExceptions = $true; continue }
        if ($inExceptions -and $line -match '^#{1,6} ') { $inExceptions = $false }
        if ($inExceptions) {
            if ($line -match '^\| `([A-Z][A-Z0-9-]*)` \| ([0-9][0-9.]*) \| (.+) \|\s*$') {
                $exceptions.Add([pscustomobject]@{ id = $Matches[1]; catalog = $Matches[2]; reason = $Matches[3].Trim() })
            }
            continue
        }
        if ($line -notmatch '^\| \[') { continue }
        $cells = @($line -split '\|' | ForEach-Object { $_.Trim() })
        # | Pointer | Contract | Version | Read | Role | State |  -> cells[0] is empty, [1] pointer, [2] contract, [3] version
        if ($cells.Count -lt 5) { $problems.Add("malformed pointer row: $($cells[1])"); continue }
        $ids = @([regex]::Matches($cells[2], '`([A-Z][A-Z0-9-]*)`') | ForEach-Object { $_.Groups[1].Value })
        $versions = @($cells[3] -split '\s*/\s*' | Where-Object { $_ })
        if ($ids.Count -eq 0 -or $ids.Count -ne $versions.Count) { $problems.Add("pointer $($cells[1]): $($ids.Count) contract id(s) against $($versions.Count) version(s)"); continue }
        for ($i = 0; $i -lt $ids.Count; $i++) { $pointers.Add([pscustomobject]@{ id = $ids[$i]; version = $versions[$i]; from = 'docs/contracts/README.md' }) }
    }
    if (Test-Path -LiteralPath $unified -PathType Leaf) {
        $unifiedRows = 0
        foreach ($line in [IO.File]::ReadLines($unified, [Text.Encoding]::UTF8)) {
            if ($line -match '^\| ([A-Z][A-Z0-9-]*) \| ([0-9][0-9.]*) \|') { $pointers.Add([pscustomobject]@{ id = $Matches[1]; version = $Matches[2]; from = 'docs/contracts/UNIFIED-UI.md' }); $unifiedRows++ }
        }
        if ($unifiedRows -eq 0) { $problems.Add('docs/contracts/UNIFIED-UI.md has no contract row') }
    }
    if ($pointers.Count -eq 0 -and $problems.Count -eq 0) { Stop-Run 'no pointer row was read' }

    $equal = 0
    $covered = [System.Collections.Generic.List[string]]::new()
    $behind = [System.Collections.Generic.List[string]]::new()
    foreach ($pointer in $pointers) {
        if (-not $catalogVersion.ContainsKey($pointer.id)) { $problems.Add("$($pointer.id) ($($pointer.from)) is not in the registry"); continue }
        $current = $catalogVersion[$pointer.id]
        if ($pointer.version -eq $current) { $equal++; continue }
        $cover = @($exceptions | Where-Object { $_.id -eq $pointer.id })
        if ($cover.Count -eq 0) { $behind.Add("$($pointer.id) pointer $($pointer.version), catalog $current - read the change rows and update the pointer, or write a row in 'Version exceptions'"); continue }
        $row = $cover[0]
        if ($row.catalog -ne $current) { $behind.Add("$($pointer.id) pointer $($pointer.version), catalog $current - the exception was written against $($row.catalog), so it no longer covers it"); continue }
        $covered.Add("$($pointer.id) pointer $($pointer.version), catalog $current, exception with no end date")
    }
    $failed = $behind.Count -gt 0 -or $problems.Count -gt 0
    $summary = "$($pointers.Count) pointer id(s): $equal equal to the catalog, $($covered.Count) behind under an exception, $($behind.Count) behind with none, $($problems.Count) malformed"

    if ($Json) {
        [ordered]@{ verdict = $(if ($failed) { 'FAIL' } else { 'PASS' }); pointers = $pointers.Count; equal = $equal; covered = @($covered); behind = @($behind); problems = @($problems); catalog = $Catalog; exit = [int]$failed } | ConvertTo-Json -Depth 4
        exit ([int]$failed)
    }
    foreach ($b in $behind) { Write-Host "BEHIND   $b" }
    foreach ($p in $problems) { Write-Host "PROBLEM  $p" }
    foreach ($c in $covered) { Write-Host "COVERED  $c" }
    Write-Host "contract-versions: $(if ($failed) { 'FAIL' } else { 'PASS' }) ($summary)"
    exit ([int]$failed)
}
catch {
    Stop-Run $_.Exception.Message
}
