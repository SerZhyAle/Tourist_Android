#requires -Version 7.0
<#
.SYNOPSIS
    The family release gate (S0053): six release-blocking checks that keep this product the standalone, parallel member
    of the FastMediaSorter family it was ordered to be, ending in one written PASS or FAIL line that names the version.

.DESCRIPTION
    Run by tools/release/preflight.ps1 on the judged source, and runnable by hand on any tree:

      family-drift         no FastMediaSorter change left uncarried and undecided (check-drift.ps1, release form, no budget)
      family-new-source    no FastMediaSorter file inside docs/port-scope.json with no ledger row and no exclusion (same
                           script, S0052); a product with no scope file is blind to it and fails
      family-parity        no active FastMediaSorter feature record of the kit scope without a row in the parity map, no
                           invalid row, and no open gap row without an owner exception
                           (check-parity.ps1 -FailOnGap, S0051; the exception mechanism is S0053's)
      family-contracts     every contract pointer names the registry's version, or an exception covers it
                           (check-contract-versions.ps1; read-only on the catalog)
      family-help-docs     every help page a ledger row maps to is current in every shipped locale (check-help-docs.ps1)
      family-independence  the release build and the unit suites read no FastMediaSorter file (check-independence.ps1)

    Each gate is one child process, timed, and ends PASS, FAIL or OPEN (the gate could not run: an absent source root or
    catalog is no verdict, and no verdict stops the release). The last line is the one written verdict:

        FAMILY GATE: PASS for <version> - 6 of 6 gates PASS
        FAMILY GATE: FAIL for <version> - 3 of 6 gates PASS; not PASS: family-parity, family-help-docs, ..

    The device half of the independence proof (installed with FastMediaSorter absent, then beside it, then updated)
    cannot run here: it is written in tools/release/README.md and recorded as manual review checks.

    Exit codes: 0 verdict PASS; 1 verdict FAIL (a gate failed or could not run); 2 invalid input.

.PARAMETER Root
    The tree to judge (the judged source of the pre-flight); default: the repository this script belongs to. The gate
    scripts of that tree are the ones that run.
.PARAMETER Version
    The version the verdict names. The pre-flight passes the candidate version; a hand run says `unversioned`.
.PARAMETER SourceRoot
    The FastMediaSorter root for the drift and parity checks; default: their own rule (TOURIST_FMS_ROOT, then the workstation).
.PARAMETER OutDir
    A directory to write family-gate.json to (the pre-flight's output folder).
.PARAMETER Json
    Print the result as one JSON object instead of the text report.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Root,
    [string] $Version = 'unversioned',
    [string] $SourceRoot,
    [string] $OutDir,
    [switch] $Json
)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
if (-not (Test-Path -LiteralPath $Root -PathType Container)) { Write-Host "family-gate: root '$Root' not found"; exit 2 }
$Root = (Resolve-Path -LiteralPath $Root).Path

$results = [System.Collections.Generic.List[object]]::new()
function Add-Gate([string] $Id, [string] $Status, [string] $Detail, [double] $Seconds) {
    $results.Add([pscustomobject]@{ id = $Id; status = $Status; detail = $Detail; seconds = [math]::Round($Seconds, 2) })
}

# One gate script, one child process; the JSON object it prints (or its absence) is the evidence.
function Invoke-Gate([string] $Script, [string[]] $ScriptArgs) {
    $path = Join-Path $Root $Script
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return [pscustomobject]@{ Code = 2; Json = $null; Text = "$Script is absent" } }
    $out = & pwsh -NoProfile -File $path @ScriptArgs 2>&1 | Out-String
    $code = $LASTEXITCODE
    $obj = $null
    $start = $out.IndexOf('{')
    if ($start -ge 0) { try { $obj = $out.Substring($start) | ConvertFrom-Json } catch { $obj = $null } }
    return [pscustomobject]@{ Code = $code; Json = $obj; Text = $out.Trim() }
}
function Get-Last([string] $Text) { ($Text -split "`r?`n" | Where-Object { $_ } | Select-Object -Last 1) }
# Why a gate could not run: the reason its own JSON gives, else the last line it printed.
function Get-Why($Result) {
    if ($null -ne $Result.Json -and $null -ne $Result.Json.PSObject.Properties['reason']) { return [string]$Result.Json.reason }
    return (Get-Last $Result.Text)
}

$sourceArgs = if ($SourceRoot) { @('-SourceRoot', $SourceRoot) } else { @() }

# --- gates 1 and 2: the drift check, one run -------------------------------------------------------
$sw = [Diagnostics.Stopwatch]::StartNew()
$drift = Invoke-Gate 'tools\port-ledger\check-drift.ps1' (@('-Json') + $sourceArgs)
$driftSeconds = $sw.Elapsed.TotalSeconds
if ($drift.Code -eq 2 -or $null -eq $drift.Json) {
    $why = "could not run: $(Get-Why $drift)"
    Add-Gate 'family-drift' 'OPEN' $why $driftSeconds
    Add-Gate 'family-new-source' 'OPEN' $why 0
}
else {
    $uncarried = @($drift.Json.uncarried)
    $drifted = @($uncarried | Where-Object { $_.state -ne 'NEW SOURCE' })
    $fresh = @($uncarried | Where-Object { $_.state -eq 'NEW SOURCE' })
    $detail1 = if ($drifted.Count) { "$($drifted.Count) of $($drift.Json.rows) row(s) uncarried and undecided, e.g. $($drifted[0].source)" } else { "$($drift.Json.rows) row(s): $($drift.Json.inStep) in step, $($drift.Json.decided) decided, none uncarried" }
    Add-Gate 'family-drift' $(if ($drifted.Count) { 'FAIL' } else { 'PASS' }) $detail1 $driftSeconds
    if ($null -eq $drift.Json.scope) {
        Add-Gate 'family-new-source' 'FAIL' 'no docs/port-scope.json: the check is blind to a file added to FastMediaSorter' 0
    }
    else {
        $detail2 = if ($fresh.Count) { "$($fresh.Count) new source file(s) with no row and no exclusion, e.g. $($fresh[0].source)" } else { "scope $($drift.Json.scope.files) file(s), $($drift.Json.scope.excluded) excluded ($($drift.Json.scope.gaps) ticketed gap(s)), none new" }
        Add-Gate 'family-new-source' $(if ($fresh.Count) { 'FAIL' } else { 'PASS' }) $detail2 0
    }
}

