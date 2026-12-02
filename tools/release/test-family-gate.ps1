#requires -Version 7.0
<#
.SYNOPSIS
    Self-test of the family release gate (S0053): the contract-versions, independence and help-docs checks and the
    orchestrator, on throw-away trees under temp/. Release tier as a whole; each -Section is a short run.

.DESCRIPTION
    Sections (default: all):
      contracts      check-contract-versions.ps1 on a fixture catalog and fixture pointers
      independence   check-independence.ps1 on fixture trees
      help           check-help-docs.ps1 on a copy of the help tooling and its pages
      gate           check-family-gate.ps1: one verdict line naming the version, PASS, and a red gate
      gate-open      check-family-gate.ps1: a gate that cannot run is OPEN and fails the verdict; a new source file is gate 2

    Touches neither FastMediaSorter nor this repository's files. Exit codes: 0 every case passed, 1 a case failed.

.PARAMETER Section
    One section name, or all.
#>
[CmdletBinding()]
param([ValidateSet('all', 'contracts', 'independence', 'help', 'gate', 'gate-open')][string] $Section = 'all')
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$work = Join-Path $repo ('temp\family-gate-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$utf8 = [System.Text.UTF8Encoding]::new($false)
$failures = 0
$cases = 0

function Write-Utf8([string] $Path, [string] $Text) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    [System.IO.File]::WriteAllText($Path, $Text, $utf8)
}
function Invoke-Child([string] $Script, [string[]] $ScriptArgs = @()) {
    $out = & pwsh -NoProfile -File (Join-Path $repo $Script) @ScriptArgs 2>&1 | Out-String
    return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Assert([string] $Case, $Result, [int] $Code, [string[]] $Contains = @(), [string[]] $Lacks = @()) {
    $script:cases++
    $ok = $Result.Code -eq $Code
    foreach ($c in $Contains) { if ($Result.Out -notmatch [regex]::Escape($c)) { $ok = $false } }
    foreach ($c in $Lacks) { if ($Result.Out -match [regex]::Escape($c)) { $ok = $false } }
    if ($ok) { Write-Host "PASS  $Case" }
    else { $script:failures++; Write-Host "FAIL  $Case (exit $($Result.Code), expected $Code)"; Write-Host ($Result.Out.TrimEnd() -replace '(?m)^', '      ') }
}
function Copy-Files([string] $To, [string[]] $Relative) {
    foreach ($r in $Relative) {
        $target = Join-Path $To $r
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath (Join-Path $repo $r) -Destination $target
    }
}

# ---------------------------------------------------------------- contracts
function New-ContractTree([string] $Name, [string] $Pointers, [string] $Registry, [string] $Exceptions = '', [string] $Unified = $null) {
    $root = Join-Path $work $Name
    $catalog = Join-Path $work "$Name-catalog"
    Write-Utf8 (Join-Path $root 'CLAUDE.md') "Shared contracts live outside this repository, in the catalog at ``$catalog`` - the one file here that names it.`n"
    Write-Utf8 (Join-Path $root 'docs\contracts\README.md') ("# Pointers`n`n| Pointer | Contract | Version | Read | Role | State |`n| --- | --- | --- | --- | --- | --- |`n" + $Pointers + "`n`n## Version exceptions`n`n| Contract | Catalog version decided against | Reason |`n| --- | --- | --- |`n" + $Exceptions)
    if ($Unified) { Write-Utf8 (Join-Path $root 'docs\contracts\UNIFIED-UI.md') ("# Unified UI`n`n| Id | Version read | Home | Role |`n| --- | --- | --- | --- |`n" + $Unified) }
    if ($Registry) { Write-Utf8 (Join-Path $catalog '_meta\REGISTRY.md') ("# Registry`n`n## 1. Contracts`n`n| Id | Folder | Version | Status | Owner |`n| --- | --- | --- | --- | --- |`n" + $Registry + "`n`n## 2. Next`n| ``OTHER`` | [``o/``](../o/README.md) | 9.9 | active | x |`n") }
    return $root
}
function Invoke-Contracts([string] $Root) { Invoke-Child 'tools\release\check-contract-versions.ps1' @('-Root', $Root) }

function Test-Contracts {
    $reg = "| ``AAA`` | [``a/``](../a/README.md) | 1.2 | active | shared |`n| ``BBB`` | [``b/``](../b/README.md) | 0.8 | draft | shared |`n`n| ``CCC`` | [``c/``](../c/README.md) | 2.0 | active | shared |"
    $ptr = "| [A.md](A.md) | ``AAA``, ``BBB`` | 1.2 / 0.8 | 2026-11-14 | consumer | ok |`n| [C.md](C.md) | ``CCC`` | 2.0 | 2026-11-14 | consumer | ok |"
    $root = New-ContractTree 'c-unified-missing' $ptr $reg '' "| DDD | 3.1 | ``d/`` | consumer |"
    Assert 'a unified-UI pointer id the registry lacks fails' (Invoke-Contracts $root) 1 @('DDD (docs/contracts/UNIFIED-UI.md) is not in the registry')
    $regD = $reg + "`n| ``DDD`` | [``d/``](../d/README.md) | 3.1 | active | shared |"
    $root = New-ContractTree 'c-equal' $ptr $regD '' "| DDD | 3.1 | ``d/`` | consumer |"
    Assert 'equal versions pass: positional ids and versions, a registry table split by a blank line, a unified-UI id' (Invoke-Contracts $root) 0 @('contract-versions: PASS', '4 pointer id(s): 4 equal')
    $behind = "| [A.md](A.md) | ``AAA``, ``BBB`` | 1.1 / 0.8 | 2026-11-14 | consumer | ok |`n| [C.md](C.md) | ``CCC`` | 2.0 | 2026-11-14 | consumer | ok |"
    $root = New-ContractTree 'c-behind' $behind $reg
    Assert 'a pointer behind the registry fails and names both versions' (Invoke-Contracts $root) 1 @('BEHIND   AAA pointer 1.1, catalog 1.2', 'contract-versions: FAIL')
    $root = New-ContractTree 'c-covered' $behind $reg "| ``AAA`` | 1.2 | waiting for S0099 |"
    Assert 'an exception pinned to the catalog version covers the difference, with no end date' (Invoke-Contracts $root) 0 @('COVERED  AAA pointer 1.1, catalog 1.2', 'exception with no end date', 'contract-versions: PASS')
    $root = New-ContractTree 'c-pinned' $behind $reg "| ``AAA`` | 1.0 | decided against an older catalog |"
    Assert 'an exception written against another catalog version covers nothing' (Invoke-Contracts $root) 1 @('no longer covers it')
    $unknown = "| [Z.md](Z.md) | ``ZZZ`` | 1.0 | 2026-11-14 | consumer | ok |"
    $root = New-ContractTree 'c-unknown' $unknown $reg
    Assert 'a pointer naming a contract the registry lacks fails' (Invoke-Contracts $root) 1 @('ZZZ (docs/contracts/README.md) is not in the registry')
    $mismatch = "| [A.md](A.md) | ``AAA``, ``BBB`` | 1.2 | 2026-11-14 | consumer | ok |"
    $root = New-ContractTree 'c-count' $mismatch $reg
    Assert 'two ids against one version is a malformed row' (Invoke-Contracts $root) 1 @('2 contract id(s) against 1 version(s)')
    $root = New-ContractTree 'c-nocatalog' $ptr $null
    Assert 'an unreadable registry is exit 2, never a pass' (Invoke-Contracts $root) 2 @('COULD NOT RUN', 'registry is not readable')
}

# ---------------------------------------------------------------- independence
function New-BuildTree([string] $Name, [hashtable] $Files = @{}) {
    $root = Join-Path $work $Name
    Write-Utf8 (Join-Path $root 'settings.gradle.kts') 'include(":phone")'
    Write-Utf8 (Join-Path $root 'phone\src\main\java\A.kt') "// the same defect as FastMediaSorter and StreamsPlayer`nclass A"
    foreach ($k in $Files.Keys) { Write-Utf8 (Join-Path $root $k) $Files[$k] }
    return $root
}
function Test-Independence {
    $root = New-BuildTree 'i-clean'
    Assert 'a tree whose comment only names the product is clean' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 0 @('independence-static: PASS', '0 read(s) found')
    $root = New-BuildTree 'i-test' @{ 'phone\src\test\java\ATest.kt' = 'val f = File("P:\\ANDROID\\FastMediaSorter_mob_v2\\docs\\x.json")' }
    Assert 'a unit test that names the FastMediaSorter tree is a read' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 1 @('READS    phone/src/test/java/ATest.kt:1', 'independence-static: FAIL')
    $root = New-BuildTree 'i-import' @{ 'wear\src\main\java\B.kt' = 'import com.sza.fastmediasorter.core.Thing' }
    Assert 'an import of the other product''s package is a read' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 1 @('the package com.sza.fastmediasorter')
    $root = New-BuildTree 'i-include' @{ 'build-logic\settings.gradle.kts' = 'includeBuild("../other-product/build-logic")' }
    Assert 'an includeBuild that leaves the repository is a read' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 1 @('an includeBuild that leaves the repository')
    $root = New-BuildTree 'i-path' @{ 'gradle.properties' = 'x.dir=P:\ANDROID\StreamsPlayer_mob\build' }
    Assert 'an absolute path into another product is a read' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 1 @('a path into another product')
    $root = New-BuildTree 'i-keys' @{ 'build-logic\src\Keys.kt' = 'val keys = "P:\ANDROID\Tourist_credentials\keystore.properties"' }
    Assert 'the credentials folder of this product is not another product' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 0 @('independence-static: PASS')
    $root = New-BuildTree 'i-tool' @{ 'tools\help\x.ps1' = '$r = Get-SourceRoot'; 'tools\parity\y.ps1' = '$r = Get-SourceRoot'; 'tools\ui\compare-family-look.ps1' = '$r = $env:TOURIST_FMS_ROOT' }
    Assert 'a tool outside the declared readers that calls Get-SourceRoot is a read; the declared readers are not' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 1 @('READS    tools/help/x.ps1:1', 'Get-SourceRoot') @('tools/parity/y.ps1:', 'compare-family-look.ps1:')
    $root = New-BuildTree 'i-bin' @{ 'build-logic\convention\bin\main\Old.kt' = 'val x = "FastMediaSorter_mob"'; 'phone\build\gen\G.kt' = 'val x = "FastMediaSorter_mob"' }
    Assert 'build output folders (bin, build) are not the source' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $root)) 0 @('independence-static: PASS')
    $empty = Join-Path $work 'i-none'; New-Item -ItemType Directory -Force -Path $empty | Out-Null
    Assert 'a root with no settings.gradle.kts is exit 2' (Invoke-Child 'tools\release\check-independence.ps1' @('-Root', $empty)) 2 @('COULD NOT RUN')
}

