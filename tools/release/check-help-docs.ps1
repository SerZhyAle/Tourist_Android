#requires -Version 7.0
<#
.SYNOPSIS
    Release gate 5 of the family gate (S0053): every help page that a port-ledger row maps to is current in every
    shipped locale - present, and byte-identical to what the help build makes of its prose and strings.

.DESCRIPTION
    CLAUDE.md section 2 rule 7 (S0049): carrying a behaviour change is not complete while the help that describes it
    is old, in any shipped locale. The ledger row's `docs` field names the pages (PORT-LEDGER 0.1 rule 2). This gate
    takes the set of pages named by any row and, for each page and each shipped locale (en, ru, uk):

      present     phone/src/main/assets/help/<locale>/<page>.html exists;
      current     the page equals what tools/help/build-help.ps1 makes from docs/help/src/<page>.json and the strings
                  of that locale. The build runs on a scratch copy of the help inputs, never on the tree under judgement
                  (the pages are render targets, canon invariant 16): a page edited by hand, or left behind by an edit
                  of its prose or of a {ui:..} string, differs from its rebuild;
      resolves    no {ui:string_name} of the page is missing from a locale's string table (the build says so).

    A path entry of `docs` is checked for existence only. The build also reports capture problems (a screenshot whose
    element bounds are missing, S0014's known red); those are listed as notes here and belong to the full help gate
    (tools/help/check-help.ps1), which the pre-flight runs as `help`.

    What this gate cannot prove, and says so: that the prose states what a carried change now does. That is a reading,
    recorded in the ticket audit of the carry ("the pages read, no change"), never a machine verdict.

    Exit codes: 0 PASS; 1 FAIL (a page missing, stale or unresolved in some locale); 2 could not run.

.PARAMETER Root
    The tree to judge; default: the repository this script belongs to.
.PARAMETER Json
    Print one JSON object instead of the text report.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Root,
    [switch] $Json
)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$Root = (Resolve-Path -LiteralPath $Root).Path
. (Join-Path $Root 'tools\port-ledger\_ledger.ps1')