# --- gate 3: feature parity ----------------------------------------------------------------------
$sw.Restart()
$parity = Invoke-Gate 'tools\parity\check-parity.ps1' (@('-FailOnGap', '-Json') + $sourceArgs)
if ($parity.Code -eq 2 -or $null -eq $parity.Json) { Add-Gate 'family-parity' 'OPEN' "could not run: $(Get-Why $parity)" $sw.Elapsed.TotalSeconds }
else {
    $c = $parity.Json.counts
    $accepted = if ($c.gapAccepted) { ", $($c.gapAccepted) gap(s) accepted by the owner" } else { '' }
    $detail3 = "$($c.rows) row(s) for $($c.inScope) in-scope record(s): $($c.new) new, $($c.invalid) invalid, $($c.gap) open gap(s) without an owner exception$accepted"
    if ($c.gap -gt 0) { $detail3 += "; open: $((@($parity.Json.gaps | ForEach-Object { $_.ticket }) | Sort-Object -Unique) -join ', ')" }
    Add-Gate 'family-parity' $(if ($parity.Code -eq 0) { 'PASS' } else { 'FAIL' }) $detail3 $sw.Elapsed.TotalSeconds
}

# --- gates 4 to 6: the scripts of this ticket -------------------------------------------------------
$gateScripts = @(
    @{ id = 'family-contracts'; script = 'tools\release\check-contract-versions.ps1'; label = 'pointer ids' },
    @{ id = 'family-help-docs'; script = 'tools\release\check-help-docs.ps1'; label = 'help pages' },
    @{ id = 'family-independence'; script = 'tools\release\check-independence.ps1'; label = 'build files' })
foreach ($g in $gateScripts) {
    $sw.Restart()
    $r = Invoke-Gate $g.script @('-Root', $Root, '-Json')
    $seconds = $sw.Elapsed.TotalSeconds
    if ($r.Code -eq 2 -or $null -eq $r.Json) { Add-Gate $g.id 'OPEN' "could not run: $(Get-Why $r)" $seconds; continue }
    $j = $r.Json
    switch ($g.id) {
        'family-contracts' {
            $detail = "$($j.pointers) pointer id(s): $($j.equal) equal to the catalog, $(@($j.covered).Count) under an exception, $(@($j.behind).Count) behind, $(@($j.problems).Count) malformed"
            if (@($j.behind).Count) { $detail += "; first: $(@($j.behind)[0])" } elseif (@($j.problems).Count) { $detail += "; first: $(@($j.problems)[0])" }
        }
        'family-help-docs' {
            $detail = "$($j.rows) mapped row(s), $(@($j.pages).Count) page(s) x $(@($j.locales).Count) locale(s), $($j.compared) compared with their rebuild, $(@($j.problems).Count) problem(s)"
            if (@($j.problems).Count) { $detail += "; first: $(@($j.problems)[0])" }
        }
        default {
            $detail = "$($j.buildSurfaceFiles) build-surface file(s) and $($j.toolFiles) script(s) scanned, $(@($j.findings).Count) read(s) of the other product"
            if (@($j.findings).Count) { $f = @($j.findings)[0]; $detail += "; first: $($f.file):$($f.line) $($f.token)" }
        }
    }
    Add-Gate $g.id $(if ($r.Code -eq 0) { 'PASS' } else { 'FAIL' }) $detail $seconds
}

$passing = @($results | Where-Object status -eq 'PASS')
$notPass = @($results | Where-Object status -ne 'PASS')
$verdict = if ($notPass.Count -eq 0) { 'PASS' } else { 'FAIL' }
$line = "FAMILY GATE: $verdict for $Version - $($passing.Count) of $($results.Count) gates PASS" + $(if ($notPass.Count) { "; not PASS: $(($notPass | ForEach-Object { if ($_.status -eq 'OPEN') { "$($_.id) (could not run)" } else { $_.id } }) -join ', ')" } else { '' })

$result = [ordered]@{ verdict = $verdict; version = $Version; line = $line; judgedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'); root = $Root
    gates = @($results); exit = [int]($verdict -ne 'PASS') }
if ($OutDir) {
    if (-not (Test-Path -LiteralPath $OutDir -PathType Container)) { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }
    $result | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $OutDir 'family-gate.json') -Encoding utf8
}
if ($Json) { $result | ConvertTo-Json -Depth 5; exit $result.exit }
foreach ($g in $results) { Write-Host ("  {0,-5} {1,-19} {2} ({3} s)" -f $g.status, $g.id, $g.detail, $g.seconds) }
Write-Host $line
exit $result.exit