# ---------------------------------------------------------------- help
function Test-Help {
    $root = Join-Path $work 'h'
    foreach ($d in 'tools\help', 'tools\port-ledger', 'docs\help', 'phone\src\main\assets\help') {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent (Join-Path $root $d)) | Out-Null
        Copy-Item -Recurse -LiteralPath (Join-Path $repo $d) -Destination (Join-Path $root $d)
    }
    New-Item -ItemType Directory -Force -Path (Join-Path $root 'phone\src\main\res') | Out-Null
    foreach ($v in Get-ChildItem -LiteralPath (Join-Path $repo 'phone\src\main\res') -Directory -Filter 'values*') { Copy-Item -Recurse -LiteralPath $v.FullName -Destination (Join-Path $root "phone\src\main\res\$($v.Name)") }
    # A ledger of two rows: one maps the sos page, one maps nothing.
    $ledger = @(('{"source":"a/A.kt","sourceSha256":"' + ('a' * 64) + '","destination":"phone/A.kt","portedOn":"2026-11-14","docs":["sos"]}'),
        ('{"source":"a/B.kt","sourceSha256":"' + ('b' * 64) + '","destination":"phone/B.kt","portedOn":"2026-11-14"}'))
    Write-Utf8 (Join-Path $root 'docs\port-ledger.jsonl') (($ledger -join "`n") + "`n")
    # Bring the sos page to its rebuild so the fixture starts green, whatever the real tree holds.
    $null = & pwsh -NoProfile -File (Join-Path $root 'tools\help\build-help.ps1') -Pages sos 2>&1
    Assert 'a mapped page that equals its rebuild in every locale passes' (Invoke-Child 'tools\release\check-help-docs.ps1' @('-Root', $root)) 0 @('help-docs: PASS', '1 page(s) x 13 locale(s)', '13 page file(s) compared')
    $page = Join-Path $root 'phone\src\main\assets\help\ru\sos.html'
    $before = [System.IO.File]::ReadAllText($page)
    [System.IO.File]::WriteAllText($page, $before.Replace('</body>', '<!-- edited by hand --></body>'), $utf8)
    Assert 'a page edited by hand is not its rebuild' (Invoke-Child 'tools\release\check-help-docs.ps1' @('-Root', $root)) 1 @('STALE    ru/sos.html is not the build of its prose and strings')
    [System.IO.File]::WriteAllText($page, $before, $utf8)
    Remove-Item -LiteralPath (Join-Path $root 'phone\src\main\assets\help\uk\sos.html')
    Assert 'a page missing in one locale fails and names the locale' (Invoke-Child 'tools\release\check-help-docs.ps1' @('-Root', $root)) 1 @('uk/sos.html is missing')
    $strings = Join-Path $root 'phone\src\main\res\values-ru\strings.xml'
    $s = [System.IO.File]::ReadAllText($strings)
    $renamed = [regex]::Replace($s, '(<string name="sos_stop_action"[^>]*>)[^<]*(</string>)', '${1}Renamed stop${2}', 1)
    [System.IO.File]::WriteAllText($strings, $renamed, $utf8)
    Copy-Item -LiteralPath (Join-Path $repo 'phone\src\main\assets\help\uk\sos.html') -Destination (Join-Path $root 'phone\src\main\assets\help\uk\sos.html') -Force
    Assert 'a string renamed after the page was built leaves the page stale' (Invoke-Child 'tools\release\check-help-docs.ps1' @('-Root', $root)) 1 @('ru/sos.html is not the build of its prose and strings')
    $bad = Join-Path $root 'docs\port-ledger.jsonl'
    Write-Utf8 $bad ('{"source":"a/A.kt","sourceSha256":"' + ('a' * 64) + '","destination":"phone/A.kt","portedOn":"2026-11-14","docs":["docs/help/src/nothing.json"]}' + "`n")
    Assert 'a path entry that is no file fails' (Invoke-Child 'tools\release\check-help-docs.ps1' @('-Root', $root)) 1 @("path entry 'docs/help/src/nothing.json' is no file")
}

