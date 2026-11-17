#requires -Version 7.0
<#
.SYNOPSIS
    Maps ledger rows to the help pages that describe their behaviour (the `docs` field, PORT-LEDGER 0.1 rule 2).

.DESCRIPTION
    S0049. A ported file whose FastMediaSorter source changes may change what a help page says, and nothing else links
    the two. This tool writes the link into the ledger, one `docs` list per row, so that
    check-drift.ps1 prints `affected help:` for every uncarried row and tools/help/check-help.ps1 fails a mapping that
    names no page, or a page that no row names.

      map-docs.ps1 -Destination 'phone/src/main/java/com/sza/tourist/ui/sos/*' -Docs sos
          rows whose destination matches get the list [sos] (the list is replaced)
      map-docs.ps1 -Destination <glob> -Docs lights, sos -Add
          the pages are added to what the rows already name
      map-docs.ps1 -Destination <glob> -Exclude <glob> -Docs dashboard
          -Exclude narrows the match
      map-docs.ps1 -Destination <glob> -Clear
          the rows lose their `docs` field

    A glob is matched against the row's destination path (repo-relative, forward slashes): `*` stands for any run of
    characters including `/`, `?` for one character. A glob that matches no row is refused. A name must be the `help` id
    of a page of phone/src/main/assets/help/help-map.json (checked when the file exists under the destination root);
    a path (with `/`) must be an existing help page file, under phone/src/main/assets/help/ or docs/help/src/. Order and encoding of the ledger are kept by the shared writer
    (sorted by source and destination, UTF-8 without BOM, LF).

    Exit codes: 0 done (or -DryRun); 2 invalid input or a malformed ledger.

.PARAMETER Destination
    One or more globs over the destination paths of the rows to change.
.PARAMETER Exclude
    Globs that remove rows from the match.
.PARAMETER Docs
    The help page names (or repo-relative paths) the rows are mapped to.
.PARAMETER Add
    Merge into the rows' current list instead of replacing it.
.PARAMETER Clear
    Remove the `docs` field from the matching rows.
.PARAMETER DryRun
    Report what would change and write nothing.
.PARAMETER Ledger
    Ledger file; defaults to docs/port-ledger.jsonl.
.PARAMETER DestinationRoot
    Root the paths are relative to; defaults to this repository (the self-test points it at a throw-away tree).
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][string[]] $Destination,
    [string[]] $Exclude = @(),
    [string[]] $Docs = @(),
    [switch] $Add,
    [switch] $Clear,
    [switch] $DryRun,
    [string] $Ledger,
    [string] $DestinationRoot
)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "map-docs: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

if ($Clear -and ($Docs.Count -gt 0 -or $Add)) { throw '-Clear takes neither -Docs nor -Add.' }
if (-not $Clear -and $Docs.Count -eq 0) { throw 'Name the pages with -Docs, or remove the field with -Clear.' }

$ledgerPath = Get-LedgerFile $Ledger
$root = Get-DestinationRoot $DestinationRoot
$wanted = @()
if (-not $Clear) {
    $wanted = Assert-DocsList @($Docs) '-Docs'
    $mapFile = Join-Path $root 'phone\src\main\assets\help\help-map.json'
    $pageNames = $null
    if (Test-Path -LiteralPath $mapFile -PathType Leaf) {
        $map = [System.IO.File]::ReadAllText($mapFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $pageNames = @($map.surfaces | Where-Object { $_.form -eq 'page' } | ForEach-Object { [string]$_.help })
    }
    foreach ($entry in $wanted) {
        if ($entry.Contains('/')) {
            # PORT-LEDGER 0.1 rule 2: `docs` lists help pages. A path names a page or its prose source, not any file.
            if ($entry -notmatch '^(phone/src/main/assets/help/|docs/help/src/)') { throw "-Docs path '$entry' is not a help page file (phone/src/main/assets/help/.. or docs/help/src/..)." }
            if (-not (Test-Path -LiteralPath (Join-Path $root ($entry -replace '/', '\')) -PathType Leaf)) { throw "-Docs path '$entry' is not a file under $root." }
        }
        elseif ($null -ne $pageNames -and $pageNames -notcontains $entry) {
            throw "-Docs name '$entry' is not a page of the help map (pages: $($pageNames -join ', '))."
        }
    }
}

$rows = Get-LedgerRows $ledgerPath
$matched = [System.Collections.Generic.List[hashtable]]::new()
foreach ($pattern in $Destination) {
    $normalized = (($pattern -replace '\\', '/').Trim()) -replace '^\./', ''
    if ($normalized -eq '') { throw 'An empty -Destination glob is refused.' }
    $hits = @($rows | Where-Object { $_['destination'] -like $normalized })
    if ($hits.Count -eq 0) { throw "-Destination glob '$pattern' matches no row of the ledger." }
    foreach ($hit in $hits) { if (-not $matched.Contains($hit)) { $matched.Add($hit) } }
}
$kept = @($matched | Where-Object {
    $destinationPath = $_['destination']
    -not (@($Exclude | Where-Object { $destinationPath -like (($_ -replace '\\', '/').Trim()) }).Count)
})
if ($kept.Count -eq 0) { throw 'After -Exclude no row is left to change.' }

$changed = 0
foreach ($row in $kept) {
    $current = Get-RowDocs $row
    if ($Clear) {
        if ($row.ContainsKey('docs')) { $row.Remove('docs'); $changed++ }
        continue
    }
    $next = if ($Add) { $current + @($wanted | Where-Object { $current -notcontains $_ }) } else { $wanted }
    if (($current -join "`n") -ne (@($next) -join "`n") -or -not $row.ContainsKey('docs')) {
        # @() again: an `if` expression unrolls a one-entry list to a bare string, and the field must stay a list.
        $row['docs'] = @($next)
        $changed++
    }
}

if ($DryRun) {
    Write-Host "map-docs: dry run - $($kept.Count) row(s) match, $changed would change."
    exit 0
}
if ($changed -gt 0) { Save-LedgerRows $ledgerPath $rows }
Write-Host "map-docs: $($kept.Count) row(s) match, $changed changed$(if ($Clear) { ' (docs removed)' } else { " -> $($wanted -join ', ')$(if ($Add) { ' (added)' })" })."
exit 0
