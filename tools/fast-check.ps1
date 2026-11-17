#requires -Version 7.0
<#
.SYNOPSIS
    Run a source-level check for one changed area between releases.
.DESCRIPTION
    The fast tier of CLAUDE.md section 7: each area takes 5 seconds or less. Its release counterpart runs in
    tools/release/preflight.ps1 on the judged source.
      ui       tools/strings/check-string-tables.ps1, then tools/ui/check-unified-ui.ps1
                                                          release: the same gates, plus the UI device matrix
      strings  tools/strings/check-string-tables.ps1      release: the same gate and its self-test
      help     tools/help/check-help.ps1 -SkipFreshness   release: the full gate with freshness, the walk
      docs     tools/docs/check-docs.ps1 -Check all       release: the same gate, plus tools/docs/test-docs.ps1
      site     tools/site/check-site.ps1 (pages, deck, generator staleness)   release: the same gate on the Windows runner of pages.yml
      promo    tools/promotion/assert-promotion.ps1 (S0012; 0.8 s measured 2026-11-14): forbidden terms, over-claims, listing limits and
               agreement with docs/POSITIONING.md, topics, the one contact, no analytics SDK   release: the same gate, plus test-promotion-gate.ps1
      scripts  parses each -Path script                   release: the self-tests and the build-logic tests
      drift    tools/port-ledger/check-drift.ps1 -MaxAgeDays <LagBudgetDays> (read-only; 1.3 s measured 2026-11-14): changed ported files
               (DRIFT) and, since S0052, FastMediaSorter files inside docs/port-scope.json with no row and no exclusion (NEW SOURCE);
               before it, since S0071, tools/port-ledger/check-values.ps1 -MaxAgeDays <LagBudgetDays>: the FastMediaSorter value of
               every string, dimen, colour, style or attr a ported file uses (VALUE DRIFT, VALUE GONE, UNANCHORED; docs/port-values.jsonl)
                                                          release: the same scripts without a budget - any uncarried row or key fails
      parity   tools/parity/check-parity.ps1 (read-only; 0.8 s measured 2026-11-14): active FastMediaSorter feature records inside the kit scope with no row in docs/kit-parity.jsonl
                                                          release: the same script with -FailOnGap, and tools/parity/test-parity.ps1
.NOTES
    Exit codes: 0 PASS, 1 FAIL, 2 invalid input or could not verify.
    drift: 0 nothing uncarried, or every uncarried FastMediaSorter change or new source file is within the lag budget (listed,
    not failed; an excluded file and a ticketed gap are counted, never failed); 1 a change or a new source file older than the
    budget, of unknown age, or a missing destination; 2 the check could not run. The exit code is the greater of the two
    scripts' codes: a watched value past the budget, undated or with no anchor fails the area as a file row does.
    parity: 0 every in-scope record has a sound row (open gap rows are counted, not failed); 1 a record with no row (new
    FastMediaSorter functionality) or an unsound row; 2 the check could not run.
    LagBudgetDays is the lag budget of CLAUDE.md section 2: the greatest age in days an uncarried, undecided
    FastMediaSorter change may reach (default 7). Change the figure there and here together.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('ui', 'strings', 'help', 'docs', 'site', 'promo', 'scripts', 'drift', 'parity')][string]$Area,
    [string[]]$Path,
    [ValidateRange(0, 3650)][int]$LagBudgetDays = 7
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
switch ($Area) {
    'ui' {
        # Strings first, so the last line stays the unified-ui verdict that tickets cite.
        & pwsh -NoProfile -File (Join-Path $root 'tools/strings/check-string-tables.ps1'); $strings = $LASTEXITCODE
        & pwsh -NoProfile -File (Join-Path $root 'tools/ui/check-unified-ui.ps1'); $ui = $LASTEXITCODE
        exit ([Math]::Max($strings, $ui))
    }
    'strings' { & pwsh -NoProfile -File (Join-Path $root 'tools/strings/check-string-tables.ps1'); exit $LASTEXITCODE }
    'help' { & pwsh -NoProfile -File (Join-Path $root 'tools/help/check-help.ps1') -SkipFreshness; exit $LASTEXITCODE }
    'docs' { & pwsh -NoProfile -File (Join-Path $root 'tools/docs/check-docs.ps1') -Check all; exit $LASTEXITCODE }
    'site' { & pwsh -NoProfile -File (Join-Path $root 'tools/site/check-site.ps1'); exit $LASTEXITCODE }
    'promo' { & pwsh -NoProfile -File (Join-Path $root 'tools/promotion/assert-promotion.ps1'); exit $LASTEXITCODE }
    'drift' {
        # Values first (S0071), so the last line stays the check-drift verdict that tickets cite.
        & pwsh -NoProfile -File (Join-Path $root 'tools/port-ledger/check-values.ps1') -MaxAgeDays $LagBudgetDays; $values = $LASTEXITCODE
        & pwsh -NoProfile -File (Join-Path $root 'tools/port-ledger/check-drift.ps1') -MaxAgeDays $LagBudgetDays; $drift = $LASTEXITCODE
        exit ([Math]::Max($values, $drift))
    }
    'parity' { & pwsh -NoProfile -File (Join-Path $root 'tools/parity/check-parity.ps1'); exit $LASTEXITCODE }
    'scripts' {
        if (-not $Path) { Write-Host 'fast-check: specify at least one PowerShell script with -Path'; exit 2 }
        foreach ($item in $Path) {
            if (-not (Test-Path -LiteralPath $item -PathType Leaf) -or [IO.Path]::GetExtension($item) -ne '.ps1') {
                Write-Host "fast-check: not a PowerShell script: $item"; exit 2
            }
            $tokens = $null; $errors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path -LiteralPath $item).Path, [ref]$tokens, [ref]$errors)
            if ($errors.Count) { $errors | ForEach-Object { Write-Host $_ }; Write-Host "fast-check: FAIL $item"; exit 1 }
        }
        Write-Host "fast-check: PASS ($($Path.Count) PowerShell script(s) parsed)"
        exit 0
    }
}