$scratch = Join-Path $Root ('temp\family-gate\' + [guid]::NewGuid().ToString('N').Substring(0, 8))
function Stop-Run([string] $Message) {
    if ($Json) { [ordered]@{ verdict = 'COULD NOT RUN'; reason = $Message; exit = 2 } | ConvertTo-Json } else { Write-Host "help-docs: COULD NOT RUN ($Message)" }
    exit 2
}

try {
    $ledgerFile = Join-Path $Root 'docs\port-ledger.jsonl'
    if (-not (Test-Path -LiteralPath $ledgerFile -PathType Leaf)) { Stop-Run 'docs/port-ledger.jsonl is absent' }
    $buildScript = Join-Path $Root 'tools\help\build-help.ps1'
    if (-not (Test-Path -LiteralPath $buildScript -PathType Leaf)) { Stop-Run 'tools/help/build-help.ps1 is absent' }
    $rows = Get-LedgerRows $ledgerFile
    $locales = Get-ShippedLocaleNames $Root   # by assignment: the helper returns the list with a leading comma

    $pages = [System.Collections.Generic.SortedSet[string]]::new()
    $paths = [System.Collections.Generic.SortedSet[string]]::new()
    $mappedRows = 0
    $carriedMapped = 0
    foreach ($row in $rows) {
        $docs = Get-RowDocs $row   # by assignment, never inside @()
        if ($docs.Count -eq 0) { continue }
        $mappedRows++
        if ($row.ContainsKey('carriedOn')) { $carriedMapped++ }
        foreach ($entry in $docs) { if ($entry.Contains('/')) { [void]$paths.Add($entry) } else { [void]$pages.Add($entry) } }
    }

    $problems = [System.Collections.Generic.List[string]]::new()
    $notes = [System.Collections.Generic.List[string]]::new()
    $assetRoot = Join-Path $Root 'phone\src\main\assets\help'

    foreach ($p in $paths) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root ($p -replace '/', '\')) -PathType Leaf)) { $problems.Add("path entry '$p' is no file") }
    }
    foreach ($page in $pages) {
        foreach ($locale in $locales) {
            if (-not (Test-Path -LiteralPath (Join-Path $assetRoot "$locale\$page.html") -PathType Leaf)) { $problems.Add("$locale/$page.html is missing") }
        }
    }

    $rebuilt = 0
    if ($pages.Count -gt 0) {
        # The help build on a scratch copy of its inputs. The mapped pages are removed from the copy first, so a page the
        # build could not write is told apart from a page that is merely unchanged.
        New-Item -ItemType Directory -Force -Path $scratch | Out-Null
        # assets\identity\glyphs: the build inlines each element's glyph from the vendored identity set; a copy without it
        # rebuilt every page with an element glyph missing, so each looked stale (2026-12-02, TOURST-0094).
        foreach ($d in 'tools\help', 'docs\help', 'phone\src\main\assets\help', 'assets\identity\glyphs') {
            if (-not (Test-Path -LiteralPath (Join-Path $Root $d) -PathType Container)) { continue }
            $target = Join-Path $scratch $d
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            Copy-Item -Recurse -LiteralPath (Join-Path $Root $d) -Destination $target
        }
        # Both apps' string tables: since S0061 a page names watch screens by the watch's own strings ({wear:name}), and a
        # copy without them rebuilt every page with an e-watch entry unresolved, so each looked stale.
        foreach ($res in 'phone\src\main\res', 'wear\src\main\res') {
            if (-not (Test-Path -LiteralPath (Join-Path $Root $res) -PathType Container)) { continue }
            $resTarget = Join-Path $scratch $res
            New-Item -ItemType Directory -Force -Path $resTarget | Out-Null
            foreach ($values in Get-ChildItem -LiteralPath (Join-Path $Root $res) -Directory -Filter 'values*') {
                Copy-Item -Recurse -LiteralPath $values.FullName -Destination (Join-Path $resTarget $values.Name)
            }
        }
        New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'docs') | Out-Null
        Copy-Item -LiteralPath $ledgerFile -Destination (Join-Path $scratch 'docs\port-ledger.jsonl')
        foreach ($page in $pages) { foreach ($locale in $locales) { Remove-Item -LiteralPath (Join-Path $scratch "phone\src\main\assets\help\$locale\$page.html") -Force -ErrorAction SilentlyContinue } }

        $buildOut = & pwsh -NoProfile -File (Join-Path $scratch 'tools\help\build-help.ps1') -Pages ($pages -join ',') -Locales ($locales -join ',') 2>&1 | Out-String
        foreach ($line in ($buildOut -split "`r?`n")) {
            if ($line -notmatch 'problem:\s*(.+)$') { continue }
            $text = $Matches[1].Trim()
            if ($text -match 'unknown UI string') { $problems.Add("a {ui:..} name does not resolve: $text") } else { $notes.Add($text) }
        }
        foreach ($page in $pages) {
            foreach ($locale in $locales) {
                $fresh = Join-Path $scratch "phone\src\main\assets\help\$locale\$page.html"
                $committed = Join-Path $assetRoot "$locale\$page.html"
                if (-not (Test-Path -LiteralPath $fresh -PathType Leaf)) { $problems.Add("$locale/$page.html could not be rebuilt from its sources"); continue }
                if (-not (Test-Path -LiteralPath $committed -PathType Leaf)) { continue }
                $rebuilt++
                if ((Get-FileHash -LiteralPath $fresh -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $committed -Algorithm SHA256).Hash) {
                    $problems.Add("$locale/$page.html is not the build of its prose and strings - run tools/help/build-help.ps1 and commit the page")
                }
            }
        }
    }

    $failed = $problems.Count -gt 0
    $summary = "$mappedRows ledger row(s) map help ($carriedMapped of them carried after the port) to $($pages.Count) page(s) x $($locales.Count) locale(s) ($($locales -join ', ')); $rebuilt page file(s) compared with their rebuild; $($problems.Count) problem(s), $($notes.Count) capture note(s)"
    if ($Json) {
        [ordered]@{ verdict = $(if ($failed) { 'FAIL' } else { 'PASS' }); rows = $mappedRows; carried = $carriedMapped; pages = @($pages); locales = $locales
            compared = $rebuilt; problems = @($problems); notes = @($notes | Select-Object -Unique); exit = [int]$failed } | ConvertTo-Json -Depth 4
        exit ([int]$failed)
    }
    foreach ($x in $problems) { Write-Host "STALE    $x" }
    foreach ($x in ($notes | Select-Object -Unique)) { Write-Host "NOTE     capture (the full help gate owns it): $x" }
    Write-Host "help-docs: $(if ($failed) { 'FAIL' } else { 'PASS' }) ($summary)"
    exit ([int]$failed)
}
catch {
    Stop-Run $_.Exception.Message
}
finally {
    if (Test-Path -LiteralPath $scratch) { Remove-Item -Recurse -Force -LiteralPath $scratch -ErrorAction SilentlyContinue }
}
