#requires -Version 7.0
<#
.SYNOPSIS
    Self-test of the port ledger tools on a throw-away tree.

.DESCRIPTION
    Builds a fake FastMediaSorter root and a fake destination root under temp/, points record-port,
    check-drift and decide-drift at them with -SourceRoot / -DestinationRoot / -Ledger, and asserts the
    exit codes and the ledger bytes of every mechanism of handoff section 6a item 2. Neither this
    repository nor FastMediaSorter is touched. Run after editing any script of this folder:

        pwsh -NoProfile -File tools/port-ledger/test-port-ledger.ps1

    Exit code: 0 every case passed; 1 at least one failed. Case names print as they run.

    -Section ledger runs the drift cases (child processes, release tier); -Section local runs the
    local-divergence cases of S0045 (in-process calls, a few seconds); -Section age runs the lag budget
    cases of S0044 (in-process calls and one throw-away git repository); -Section docs runs the help-mapping cases of
    S0049 (map-docs, record-port -Docs, the `affected help` lines of check-drift; in-process calls); -Section scope runs the port
    scope and partial row cases of S0052 (NEW SOURCE, exclude-source, mark-partial, record-port -Region; in-process calls);
    -Section values runs the value-table key watch cases of S0071 (check-values, record-values; in-process calls); the default
    runs all six.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $SourceRoot,
    [string] $Ledger,
    [string] $DestinationRoot,
    [ValidateSet('all', 'ledger', 'local', 'age', 'docs', 'scope', 'values')][string] $Section = 'all'
)

$ErrorActionPreference = 'Stop'
if ($SourceRoot -or $Ledger -or $DestinationRoot) {
    throw 'test-port-ledger takes no roots: it builds its own throw-away tree and touches nothing else.'
}

$script:Passed = 0
$script:Failed = 0

function Assert-Case {
    param([Parameter(Mandatory)][string] $Name, [Parameter(Mandatory)][bool] $Condition, [string] $Detail)
    if ($Condition) {
        $script:Passed++
        Write-Host "  PASS  $Name" -ForegroundColor Green
    }
    else {
        $script:Failed++
        Write-Host "  FAIL  $Name$(if ($Detail) { " - $Detail" })" -ForegroundColor Red
    }
}

function Invoke-Tool {
    # Runs one tool script as a child process so the case sees the real exit code the release run sees.
    param([Parameter(Mandatory)][string] $Script, [string[]] $Arguments = @())
    $output = & pwsh -NoProfile -File (Join-Path $PSScriptRoot $Script) @Arguments 2>&1
    return [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($output -join "`n") }
}

function Invoke-Fast {
    # In-process call of one tool script: the same exit code and text, without a process per case.
    param([Parameter(Mandatory)][string] $Script, [hashtable] $Arguments = @{})
    $global:LASTEXITCODE = 0
    $output = & (Join-Path $PSScriptRoot $Script) @Arguments *>&1
    $code = $LASTEXITCODE
    return [pscustomobject]@{ Code = $code; Text = (($output | ForEach-Object { "$_" }) -join "`n") }
}

$tree = Join-Path ([System.IO.Path]::GetTempPath()) ("tourist-port-ledger-selftest-" + [guid]::NewGuid().ToString('N'))
$fakeFms = Join-Path $tree 'fms'
$fakeRepo = Join-Path $tree 'repo'
$ledgerPath = Join-Path $fakeRepo 'docs\port-ledger.jsonl'
New-Item -ItemType Directory -Path (Join-Path $fakeFms 'app_v2\src\main\java\x'), (Join-Path $fakeRepo 'phone\src\main\java\x'), (Join-Path $fakeRepo 'docs') -Force | Out-Null

$common = @('-SourceRoot', $fakeFms, '-DestinationRoot', $fakeRepo, '-Ledger', $ledgerPath)

# Local reader so the assertions see the file the tools wrote, without dot-sourcing the core here.
function Get-LedgerRowsFromPath {
    $line = [System.IO.File]::ReadAllLines($ledgerPath) | Where-Object { $_ -match '\S' } | Select-Object -First 1
    return ($line | ConvertFrom-Json -AsHashtable)
}