# ---------------------------------------------------------------- gate
function New-GateTree([string] $Name) {
    $root = Join-Path $work $Name
    $fms = Join-Path $work "$Name-fms"
    Copy-Files $root @('tools\port-ledger\_ledger.ps1', 'tools\port-ledger\check-drift.ps1', 'tools\parity\_parity.ps1', 'tools\parity\check-parity.ps1',
        'tools\release\check-family-gate.ps1', 'tools\release\check-contract-versions.ps1', 'tools\release\check-help-docs.ps1', 'tools\release\check-independence.ps1',
        'tools\help\lib.ps1', 'tools\help\build-help.ps1')
    New-Item -ItemType Directory -Force -Path (Join-Path $fms 'docs') | Out-Null
    Write-Utf8 (Join-Path $fms 'docs\ALL_FEATURES.jsonl') ''
    Write-Utf8 (Join-Path $root 'docs\port-ledger.jsonl') ''
    Write-Utf8 (Join-Path $root 'docs\port-scope.json') '{"version":1,"include":["app/src/**/*.kt"],"exclude":[]}'
    Write-Utf8 (Join-Path $root 'docs\kit-parity.jsonl') ''
    $scope = [ordered]@{ version = 1; inventory = 'docs/ALL_FEATURES.jsonl'; areas = @('Programs & Tools'); includeText = '(?i)\btorch\b'; includeIds = @()
        groups = @([ordered]@{ key = 'g1'; basis = 'handoff-non-goal'; reason = 'not the kit' }) }
    Write-Utf8 (Join-Path $root 'docs\kit-parity-scope.json') ($scope | ConvertTo-Json -Depth 5)
    Write-Utf8 (Join-Path $root 'PLAN\spec-catalog.jsonl') ('{"id":"S0001","name":"x","status":"Draft"}' + "`n")
    $catalog = Join-Path $work "$Name-catalog"
    Write-Utf8 (Join-Path $root 'CLAUDE.md') "in the catalog at ``$catalog`` - read-only`n"
    Write-Utf8 (Join-Path $catalog '_meta\REGISTRY.md') "## 1. Contracts`n`n| Id | Folder | Version | Status | Owner |`n| --- | --- | --- | --- | --- |`n| ``AAA`` | [``a/``](../a/README.md) | 1.2 | active | shared |`n"
    Write-Utf8 (Join-Path $root 'docs\contracts\README.md') "| Pointer | Contract | Version | Read | Role | State |`n| --- | --- | --- | --- | --- | --- |`n| [A.md](A.md) | ``AAA`` | 1.2 | 2026-11-14 | consumer | ok |`n"
    Write-Utf8 (Join-Path $root 'settings.gradle.kts') 'include(":phone")'
    Write-Utf8 (Join-Path $root 'phone\src\main\java\A.kt') 'class A'
    return [pscustomobject]@{ Root = $root; Fms = $fms }
}
function Test-Gate {
    $t = New-GateTree 'g-pass'
    $r = Invoke-Child 'tools\release\check-family-gate.ps1' @('-Root', $t.Root, '-SourceRoot', $t.Fms, '-Version', '2.60.9262.322', '-OutDir', (Join-Path $t.Root 'out'))
    Assert 'six green gates end in one PASS line naming the version' $r 0 @('FAMILY GATE: PASS for 2.60.9262.322 - 6 of 6 gates PASS', 'family-drift', 'family-independence')
    $written = Join-Path $t.Root 'out\family-gate.json'
    $script:cases++
    if ((Test-Path -LiteralPath $written) -and ((Get-Content -LiteralPath $written -Raw | ConvertFrom-Json).line -match 'PASS for 2\.60\.9262\.322')) { Write-Host 'PASS  family-gate.json carries the same line' } else { $script:failures++; Write-Host 'FAIL  family-gate.json is missing or carries another line' }
    Write-Utf8 (Join-Path $t.Root 'phone\src\test\java\ATest.kt') 'val f = "FastMediaSorter_mob_v2"'
    $r = Invoke-Child 'tools\release\check-family-gate.ps1' @('-Root', $t.Root, '-SourceRoot', $t.Fms, '-Version', '2.60.9262.322')
    Assert 'one red gate turns the line to FAIL and names it' $r 1 @('FAMILY GATE: FAIL for 2.60.9262.322 - 5 of 6 gates PASS; not PASS: family-independence', 'FAIL  family-independence')
}
function Test-GateOpen {
    $t = New-GateTree 'g-open'
    $missing = Join-Path $work 'no-such-fms'
    $r = Invoke-Child 'tools\release\check-family-gate.ps1' @('-Root', $t.Root, '-SourceRoot', $missing, '-Version', '9.9.9')
    Assert 'a gate that cannot run is OPEN and the verdict is FAIL, never PASS' $r 1 @('OPEN  family-drift', 'OPEN  family-parity', 'FAMILY GATE: FAIL for 9.9.9', 'family-drift (could not run)')
    # An uncarried FastMediaSorter file turns gates 1 and 2 red.
    Write-Utf8 (Join-Path $t.Fms 'app\src\main\Torch.kt') 'class Torch'
    $r = Invoke-Child 'tools\release\check-family-gate.ps1' @('-Root', $t.Root, '-SourceRoot', $t.Fms, '-Version', '1.0')
    Assert 'a new FastMediaSorter source file with no row is gate 2' $r 1 @('FAIL  family-new-source', 'app/src/main/Torch.kt')
}

try {
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    if ($Section -in 'all', 'contracts') { Test-Contracts }
    if ($Section -in 'all', 'independence') { Test-Independence }
    if ($Section -in 'all', 'help') { Test-Help }
    if ($Section -in 'all', 'gate') { Test-Gate }
    if ($Section -in 'all', 'gate-open') { Test-GateOpen }
}
catch {
    Write-Error "family-gate-selftest: FAIL - $($_.Exception.Message)" -ErrorAction Continue
    $failures++
}
finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue }
}

if ($failures) { Write-Host "family-gate-selftest: $failures of $cases case(s) FAILED"; exit 1 }
Write-Host "family-gate-selftest: PASS ($cases cases, section $Section)"
exit 0