try {
    Write-Host "port ledger self-test (tree: $tree)"

    if ($Section -in 'all', 'ledger') {
    $sourceRel = 'app_v2/src/main/java/x/Sensor.kt'
    $destRel = 'phone/src/main/java/x/Sensor.kt'
    Set-Content -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Sensor.kt') -Value 'class Sensor' -NoNewline
    Set-Content -LiteralPath (Join-Path $fakeRepo 'phone\src\main\java\x\Sensor.kt') -Value 'class Sensor' -NoNewline
    $expectedHash = (Get-FileHash -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Sensor.kt') -Algorithm SHA256).Hash.ToLowerInvariant()

    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'absent ledger is in step by definition' ($run.Code -eq 0) $run.Text

    $run = Invoke-Tool 'record-port.ps1' (@('-Source', $sourceRel, '-Destination', $destRel) + $common)
    Assert-Case 'record-port adds a row' ($run.Code -eq 0) $run.Text
    $row = (Get-LedgerRowsFromPath)
    Assert-Case 'the row hashes the source, not a typed value' ($row['sourceSha256'] -eq $expectedHash)

    $run = Invoke-Tool 'record-port.ps1' (@('-Source', $sourceRel, '-Destination', $destRel) + $common)
    Assert-Case 'a duplicate pair is refused' ($run.Code -eq 2) $run.Text

    Set-Content -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Other.kt') -Value 'class Other' -NoNewline
    $run = Invoke-Tool 'record-port.ps1' (@('-Source', 'app_v2/src/main/java/x/Other.kt', '-Destination', $destRel) + $common)
    Assert-Case 'a second source for one destination is refused' ($run.Code -eq 2) $run.Text

    $run = Invoke-Tool 'record-port.ps1' (@('-Source', 'app_v2/src/main/java/x/Nowhere.kt', '-Destination', $destRel) + $common)
    Assert-Case 'a missing source is refused' ($run.Code -eq 2) $run.Text

    $run = Invoke-Tool 'record-port.ps1' (@('-Source', '../escape.kt', '-Destination', $destRel) + $common)
    Assert-Case 'a path escaping the source root is refused' ($run.Code -eq 2) $run.Text

    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a matching hash is in step' ($run.Code -eq 0 -and $run.Text -match '1 row\(s\)') $run.Text

    Set-Content -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Sensor.kt') -Value 'class Sensor2' -NoNewline
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a changed source is DRIFT (exit 1)' ($run.Code -eq 1 -and $run.Text -match 'DRIFT') $run.Text

    $run = Invoke-Tool 'check-drift.ps1' (@('-Json') + $common)
    $parsed = $run.Text | ConvertFrom-Json
    Assert-Case 'the JSON report counts the uncarried row' ($run.Code -eq 1 -and $parsed.uncarried.Count -eq 1) $run.Text

    $run = Invoke-Tool 'decide-drift.ps1' (@('-Source', $sourceRel, '-Note', 'the sorter-only branch of the fix') + $common)
    Assert-Case 'a decision is written next to the row' ($run.Code -eq 0) $run.Text
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a decided row is not uncarried' ($run.Code -eq 0 -and $run.Text -match 'decided') $run.Text

    Set-Content -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Sensor.kt') -Value 'class Sensor3' -NoNewline
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'the next source change is drift again' ($run.Code -eq 1) $run.Text

    Set-Content -LiteralPath (Join-Path $fakeRepo 'phone\src\main\java\x\Sensor.kt') -Value 'class Sensor3' -NoNewline
    $run = Invoke-Tool 'record-port.ps1' (@('-Source', $sourceRel, '-Destination', $destRel, '-Refresh') + $common)
    Assert-Case 'a carried change refreshes the row' ($run.Code -eq 0) $run.Text
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a carried row is in step again' ($run.Code -eq 0) $run.Text
    $row = (Get-LedgerRowsFromPath)
    Assert-Case 'a refresh sets carriedOn and drops the decision' ($row.ContainsKey('carriedOn') -and -not $row.ContainsKey('decision'))

    Remove-Item -LiteralPath (Join-Path $fakeFms 'app_v2\src\main\java\x\Sensor.kt')
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a removed source is SOURCE GONE (exit 1)' ($run.Code -eq 1 -and $run.Text -match 'SOURCE GONE') $run.Text
    $run = Invoke-Tool 'decide-drift.ps1' (@('-Source', $sourceRel, '-Note', 'the source moved; superseded by our own S0005 change') + $common)
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a removal can be decided away' ($run.Code -eq 0) $run.Text

    Remove-Item -LiteralPath (Join-Path $fakeRepo 'phone\src\main\java\x\Sensor.kt')
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a missing destination is NO DEST (exit 1)' ($run.Code -eq 1 -and $run.Text -match 'NO DEST') $run.Text

    Set-Content -LiteralPath $ledgerPath -Value '{"source": "a.kt"}'
    $run = Invoke-Tool 'check-drift.ps1' $common
    Assert-Case 'a malformed ledger stops the check (exit 2)' ($run.Code -eq 2) $run.Text
    }

    if ($Section -in 'all', 'age') {
        Write-Host 'lag budget cases (S0044)'
        $aFms = Join-Path $tree 'afms'
        $aRepo = Join-Path $tree 'arepo'
        New-Item -ItemType Directory -Force -Path (Join-Path $aFms 'src'), (Join-Path $aRepo 'src'), (Join-Path $aRepo 'docs') | Out-Null
        $aLedger = Join-Path $aRepo 'docs\port-ledger.jsonl'
        $aSource = Join-Path $aFms 'src\A.kt'
        $aDestination = Join-Path $aRepo 'src\A.kt'
        function Get-AgeSha([string] $Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
        function Set-AgeRow([string] $Hash) {
            $row = [ordered]@{ source = 'src/A.kt'; sourceSha256 = $Hash; destination = 'src/A.kt'; portedOn = '2026-10-01' }
            [System.IO.File]::WriteAllText($aLedger, ($row | ConvertTo-Json -Compress) + "`n")
        }
        function Invoke-Age([int] $Budget = -1, [string] $Root = $aFms, [switch] $Json) {
            $arguments = @{ SourceRoot = $Root; DestinationRoot = $aRepo; Ledger = $aLedger; MaxAgeDays = $Budget }
            if ($Json) { $arguments['Json'] = $true }
            return Invoke-Fast 'check-drift.ps1' $arguments
        }
        function Set-SourceAge([int] $Days) { (Get-Item -LiteralPath $aSource).LastWriteTime = (Get-Date).AddDays(-$Days) }

        [System.IO.File]::WriteAllText($aSource, "class A1`n")
        [System.IO.File]::WriteAllText($aDestination, "class A1`n")
        Set-AgeRow (Get-AgeSha $aSource)
        $run = Invoke-Age 7
        Assert-Case 'an in-step ledger is OK under a budget' ($run.Code -eq 0 -and $run.Text -match '^OK|\nOK: ') $run.Text

        [System.IO.File]::WriteAllText($aSource, "class A2`n")
        Set-SourceAge 3
        $run = Invoke-Age 7
        Assert-Case 'a drift row within the budget is reported and does not fail' ($run.Code -eq 0 -and $run.Text -match 'WITHIN BUDGET' -and $run.Text -match '3 day\(s\) ago') $run.Text
        $run = Invoke-Age 2
        Assert-Case 'a drift row past the budget fails (exit 1)' ($run.Code -eq 1 -and $run.Text -match 'PAST BUDGET') $run.Text
        $run = Invoke-Age
        Assert-Case 'without a budget any uncarried row fails and the last line is the release verdict' ($run.Code -eq 1 -and @($run.Text -split "`n")[-1] -match '^UNCARRIED:') $run.Text

        Set-SourceAge 7
        $run = Invoke-Age 7
        Assert-Case 'a row exactly as old as the budget is still within it' ($run.Code -eq 0) $run.Text
        Set-SourceAge 8
        $run = Invoke-Age 7
        Assert-Case 'a row one day older than the budget fails' ($run.Code -eq 1) $run.Text
        $json = (Invoke-Age 7 -Json).Text | ConvertFrom-Json
        Assert-Case 'the JSON report carries the budget, the date and the age of the row' ($json.lagBudgetDays -eq 7 -and $json.pastBudget -eq 1 -and $json.uncarried[0].ageDays -eq 8 -and $json.uncarried[0].pastBudget -eq $true -and $json.uncarried[0].changedOn -eq (Get-Date).AddDays(-8).ToString('yyyy-MM-dd')) ($json | ConvertTo-Json -Depth 5)

        Set-SourceAge 0
        Remove-Item -LiteralPath $aDestination
        $run = Invoke-Age 7
        Assert-Case 'a missing destination fails under a budget: a ledger fault has no age' ($run.Code -eq 1 -and $run.Text -match 'NO DEST') $run.Text
        [System.IO.File]::WriteAllText($aDestination, "class A1`n")

        Remove-Item -LiteralPath $aSource
        $run = Invoke-Age 7
        Assert-Case 'a removed source with no history has an unknown age and fails, never young' ($run.Code -eq 1 -and $run.Text -match 'SOURCE GONE' -and $run.Text -match 'age unknown') $run.Text

        if (Get-Command git -ErrorAction SilentlyContinue) {
            $gFms = Join-Path $tree 'gfms'
            New-Item -ItemType Directory -Force -Path (Join-Path $gFms 'src') | Out-Null
            $gSource = Join-Path $gFms 'src\A.kt'
            & git -C $gFms init -q 2>&1 | Out-Null
            & git -C $gFms config user.email 'selftest@example.invalid'
            & git -C $gFms config user.name 'selftest'
            & git -C $gFms config commit.gpgsign false
            [System.IO.File]::WriteAllText($gSource, "class A1`n")
            & git -C $gFms add -A 2>&1 | Out-Null
            & git -C $gFms commit -q -m v1 2>&1 | Out-Null
            Set-AgeRow (Get-AgeSha $gSource)
            [System.IO.File]::WriteAllText($gSource, "class A2`n")
            & git -C $gFms add -A 2>&1 | Out-Null
            $env:GIT_AUTHOR_DATE = $env:GIT_COMMITTER_DATE = (Get-Date).AddDays(-10).ToString('yyyy-MM-ddT12:00:00')
            try { & git -C $gFms commit -q -m v2 2>&1 | Out-Null }
            finally { Remove-Item Env:\GIT_AUTHOR_DATE, Env:\GIT_COMMITTER_DATE -ErrorAction SilentlyContinue }
            $json = (Invoke-Age 7 $gFms -Json).Text | ConvertFrom-Json
            Assert-Case 'a committed change is dated by its commit, not by the file time' ($json.uncarried.Count -eq 1 -and $json.uncarried[0].ageDays -eq 10 -and $json.pastBudget -eq 1) ($json | ConvertTo-Json -Depth 5)
            [System.IO.File]::WriteAllText($gSource, "class A3`n")
            $json = (Invoke-Age 7 $gFms -Json).Text | ConvertFrom-Json
            Assert-Case 'an uncommitted edit is dated by the file time, which is today' ($json.uncarried.Count -eq 1 -and $json.uncarried[0].ageDays -eq 0 -and $json.pastBudget -eq 0) ($json | ConvertTo-Json -Depth 5)
        }
        else { Write-Host '  SKIP  git cases: git is not on PATH' -ForegroundColor Yellow }
    }

    if ($Section -in 'all', 'local') {
        function Read-Rows([string] $Path) {
            return @([System.IO.File]::ReadAllLines($Path) | Where-Object { $_ -match '\S' } | ForEach-Object { $_ | ConvertFrom-Json -AsHashtable })
        }
        function Read-Row([string] $Path) { return @(Read-Rows $Path)[0] }
        function Write-Rows([string] $Path, $Rows) {
            [System.IO.File]::WriteAllText($Path, ((@($Rows) | ForEach-Object { $_ | ConvertTo-Json -Compress -Depth 20 }) -join "`n") + "`n")
        }
        function Get-Sha([string] $Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

        Write-Host 'local divergence cases (S0045)'
        $lFms = Join-Path $tree 'lfms'
        $lRepo = Join-Path $tree 'lrepo'
        New-Item -ItemType Directory -Force -Path (Join-Path $lFms 'src'), (Join-Path $lRepo 'src'), (Join-Path $lRepo 'docs'), (Join-Path $lRepo 'PLAN\T0001_x\requests') | Out-Null
        $lLedger = Join-Path $lRepo 'docs\port-ledger.jsonl'
        $lDiv = Join-Path $lRepo 'docs\local-divergence.jsonl'
        $lHist = Join-Path $lRepo 'docs\port-history-baseline.jsonl'
        $lDest = Join-Path $lRepo 'src\A.kt'
        $v1 = "class A {`n    val x = 1`n}`n"
        [System.IO.File]::WriteAllText((Join-Path $lFms 'src\A.kt'), $v1)
        [System.IO.File]::WriteAllText($lDest, $v1)
        [System.IO.File]::WriteAllText((Join-Path $lRepo 'PLAN\T0001_x\requests\fms-a.md'), "# pack`n")
        $drift = @{ SourceRoot = $lFms; DestinationRoot = $lRepo; Ledger = $lLedger }
        $local = @{ DestinationRoot = $lRepo; Ledger = $lLedger; Divergence = $lDiv; History = $lHist }
        $cl = @{ DestinationRoot = $lRepo; Divergence = $lDiv }

        $run = Invoke-Fast 'record-port.ps1' ($drift + @{ Source = 'src/A.kt'; Destination = 'src/A.kt'; Date = '2026-11-01' })
        $row = (Read-Row $lLedger)
        Assert-Case 'record-port stores the destination hash next to the source hash' ($run.Code -eq 0 -and $row['destinationSha256'] -eq (Get-Sha $lDest)) $run.Text

        $row['kind'] = 'partial'; $row['region'] = 'class A'; $row['docs'] = @('help-a')
        Write-Rows $lLedger @($row)
        $run = Invoke-Fast 'decide-drift.ps1' ($drift + @{ Source = 'src/A.kt'; Note = 'unknown fields must survive a write' })
        $row = (Read-Row $lLedger)
        Assert-Case 'a write keeps the optional fields kind, region and docs' ($run.Code -eq 0 -and $row['kind'] -eq 'partial' -and $row['region'] -eq 'class A' -and @($row['docs']).Count -eq 1) $run.Text

        [System.IO.File]::WriteAllText($lDest, "class A {`n    val x = 2`n}`n")
        $run = Invoke-Fast 'check-drift.ps1' $drift
        Assert-Case 'an edited destination is a LOCAL EDIT and never fails the check' ($run.Code -eq 0 -and $run.Text -match 'LOCAL EDIT') $run.Text

        [System.IO.File]::WriteAllText($lDest, $v1.Replace("`n", "`r`n"))
        $run = Invoke-Fast 'check-drift.ps1' $drift
        Assert-Case 'a line-ending-only difference is not a local edit' ($run.Code -eq 0 -and $run.Text -notmatch 'LOCAL EDIT') $run.Text

        $oldRow = (Read-Row $lLedger); $oldRow.Remove('destinationSha256')
        Write-Rows $lLedger @($oldRow)
        [System.IO.File]::WriteAllText($lDest, "class A {`n    val x = 9`n}`n")
        $run = Invoke-Fast 'check-drift.ps1' $drift
        Assert-Case 'a row without destinationSha256 stays valid and reports no local edit' ($run.Code -eq 0 -and $run.Text -notmatch 'LOCAL EDIT') $run.Text
        $oldRow['destinationSha256'] = Get-Sha (Join-Path $lFms 'src\A.kt')
        Write-Rows $lLedger @($oldRow)

        [System.IO.File]::WriteAllText($lDest, "class A {`n    val x = 2`n}`n")
        $run = Invoke-Fast 'report-local.ps1' $local
        Assert-Case 'an edit with no classification is UNCLASSIFIED, informational by default' ($run.Code -eq 0 -and $run.Text -match 'UNCLASSIFIED') $run.Text
        $run = Invoke-Fast 'report-local.ps1' ($local + @{ Strict = $true })
        Assert-Case '-Strict fails on an unclassified edit' ($run.Code -eq 1) $run.Text

        $run = Invoke-Fast 'classify-local.ps1' ($cl + @{ Destination = 'src/A.kt'; Class = 'local-by-design'; Note = 'Tourist-only wiring, FastMediaSorter has no such caller'; Ticket = 'S0001' })
        Assert-Case 'a local-by-design classification is recorded' ($run.Code -eq 0 -and $run.Text -match 'LD0001') $run.Text
        $run = Invoke-Fast 'report-local.ps1' ($local + @{ Strict = $true })
        Assert-Case 'a classified edit passes -Strict' ($run.Code -eq 0 -and $run.Text -match 'local-by-design LD0001') $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + @{ Destination = 'src/A.kt'; Class = 'local-by-design'; Note = 'the same content again is refused' })
        Assert-Case 'the same content is not classified twice' ($run.Code -eq 2) $run.Text

        [System.IO.File]::WriteAllText($lDest, "class A {`n    val x = 3`n}`n")
        $run = Invoke-Fast 'report-local.ps1' ($local + @{ Strict = $true })
        Assert-Case 'a classification is pinned: the next edit is unclassified again' ($run.Code -eq 1 -and $run.Text -match 'UNCLASSIFIED') $run.Text

        $carry = @{ Destination = 'src/A.kt'; Class = 'carry-back'; Note = 'FastMediaSorter lacks this fix' }
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $carry)
        Assert-Case 'carry-back without a pack is refused' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $carry + @{ Pack = 'PLAN/T0001_x/requests/fms-missing.md' })
        Assert-Case 'carry-back with a pack that does not exist is refused' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $carry + @{ Pack = 'PLAN/T0001_x/notes.md' })
        Assert-Case 'a pack outside PLAN/<ticket>/requests/fms-<topic>.md is refused' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $carry + @{ Pack = 'PLAN/T0001_x/requests/fms-a.md' })
        Assert-Case 'carry-back with its pack opens a request' ($run.Code -eq 0 -and $run.Text -match 'request open') $run.Text
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'the report counts the open request' ($json.openRequests.Count -eq 1 -and $json.openRequests[0].packExists -eq $true) ($json | ConvertTo-Json -Depth 5)

        # S0088: an archived ticket's pack travels with its folder into the spec archive directory.
        New-Item -ItemType Directory -Force -Path (Join-Path $lRepo 'PLAN\DONE\T0001_x\requests') | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $lRepo '.sza-profile.json'), '{"paths":{"specArchiveDir":"PLAN/DONE"}}')
        Move-Item -LiteralPath (Join-Path $lRepo 'PLAN\T0001_x\requests\fms-a.md') -Destination (Join-Path $lRepo 'PLAN\DONE\T0001_x\requests\fms-a.md')
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'an archived ticket''s pack resolves through paths.specArchiveDir and names the found path' ($json.openRequests[0].packExists -eq $true -and $json.openRequests[0].pack -eq 'PLAN/DONE/T0001_x/requests/fms-a.md') ($json | ConvertTo-Json -Depth 5)
        Remove-Item -LiteralPath (Join-Path $lRepo '.sza-profile.json')
        New-Item -ItemType Directory -Force -Path (Join-Path $lRepo 'PLAN\archive\T0001_x\requests') | Out-Null
        Move-Item -LiteralPath (Join-Path $lRepo 'PLAN\DONE\T0001_x\requests\fms-a.md') -Destination (Join-Path $lRepo 'PLAN\archive\T0001_x\requests\fms-a.md')
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'without a profile the canon default PLAN/archive resolves the pack' ($json.openRequests[0].packExists -eq $true -and $json.openRequests[0].pack -eq 'PLAN/archive/T0001_x/requests/fms-a.md') ($json | ConvertTo-Json -Depth 5)
        $run = Invoke-Fast 'report-local.ps1' $local
        Assert-Case 'a resolved archived pack is not reported PACK MISSING' ($run.Code -eq 0 -and $run.Text -notmatch 'PACK MISSING') $run.Text
        Move-Item -LiteralPath (Join-Path $lRepo 'PLAN\archive\T0001_x\requests\fms-a.md') -Destination (Join-Path $lRepo 'PLAN\T0001_x\requests\fms-a.md')

        [System.IO.File]::WriteAllText($lDest, "class A {`n    val x = 4`n}`n")
        $run = Invoke-Fast 'record-port.ps1' ($drift + @{ Source = 'src/A.kt'; Destination = 'src/A.kt'; Refresh = $true; Date = '2026-11-02' })
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'a ledger refresh moves the baseline but never closes a request' ($run.Code -eq 0 -and $json.openRequests.Count -eq 1 -and $json.openRequests[0].file -eq 'stale' -and $json.edits.Count -eq 0) ($json | ConvertTo-Json -Depth 5)

        $resolve = @{ Resolve = 'LD0002'; State = 'applied' }
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $resolve + @{ Evidence = 'ok' })
        Assert-Case 'a request is not resolved without evidence' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $resolve + @{ Evidence = 'looks fine to me, done' })
        Assert-Case 'evidence must name a FastMediaSorter ticket or commit' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + @{ Resolve = 'LD0001'; State = 'declined'; Evidence = 'FastMediaSorter S4560 declined it' })
        Assert-Case 'a local-by-design record has no request to resolve' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $resolve + @{ Evidence = 'FastMediaSorter S4600 applied it in commit 1a2b3c4d' })
        Assert-Case 'a request is resolved with FastMediaSorter evidence' ($run.Code -eq 0) $run.Text
        $run = Invoke-Fast 'classify-local.ps1' ($cl + $resolve + @{ Evidence = 'FastMediaSorter S4600 applied it in commit 1a2b3c4d' })
        Assert-Case 'a resolved request is not resolved twice' ($run.Code -eq 2) $run.Text
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'a resolved request leaves the open count' ($json.openRequests.Count -eq 0 -and $json.resolvedRequests -eq 1) ($json | ConvertTo-Json -Depth 5)

        # History baseline: a row with no port hash is compared with a committed snapshot taken after its anchor.
        $bare = (Read-Row $lLedger); $bare.Remove('destinationSha256'); $bare['carriedOn'] = '2026-11-02'
        Write-Rows $lLedger @($bare)
        $snapshot = @{ source = 'src/A.kt'; sourceSha256 = $bare['sourceSha256']; destination = 'src/A.kt'; anchorOn = '2026-11-02'
                       commit = '0123456789abcdef0123456789abcdef01234567'; snapshotOn = '2026-11-05'; destinationSha256 = (Get-Sha (Join-Path $lFms 'src\A.kt')); sameDayLedgerMatch = $false }
        Write-Rows $lHist @($snapshot)
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'a snapshot after the anchor makes an edit visible, labelled as a snapshot' ($json.edits.Count -eq 1 -and $json.edits[0].state -eq 'EDITED SINCE SNAPSHOT' -and $json.baseline.snapshot -eq 1) ($json | ConvertTo-Json -Depth 5)
        $snapshot['snapshotOn'] = '2026-11-02'
        Write-Rows $lHist @($snapshot)
        $json = (Invoke-Fast 'report-local.ps1' ($local + @{ Json = $true })).Text | ConvertFrom-Json
        Assert-Case 'a snapshot that is not after the anchor is not a baseline (unknown, not in step)' ($json.edits.Count -eq 0 -and $json.baseline.unknown -eq 1) ($json | ConvertTo-Json -Depth 5)

        # Seeding: only a snapshot that matches the ledger row on the same day becomes a port hash.
        [System.IO.File]::WriteAllText((Join-Path $lFms 'src\B.kt'), "class B`n")
        [System.IO.File]::WriteAllText((Join-Path $lRepo 'src\B.kt'), "class B`n")
        $bRow = @{ source = 'src/B.kt'; sourceSha256 = (Get-Sha (Join-Path $lFms 'src\B.kt')); destination = 'src/B.kt'; portedOn = '2026-11-03' }
        Write-Rows $lLedger @($bare, $bRow)
        $same = @{ source = 'src/B.kt'; sourceSha256 = $bRow['sourceSha256']; destination = 'src/B.kt'; anchorOn = '2026-11-03'
                   commit = 'fedcba9876543210fedcba9876543210fedcba98'; snapshotOn = '2026-11-03'; destinationSha256 = (Get-Sha (Join-Path $lRepo 'src\B.kt')); sameDayLedgerMatch = $true }
        $snapshot['snapshotOn'] = '2026-11-05'
        Write-Rows $lHist @($snapshot, $same)
        $run = Invoke-Fast 'baseline-from-history.ps1' @{ Ledger = $lLedger; History = $lHist }
        $seeded = @(Read-Rows $lLedger | Where-Object { $_.ContainsKey('destinationSha256') })
        Assert-Case 'only a same-day matching snapshot seeds a port hash' ($run.Code -eq 0 -and $seeded.Count -eq 1 -and $seeded[0]['destination'] -eq 'src/B.kt') $run.Text

        [System.IO.File]::WriteAllText($lDiv, '{"id":"LD0001","destination":"src/A.kt"}')
        $run = Invoke-Fast 'report-local.ps1' $local
        Assert-Case 'a malformed divergence ledger stops the report (exit 2)' ($run.Code -eq 2) $run.Text
    }

    if ($Section -in 'all', 'docs') {
        Write-Host 'help mapping cases (S0049)'
        function Read-DocsRow([string] $Path, [string] $Destination) {
            $line = [System.IO.File]::ReadAllLines($Path) | Where-Object { $_ -match '\S' } | ForEach-Object { $_ | ConvertFrom-Json -AsHashtable } | Where-Object { $_['destination'] -eq $Destination }
            return @($line)[0]
        }
        $dFms = Join-Path $tree 'dfms'
        $dRepo = Join-Path $tree 'drepo'
        New-Item -ItemType Directory -Force -Path (Join-Path $dFms 'src'), (Join-Path $dRepo 'src'), (Join-Path $dRepo 'docs\help\src'), (Join-Path $dRepo 'phone\src\main\assets\help') | Out-Null
        $dLedger = Join-Path $dRepo 'docs\port-ledger.jsonl'
        foreach ($name in 'A', 'B') {
            [System.IO.File]::WriteAllText((Join-Path $dFms "src\$name.kt"), "class $name`n")
            [System.IO.File]::WriteAllText((Join-Path $dRepo "src\$name.kt"), "class $name`n")
        }
        [System.IO.File]::WriteAllText((Join-Path $dRepo 'phone\src\main\assets\help\help-map.json'),
            '{"surfaces":[{"id":"sos","form":"page","help":"sos"},{"id":"lights","form":"page","help":"lights"},{"id":"w","form":"none"}]}')
        [System.IO.File]::WriteAllText((Join-Path $dRepo 'docs\help\src\sos.json'),
            '{"help":"sos","locales":{"en":{"lead":"Press {ui:sos_stop_action} or {ui:sos_title}; again {ui:sos_stop_action}."}}}')
        $d = @{ SourceRoot = $dFms; DestinationRoot = $dRepo; Ledger = $dLedger }
        $m = @{ DestinationRoot = $dRepo; Ledger = $dLedger }

        $run = Invoke-Fast 'record-port.ps1' ($d + @{ Source = 'src/A.kt'; Destination = 'src/A.kt'; Docs = @('sos') })
        $row = Read-DocsRow $dLedger 'src/A.kt'
        Assert-Case 'record-port -Docs writes the docs list' ($run.Code -eq 0 -and ($row['docs'] -join ',') -eq 'sos') $run.Text
        Assert-Case 'a one-entry docs list is a JSON list, never a bare string' ([System.IO.File]::ReadAllText($dLedger).Contains('"docs":["sos"]'))
        $run = Invoke-Fast 'record-port.ps1' ($d + @{ Source = 'src/B.kt'; Destination = 'src/B.kt' })
        $row = Read-DocsRow $dLedger 'src/B.kt'
        Assert-Case 'a row recorded without -Docs says so and has no docs field' ($run.Code -eq 0 -and $run.Text -match 'no -Docs given' -and -not $row.ContainsKey('docs')) $run.Text

        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('lights') })
        Assert-Case 'map-docs maps a row to a page' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/B.kt')['docs'] -join ',') -eq 'lights') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('sos'); Add = $true })
        Assert-Case '-Add merges into the current list' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/B.kt')['docs'] -join ',') -eq 'lights,sos') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('sos'); Add = $true })
        Assert-Case '-Add is idempotent' ($run.Code -eq 0 -and $run.Text -match '0 changed' -and ((Read-DocsRow $dLedger 'src/B.kt')['docs'] -join ',') -eq 'lights,sos') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/*'); Exclude = @('src/A.kt'); Docs = @('lights') })
        Assert-Case 'without -Add the list is replaced, and -Exclude narrows the match' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/B.kt')['docs'] -join ',') -eq 'lights' -and ((Read-DocsRow $dLedger 'src/A.kt')['docs'] -join ',') -eq 'sos') $run.Text
        $before = [System.IO.File]::ReadAllText($dLedger)
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/*'); Docs = @('sos'); DryRun = $true })
        Assert-Case '-DryRun reports and writes nothing' ($run.Code -eq 0 -and $run.Text -match 'dry run' -and [System.IO.File]::ReadAllText($dLedger) -eq $before) $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('nopage') })
        Assert-Case 'a name that is no page of the help map is refused' ($run.Code -eq 2 -and $run.Text -match 'not a page of the help map') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('docs/help/src/ghost.json') })
        Assert-Case 'a path that is no file is refused' ($run.Code -eq 2) $run.Text
        [System.IO.File]::WriteAllText((Join-Path $dRepo 'README.md'), "# readme`n")
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('docs/README.md') })
        Assert-Case 'a path outside the help area is refused (docs lists help pages)' ($run.Code -eq 2 -and $run.Text -match 'not a help page file') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('docs/help/src/sos.json') })
        Assert-Case 'the prose source of a page is accepted as a path' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/B.kt')['docs'] -join ',') -eq 'docs/help/src/sos.json') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('lights') })
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/Nothing*'); Docs = @('sos') })
        Assert-Case 'a glob that matches no row is refused' ($run.Code -eq 2 -and $run.Text -match 'matches no row') $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Docs = @('../x/y.json') })
        Assert-Case 'a path climbing out of the repository is refused' ($run.Code -eq 2) $run.Text
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt') })
        Assert-Case 'neither -Docs nor -Clear is refused' ($run.Code -eq 2) $run.Text

        # The drift report: the carry list is the documentation to-do list.
        [System.IO.File]::WriteAllText((Join-Path $dFms 'src\A.kt'), "class A2`n")
        [System.IO.File]::WriteAllText((Join-Path $dFms 'src\B.kt'), "class B2`n")
        $run = Invoke-Fast 'map-docs.ps1' ($m + @{ Destination = @('src/B.kt'); Clear = $true })
        Assert-Case '-Clear removes the docs field' ($run.Code -eq 0 -and -not (Read-DocsRow $dLedger 'src/B.kt').ContainsKey('docs')) $run.Text
        $run = Invoke-Fast 'check-drift.ps1' $d
        Assert-Case 'an uncarried mapped row prints its affected help, with the strings the page names' ($run.Code -eq 1 -and $run.Text -match 'affected help: sos \(docs/help/src/sos\.json, 2 string\(s\)\)' -and $run.Text -match 'in en') $run.Text
        Assert-Case 'an uncarried unmapped row says none is mapped' ($run.Text -match 'affected help: none mapped') $run.Text
        $json = (Invoke-Fast 'check-drift.ps1' ($d + @{ Json = $true })).Text | ConvertFrom-Json
        $mappedRow = @($json.uncarried | Where-Object { $_.destination -eq 'src/A.kt' })[0]
        $unmappedRow = @($json.uncarried | Where-Object { $_.destination -eq 'src/B.kt' })[0]
        Assert-Case '-Json carries affectedHelp with page, prose and strings' ($mappedRow.affectedHelp[0].page -eq 'sos' -and (@($mappedRow.affectedHelp[0].strings) -join ',') -eq 'sos_stop_action,sos_title' -and @($unmappedRow.affectedHelp).Count -eq 0) ($json | ConvertTo-Json -Depth 6)

        $run = Invoke-Fast 'record-port.ps1' ($d + @{ Source = 'src/A.kt'; Destination = 'src/A.kt'; Refresh = $true })
        Assert-Case 'a refresh keeps docs and reminds that the carry is not complete without the help' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/A.kt')['docs'] -join ',') -eq 'sos' -and $run.Text -match 'affected help: sos') $run.Text
        $run = Invoke-Fast 'record-port.ps1' ($d + @{ Source = 'src/A.kt'; Destination = 'src/A.kt'; Refresh = $true; Docs = @('lights') })
        Assert-Case 'a refresh with -Docs replaces the list' ($run.Code -eq 0 -and ((Read-DocsRow $dLedger 'src/A.kt')['docs'] -join ',') -eq 'lights') $run.Text

        $lines = [System.IO.File]::ReadAllLines($dLedger)
        [System.IO.File]::WriteAllText($dLedger, (($lines | ForEach-Object { $_.Replace('"docs":["lights"]', '"docs":"lights"') }) -join "`n") + "`n")
        $run = Invoke-Fast 'check-drift.ps1' $d
        Assert-Case 'a docs field that is not a list stops the check (exit 2)' ($run.Code -eq 2 -and $run.Text -match "'docs' is not a list") $run.Text
    }

    if ($Section -in 'all', 'scope') {
        Write-Host 'port scope and partial row cases (S0052)'
        $sFms = Join-Path $tree 'sfms'
        $sRepo = Join-Path $tree 'srepo'
        $kitDir = Join-Path $sFms 'app_v2\src\main\java\x\tourist'
        New-Item -ItemType Directory -Force -Path $kitDir, (Join-Path $sFms 'app_v2\src\main\java\x\other\deep'), (Join-Path $sRepo 'docs'), (Join-Path $sRepo 'phone\src') | Out-Null
        $sLedger = Join-Path $sRepo 'docs\port-ledger.jsonl'
        $sScope = Join-Path $sRepo 'docs\port-scope.json'
        function Write-Src([string] $Relative, [string] $Text) { [System.IO.File]::WriteAllText((Join-Path $sFms ($Relative -replace '/', '\')), $Text) }
        Write-Src 'app_v2/src/main/java/x/tourist/A.kt' "class A`n"
        Write-Src 'app_v2/src/main/java/x/tourist/B.kt' "class B`n"
        Write-Src 'app_v2/src/main/java/x/other/C.kt' "class C`n"
        Write-Src 'app_v2/src/main/java/x/other/deep/DeepSos.kt' "class DeepSos`n"
        Write-Src 'app_v2/src/TopSos.kt' "class TopSos`n"
        foreach ($name in 'A', 'B') { [System.IO.File]::WriteAllText((Join-Path $sRepo "phone\src\$name.kt"), "class $name`n") }
        $sa = @{ SourceRoot = $sFms; DestinationRoot = $sRepo; Ledger = $sLedger }
        $sx = @{ SourceRoot = $sFms; Ledger = $sLedger }
        function Invoke-Scope([hashtable] $Extra = @{}) { return Invoke-Fast 'check-drift.ps1' ($sa + $Extra) }
        function Write-Scope([string] $Json) { [System.IO.File]::WriteAllText($sScope, $Json) }
        $scopeJson = '{"version":1,"include":["app_v2/src/main/java/x/tourist/**","app_v2/src/**/*Sos*.kt"],"exclude":[]}'

        $run = Invoke-Fast 'record-port.ps1' ($sa + @{ Source = 'app_v2/src/main/java/x/tourist/A.kt'; Destination = 'phone/src/A.kt' })
        Assert-Case 'setup: one ported file' ($run.Code -eq 0) $run.Text

        $run = Invoke-Scope
        Assert-Case 'no scope file: the check passes and says it cannot see a new file (rule 5, a recorded blindness)' ($run.Code -eq 0 -and $run.Text -match 'Scope: none' -and $run.Text -notmatch 'NEW SOURCE') $run.Text

        Write-Scope $scopeJson
        $run = Invoke-Scope
        Assert-Case 'a file added to the source inside the scope is NEW SOURCE and fails the release form' ($run.Code -eq 1 -and $run.Text -match 'NEW SOURCE\s+app_v2/src/main/java/x/tourist/B\.kt' -and @($run.Text -split "`n")[-1] -match '^UNCARRIED:') $run.Text
        Assert-Case 'a ported file with a row is not NEW SOURCE' ($run.Text -notmatch 'NEW SOURCE\s+app_v2/src/main/java/x/tourist/A\.kt') $run.Text
        Assert-Case 'a file outside the scope is not reported' ($run.Text -notmatch 'x/other/C\.kt') $run.Text
        Assert-Case 'a name glob matches at any depth, and `**/` matches zero directories' ($run.Text -match 'NEW SOURCE\s+app_v2/src/main/java/x/other/deep/DeepSos\.kt' -and $run.Text -match 'NEW SOURCE\s+app_v2/src/TopSos\.kt') $run.Text
        $json = (Invoke-Scope @{ Json = $true }).Text | ConvertFrom-Json
        Assert-Case '-Json carries the scope counts and the NEW SOURCE rows' ($json.scope.newSource -eq 3 -and $json.scope.files -eq 4 -and @($json.uncarried | Where-Object state -eq 'NEW SOURCE').Count -eq 3) ($json | ConvertTo-Json -Depth 6)

        # Resolution 1: port it.
        $run = Invoke-Fast 'record-port.ps1' ($sa + @{ Source = 'app_v2/src/main/java/x/tourist/B.kt'; Destination = 'phone/src/B.kt' })
        $run = Invoke-Scope
        Assert-Case 'porting a NEW SOURCE (record-port) resolves it' ($run.Text -notmatch 'x/tourist/B\.kt') $run.Text

        # Resolution 2: exclude it - a pinned exclusion covers one version.
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/other/deep/DeepSos.kt'; Reason = 'A name collision, not the kit.'; Pin = $true })
        Assert-Case 'exclude-source -Pin writes a pinned exclusion' ($run.Code -eq 0 -and $run.Text -match 'pinned at') $run.Text
        $pinned = @((Get-Content -LiteralPath $sScope -Raw | ConvertFrom-Json).exclude)[0]
        $expectedPin = (Get-FileHash -LiteralPath (Join-Path $sFms 'app_v2\src\main\java\x\other\deep\DeepSos.kt') -Algorithm SHA256).Hash.ToLowerInvariant()
        Assert-Case 'the pin is the computed hash of the source, with the decision date' ($pinned.sourceSha256 -eq $expectedPin -and $pinned.decidedOn -match '^\d{4}-\d{2}-\d{2}$' -and $pinned.reason -eq 'A name collision, not the kit.') ($pinned | ConvertTo-Json)
        $run = Invoke-Scope
        Assert-Case 'an excluded file is counted, not failed' ($run.Text -notmatch 'NEW SOURCE\s+app_v2/src/main/java/x/other/deep/DeepSos\.kt' -and $run.Text -match '1 excluded') $run.Text

        Write-Src 'app_v2/src/main/java/x/other/deep/DeepSos.kt' "class DeepSos2`n"
        $run = Invoke-Scope
        Assert-Case 'a change to a pinned-excluded file is NEW SOURCE again, naming the stale decision' ($run.Text -match 'NEW SOURCE\s+app_v2/src/main/java/x/other/deep/DeepSos\.kt' -and $run.Text -match 'covered an older version') $run.Text
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/other/deep/DeepSos.kt'; Reason = 'Still a name collision after the change.'; Pin = $true })
        $afterPins = @((Get-Content -LiteralPath $sScope -Raw | ConvertFrom-Json).exclude)
        Assert-Case 're-deciding a stale pin replaces its entry (one entry, new hash)' ($run.Code -eq 0 -and $run.Text -match 're-decided' -and $afterPins.Count -eq 1) $run.Text

        # Standing exclusion by glob, and a ticketed gap.
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/*Sos*.kt'; Reason = 'Top-level Sos files belong to the sorter.' })
        $run = Invoke-Scope
        Assert-Case 'a standing glob exclusion covers a file whatever its hash' ($run.Code -eq 0 -and $run.Text -notmatch 'NEW SOURCE\s+app_v2' -and $run.Text -match '0 NEW SOURCE' -and $run.Text -match 'OK: nothing uncarried') $run.Text
        Write-Src 'app_v2/src/main/java/x/tourist/Gap.kt' "class Gap`n"
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/Gap.kt'; Reason = 'Not ported yet; the port ticket removes this entry.'; Ticket = 'S0099' })
        $run = Invoke-Scope
        $json = (Invoke-Scope @{ Json = $true }).Text | ConvertFrom-Json
        Assert-Case 'a ticketed gap is listed as a gap and does not fail' ($run.Code -eq 0 -and $run.Text -match 'gap\s+app_v2/src/main/java/x/tourist/Gap\.kt.*S0099' -and $json.scope.gaps -eq 1 -and $json.scope.gapSources[0].ticket -eq 'S0099') $run.Text

        # Refusals.
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/Typo.kt'; Reason = 'A file that is not there at all.' })
        Assert-Case 'an exclusion that matches nothing is refused (a typo guard)' ($run.Code -eq 2 -and $run.Text -match 'matches no file') $run.Text
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/A.kt'; Reason = 'Trying to exclude a ported file.' })
        Assert-Case 'a ported file is never excluded' ($run.Code -eq 2 -and $run.Text -match 'ported') $run.Text
        Write-Src 'app_v2/src/main/java/x/tourist/D.kt' "class D`n"
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/D.kt'; Reason = 'x' })
        Assert-Case 'a reason is required and must say something' ($run.Code -eq 2 -and $run.Text -match 'reason') $run.Text
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/*.kt'; Reason = 'A glob cannot be pinned to one hash.'; Pin = $true })
        Assert-Case 'a glob cannot be pinned' ($run.Code -eq 2 -and $run.Text -match 'cannot be pinned') $run.Text
        $run = Invoke-Fast 'exclude-source.ps1' ($sx + @{ Source = 'app_v2/src/main/java/x/tourist/D.kt'; Reason = 'Bad ticket id given here.'; Ticket = 'T12' })
        Assert-Case 'a ticket id must be Snnnn' ($run.Code -eq 2) $run.Text

        # The lag budget counts a NEW SOURCE from the date its current version appeared.
        (Get-Item -LiteralPath (Join-Path $sFms 'app_v2\src\main\java\x\tourist\D.kt')).LastWriteTime = (Get-Date).AddDays(-3)
        $run = Invoke-Scope @{ MaxAgeDays = 7 }
        Assert-Case 'a NEW SOURCE within the budget is reported and does not fail' ($run.Code -eq 0 -and $run.Text -match 'WITHIN BUDGET' -and $run.Text -match '3 day\(s\) ago') $run.Text
        $run = Invoke-Scope @{ MaxAgeDays = 2 }
        Assert-Case 'a NEW SOURCE past the budget fails (exit 1)' ($run.Code -eq 1 -and $run.Text -match 'PAST BUDGET') $run.Text
        Remove-Item -LiteralPath (Join-Path $sFms 'app_v2\src\main\java\x\tourist\D.kt')

        # An exclusion that covers nothing is informative, never a failure.
        Remove-Item -LiteralPath (Join-Path $sFms 'app_v2\src\main\java\x\tourist\Gap.kt')
        $run = Invoke-Scope
        Assert-Case 'an exclusion that covers no file is listed as unused and never fails' ($run.Code -eq 0 -and $run.Text -match 'unused\s+exclusion') $run.Text

        # A malformed scope stops the check.
        Write-Scope '{"version":1,"include":["*/x/**"]}'
        $run = Invoke-Scope
        Assert-Case 'a glob that does not start with a literal directory stops the check (exit 2)' ($run.Code -eq 2 -and $run.Text -match 'literal directory') $run.Text
        Write-Scope '{"version":1,"include":["app_v2/src/**"],"exclude":[{"glob":"app_v2/src/a.kt"}]}'
        $run = Invoke-Scope
        Assert-Case 'an exclusion with no reason stops the check (exit 2)' ($run.Code -eq 2 -and $run.Text -match 'reason') $run.Text
        Write-Scope '{"version":1,"include":["../escape/**"]}'
        $run = Invoke-Scope
        Assert-Case 'a glob that climbs out of the source tree stops the check (exit 2)' ($run.Code -eq 2) $run.Text
        Write-Scope $scopeJson

        # Partial rows (PORT-LEDGER 0.1 rule 6).
        $run = Invoke-Fast 'mark-partial.ps1' @{ Ledger = $sLedger; Source = 'app_v2/src/main/java/x/tourist/A.kt'; Destination = 'phone/src/A.kt'; Region = 'the class A only' }
        $line = [System.IO.File]::ReadAllLines($sLedger) | Where-Object { $_ -match 'tourist/A\.kt' } | Select-Object -First 1
        $rowA = $line | ConvertFrom-Json -AsHashtable
        Assert-Case 'mark-partial writes kind and region and nothing else of the row' ($run.Code -eq 0 -and $rowA['kind'] -eq 'partial' -and $rowA['region'] -eq 'the class A only' -and $rowA['sourceSha256'] -match '^[0-9a-f]{64}$' -and -not $rowA.ContainsKey('carriedOn')) $run.Text
        Write-Src 'app_v2/src/main/java/x/tourist/A.kt' "class A2`n"
        $run = Invoke-Scope
        Assert-Case 'a drifted partial row says that only part of the file is carried, and names the part' ($run.Code -eq 1 -and $run.Text -match 'DRIFT\s+app_v2/src/main/java/x/tourist/A\.kt' -and $run.Text -match 'PARTIAL: only part of this file is carried here - the class A only') $run.Text
        $json = (Invoke-Scope @{ Json = $true }).Text | ConvertFrom-Json
        $driftA = @($json.uncarried | Where-Object { $_.source -like '*tourist/A.kt' })[0]
        Assert-Case '-Json carries kind and region of an uncarried row' ($driftA.kind -eq 'partial' -and $driftA.region -eq 'the class A only') ($json | ConvertTo-Json -Depth 6)
        $run = Invoke-Fast 'mark-partial.ps1' @{ Ledger = $sLedger; Source = 'app_v2/src/main/java/x/tourist/A.kt'; Destination = 'phone/src/A.kt'; Full = $true }
        $run = Invoke-Scope
        Assert-Case 'mark-partial -Full makes it a whole-file row again (no PARTIAL line)' ($run.Text -match 'DRIFT\s+app_v2/src/main/java/x/tourist/A\.kt' -and $run.Text -notmatch 'PARTIAL:') $run.Text
        $run = Invoke-Fast 'mark-partial.ps1' @{ Ledger = $sLedger; Source = 'app_v2/src/main/java/x/tourist/A.kt'; Destination = 'phone/src/A.kt' }
        Assert-Case 'mark-partial without a region is refused' ($run.Code -eq 2 -and $run.Text -match 'needs -Region') $run.Text
        [System.IO.File]::WriteAllText((Join-Path $sRepo 'phone\src\C.kt'), "class C`n")
        $run = Invoke-Fast 'record-port.ps1' ($sa + @{ Source = 'app_v2/src/main/java/x/other/C.kt'; Destination = 'phone/src/C.kt'; Region = 'the C part' })
        $lineC = [System.IO.File]::ReadAllLines($sLedger) | Where-Object { $_ -match 'other/C\.kt' } | Select-Object -First 1
        $rowC = $lineC | ConvertFrom-Json -AsHashtable
        Assert-Case 'record-port -Region records a new row as partial' ($run.Code -eq 0 -and $rowC['kind'] -eq 'partial' -and $rowC['region'] -eq 'the C part') $run.Text
        $ledgerText = [System.IO.File]::ReadAllText($sLedger)
        [System.IO.File]::WriteAllText($sLedger, $ledgerText.Replace('"kind":"partial","region":"the C part"', '"kind":"partial"'))
        $run = Invoke-Scope
        Assert-Case 'a partial row with no region stops the check (exit 2)' ($run.Code -eq 2 -and $run.Text -match "needs a 'region'") $run.Text
        [System.IO.File]::WriteAllText($sLedger, $ledgerText.Replace('"kind":"partial"', '"kind":"half"'))
        $run = Invoke-Scope
        Assert-Case 'an unknown kind stops the check (exit 2)' ($run.Code -eq 2 -and $run.Text -match 'not full or partial') $run.Text

        # Resources (S0068): the scope and the ledger are about files, not about Kotlin, so a layout, a drawable or a
        # widget xml of a kit name is watched like a class, with the same statuses and the same two resolutions.
        Write-Host 'kit resource cases (S0068)'
        $rFms = Join-Path $tree 'rfms'
        $rRepo = Join-Path $tree 'rrepo'
        New-Item -ItemType Directory -Force -Path (Join-Path $rFms 'app_v2\src\main\res\layout-land'), (Join-Path $rFms 'app_v2\src\main\res\drawable'), (Join-Path $rFms 'app_v2\src\launcherEnabled\res\layout'), (Join-Path $rRepo 'docs'), (Join-Path $rRepo 'phone\src\main\res\layout-land') | Out-Null
        $rLedger = Join-Path $rRepo 'docs\port-ledger.jsonl'
        $rScope = Join-Path $rRepo 'docs\port-scope.json'
        function Write-Res([string] $Relative, [string] $Text) { [System.IO.File]::WriteAllText((Join-Path $rFms ($Relative -replace '/', '\')), $Text) }
        Write-Res 'app_v2/src/main/res/layout-land/activity_stopwatch.xml' "<root a=`"1`"/>`n"
        Write-Res 'app_v2/src/main/res/drawable/ic_plain.xml' "<vector/>`n"
        Write-Res 'app_v2/src/launcherEnabled/res/layout/gadget_launcher_compass.xml' "<root/>`n"
        [System.IO.File]::WriteAllText($rScope, '{"version":1,"include":["app_v2/src/*/res/**/*stopwatch*","app_v2/src/*/res/**/*compass*"],"exclude":[]}')
        $rDest = Join-Path $rRepo 'phone\src\main\res\layout-land\activity_stopwatch.xml'
        [System.IO.File]::WriteAllText($rDest, "<root a=`"1`" local=`"2`"/>`n")
        $rb = @{ SourceRoot = $rFms; DestinationRoot = $rRepo; Ledger = $rLedger; Scope = $rScope }
        $run = Invoke-Fast 'check-drift.ps1' $rb
        Assert-Case 'a resource with a kit word is NEW SOURCE, in any source set, at any depth of res' ($run.Code -eq 1 -and $run.Text -match 'NEW SOURCE\s+app_v2/src/main/res/layout-land/activity_stopwatch\.xml' -and $run.Text -match 'NEW SOURCE\s+app_v2/src/launcherEnabled/res/layout/gadget_launcher_compass\.xml') $run.Text
        Assert-Case 'a resource with no kit word is not reported' ($run.Text -notmatch 'ic_plain') $run.Text

        $run = Invoke-Fast 'record-port.ps1' @{ SourceRoot = $rFms; DestinationRoot = $rRepo; Ledger = $rLedger; Source = 'app_v2/src/main/res/layout-land/activity_stopwatch.xml'; Destination = 'phone/src/main/res/layout-land/activity_stopwatch.xml'; Region = 'adapted: the command row is a CommandFlowLayout' }
        Assert-Case 'record-port writes a partial row for an adapted layout' ($run.Code -eq 0) $run.Text
        $run = Invoke-Fast 'exclude-source.ps1' @{ SourceRoot = $rFms; Scope = $rScope; Ledger = $rLedger; Source = 'app_v2/src/launcherEnabled/res/layout/gadget_launcher_compass.xml'; Reason = 'A launcher gadget, not the kit.'; Pin = $true }
        Assert-Case 'exclude-source pins a resource like a class' ($run.Code -eq 0 -and $run.Text -match 'pinned at') $run.Text
        $run = Invoke-Fast 'check-drift.ps1' $rb
        Assert-Case 'a recorded and an excluded resource leave the check in step' ($run.Code -eq 0 -and $run.Text -match '0 NEW SOURCE' -and $run.Text -match 'OK: nothing uncarried') $run.Text

        Write-Res 'app_v2/src/main/res/layout-land/activity_stopwatch.xml' "<root a=`"2`"/>`n"
        $run = Invoke-Fast 'check-drift.ps1' $rb
        Assert-Case 'a changed resource is DRIFT and names the adapted part' ($run.Code -eq 1 -and $run.Text -match 'DRIFT\s+app_v2/src/main/res/layout-land/activity_stopwatch\.xml' -and $run.Text -match 'PARTIAL: only part of this file is carried here - adapted: the command row is a CommandFlowLayout') $run.Text
        $run = Invoke-Fast 'record-port.ps1' @{ SourceRoot = $rFms; DestinationRoot = $rRepo; Ledger = $rLedger; Source = 'app_v2/src/main/res/layout-land/activity_stopwatch.xml'; Destination = 'phone/src/main/res/layout-land/activity_stopwatch.xml'; Refresh = $true }
        $run = Invoke-Fast 'check-drift.ps1' $rb
        Assert-Case 'carrying the resource (record-port -Refresh) puts it in step again' ($run.Code -eq 0 -and $run.Text -match 'OK: nothing uncarried') $run.Text
    }

    if ($Section -in 'all', 'values') {
        Write-Host 'value-table key watch cases (S0071)'
        $vFms = Join-Path $tree 'vfms'
        $vRepo = Join-Path $tree 'vrepo'
        $vSrcValues = Join-Path $vFms 'app_v2\src\main\res\values'
        $vDstValues = Join-Path $vRepo 'phone\src\main\res\values'
        New-Item -ItemType Directory -Force -Path $vSrcValues, $vDstValues, (Join-Path $vRepo 'phone\src\main\java\x'), (Join-Path $vRepo 'phone\src\main\res\layout'), (Join-Path $vRepo 'docs\help\src') | Out-Null
        $vLedger = Join-Path $vRepo 'docs\port-ledger.jsonl'
        $vValues = Join-Path $vRepo 'docs\port-values.jsonl'
        function Write-SrcValues([string] $Body) { [System.IO.File]::WriteAllText((Join-Path $vSrcValues 'strings.xml'), "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<resources xmlns:tools=`"http://schemas.android.com/tools`">`n$Body`n</resources>`n") }
        $srcBody = @(
            '    <string name="a">Hello %1$s</string>',
            '    <string name="b">Unused</string>',
            '    <dimen name="d">8dp</dimen>',
            '    <dimen name="pad">4dp</dimen>',
            '    <style name="Widget.FastMediaSorter.Card" parent="Widget.Material3.CardView"><item name="contentPadding">@dimen/pad</item></style>'
        ) -join "`n"
        Write-SrcValues $srcBody
        [System.IO.File]::WriteAllText((Join-Path $vDstValues 'strings.xml'), @"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="a">Hello, %1`$s</string>
    <string name="b">Unused</string>
    <string name="own_only">Mine</string>
    <dimen name="d">8dp</dimen>
    <dimen name="pad">4dp</dimen>
    <style name="Widget.Tourist.Card" parent="Widget.Material3.CardView"><item name="contentPadding">@dimen/pad</item></style>
</resources>
"@)
        [System.IO.File]::WriteAllText((Join-Path $vRepo 'phone\src\main\java\x\K.kt'), "val t = R.string.a + R.string.own_only + android.R.string.ok`n")
        $vLayout = Join-Path $vRepo 'phone\src\main\res\layout\v.xml'
        [System.IO.File]::WriteAllText($vLayout, "<V style=`"@style/Widget.Tourist.Card`" h=`"@dimen/d`" c=`"@android:color/white`"/>`n")
        [System.IO.File]::WriteAllText((Join-Path $vRepo 'docs\help\src\x.json'), '{"en":"Press {ui:a}."}')
        $fakeHash = 'a' * 64
        [System.IO.File]::WriteAllText($vLedger, (@(
                    "{`"source`":`"app_v2/src/main/java/x/K.kt`",`"sourceSha256`":`"$fakeHash`",`"destination`":`"phone/src/main/java/x/K.kt`",`"portedOn`":`"2026-11-14`"}",
                    "{`"source`":`"app_v2/src/main/res/layout/v.xml`",`"sourceSha256`":`"$fakeHash`",`"destination`":`"phone/src/main/res/layout/v.xml`",`"portedOn`":`"2026-11-14`"}"
                ) -join "`n") + "`n")
        $va = @{ SourceRoot = $vFms; DestinationRoot = $vRepo; Ledger = $vLedger; Values = $vValues }

        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'every key a ported file uses and both tables define is UNANCHORED at first, through a style and its renamed source name' ($run.Code -eq 1 -and $run.Text -match '4 watched key' -and $run.Text -match 'UNANCHORED\s+phone/string:a' -and $run.Text -match 'UNANCHORED\s+phone/style:Widget_Tourist_Card' -and $run.Text -match 'UNANCHORED\s+phone/dimen:pad' -and $run.Text -match 'UNANCHORED\s+phone/dimen:d') $run.Text
        Assert-Case 'an own key, an unused key and a platform key are not watched' ($run.Text -notmatch 'own_only' -and $run.Text -notmatch 'string:b' -and $run.Text -notmatch 'string:ok' -and $run.Text -notmatch 'color:white') $run.Text
        $run = Invoke-Fast 'check-values.ps1' ($va + @{ MaxAgeDays = 7 })
        Assert-Case 'an UNANCHORED key fails the between-releases form too' ($run.Code -eq 1 -and $run.Text -match 'VALUES PAST BUDGET') $run.Text

        $run = Invoke-Fast 'record-values.ps1' $va
        Assert-Case 'record-values anchors the four keys' ($run.Code -eq 0 -and $run.Text -match '4 anchor\(s\) added') $run.Text
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'anchored keys are in step' ($run.Code -eq 0 -and $run.Text -match 'OK: every watched value is in step') $run.Text

        Write-SrcValues ("    <!-- a comment -->`n" + ($srcBody -replace '    ', "`t`t") + "`n    <string name=`"c`" tools:ignore=`"x`">New</string>")
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'a reformatted table, a comment and a new key nobody uses are no change' ($run.Code -eq 0) $run.Text

        Write-SrcValues ($srcBody -replace 'Hello %1\$s', 'Hello %1$d')
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'a changed placeholder is VALUE DRIFT, with the help prose that cites the string' ($run.Code -eq 1 -and $run.Text -match 'VALUE DRIFT\s+phone/string:a' -and $run.Text -match 'cited by help: docs/help/src/x\.json') $run.Text
        $run = Invoke-Fast 'check-values.ps1' ($va + @{ MaxAgeDays = 7 })
        Assert-Case 'a young VALUE DRIFT is within the budget' ($run.Code -eq 0 -and $run.Text -match 'VALUES WITHIN BUDGET: 1') $run.Text
        $run = Invoke-Fast 'record-values.ps1' ($va + @{ Decide = $true; Key = @('phone/string:a'); Note = 'this product says it its own way' })
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'a decision pinned to the value covers it' ($run.Code -eq 0 -and $run.Text -match '1 decided') $run.Text

        Write-SrcValues (($srcBody -replace 'Hello %1\$s', 'Hello %1$d') -replace '4dp', '6dp')
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'a dimen that only a watched style uses is VALUE DRIFT' ($run.Code -eq 1 -and $run.Text -match 'VALUE DRIFT\s+phone/dimen:pad') $run.Text
        $run = Invoke-Fast 'record-values.ps1' ($va + @{ Refresh = $true; Key = @('phone/dimen:pad') })
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'carrying the key (record-values -Refresh) puts it in step again' ($run.Code -eq 0) $run.Text

        Write-SrcValues ((($srcBody -replace 'Hello %1\$s', 'Hello %1$d') -replace '4dp', '6dp') -replace '    <dimen name="d">8dp</dimen>\n', '')
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'a key the source no longer defines is VALUE GONE' ($run.Code -eq 1 -and $run.Text -match 'VALUE GONE\s+phone/dimen:d') $run.Text
        [System.IO.File]::WriteAllText($vLayout, "<V style=`"@style/Widget.Tourist.Card`"/>`n")
        $run = Invoke-Fast 'check-values.ps1' $va
        Assert-Case 'once no ported file uses it, the anchor is unused, not failed' ($run.Code -eq 0 -and $run.Text -match '1 unused anchor') $run.Text
        $run = Invoke-Fast 'record-values.ps1' $va
        Assert-Case 'record-values prunes the unused anchor' ($run.Code -eq 0 -and $run.Text -match '1 unused anchor\(s\) removed; 3 anchor') $run.Text
        $run = Invoke-Fast 'record-values.ps1' ($va + @{ Refresh = $true; Key = @('phone/string:nothing') })
        Assert-Case 'a key that is not anchored is refused' ($run.Code -eq 1) $run.Text
    }
}
finally {
    Remove-Item -LiteralPath $tree -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ""
Write-Host "port ledger self-test: $($script:Passed) passed, $($script:Failed) failed."
if ($script:Failed -gt 0) { exit 1 }
exit 0
