#requires -Version 7.0
<#
.SYNOPSIS
    Self-test of check-parity.ps1 and record-parity.ps1 on a throw-away tree. Release tier (child processes).

.DESCRIPTION
    Builds a fake FastMediaSorter inventory, a destination tree, a scope file, a journal and a map under temp/, runs the
    two scripts against them and asserts exit codes and report lines. Touches neither FastMediaSorter nor this
    repository's map. Exit codes: 0 every case passed, 1 a case failed.
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$work = Join-Path $repo ('temp\parity-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$utf8 = [System.Text.UTF8Encoding]::new($false)
$failures = 0

function Write-Utf8 { param($Path, $Text) New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null; [System.IO.File]::WriteAllText($Path, $Text, $utf8) }
function Rec { param($Id, $Area, $Name, $Status = 'active', $Desc = 'text') ([ordered]@{ id = $Id; area = $Area; name = $Name; description = $Desc; flavors = @('standard'); spec = $null; status = $Status } | ConvertTo-Json -Compress) }

function New-Tree {
    param([string[]] $Records, [string[]] $MapRows, [switch] $NoInventory)
    if (Test-Path $work) { Remove-Item -Recurse -Force $work }
    $fms = Join-Path $work 'fms'; $dest = Join-Path $work 'dest'
    if (-not $NoInventory) { Write-Utf8 (Join-Path $fms 'docs\ALL_FEATURES.jsonl') (($Records -join "`n") + "`n") } else { New-Item -ItemType Directory -Force -Path $fms | Out-Null }
    Write-Utf8 (Join-Path $dest 'phone\A.kt') 'class A'
    Write-Utf8 (Join-Path $dest 'phone\ATest.kt') 'class ATest'
    Write-Utf8 (Join-Path $dest 'PLAN\spec-catalog.jsonl') ('{"id":"S0001","name":"x","status":"Draft"}' + "`n" + '{"id":"S0002","name":"y","status":"Draft"}' + "`n")
    $scope = [ordered]@{ version = 1; inventory = 'docs/ALL_FEATURES.jsonl'; areas = @('Programs & Tools'); includeText = '(?i)\btorch\b'; includeIds = @('c.listed')
        groups = @([ordered]@{ key = 'g1'; basis = 'handoff-non-goal'; reason = 'not the kit' }) }
    Write-Utf8 (Join-Path $dest 'docs\kit-parity-scope.json') ($scope | ConvertTo-Json -Depth 5)
    Write-Utf8 (Join-Path $dest 'docs\kit-parity.jsonl') ((($MapRows -join "`n")) + $(if ($MapRows.Count) { "`n" } else { '' }))
    return [pscustomobject]@{ Fms = $fms; Dest = $dest; Map = (Join-Path $dest 'docs\kit-parity.jsonl'); Scope = (Join-Path $dest 'docs\kit-parity-scope.json'); Journal = (Join-Path $dest 'PLAN\spec-catalog.jsonl') }
}

function Row { param($Id, $Area, $State, [hashtable] $Extra = @{}) $o = [ordered]@{ id = $Id; name = "n $Id"; area = $Area; state = $State; form = 'phone' }; foreach ($k in $Extra.Keys) { $o[$k] = $Extra[$k] }; $o.reviewedOn = '2026-11-14'; $o | ConvertTo-Json -Compress -Depth 5 }

function Invoke-Script {
    param([string] $Script, $T, [string[]] $More = @())
    $out = & pwsh -NoProfile -File (Join-Path $PSScriptRoot $Script) -SourceRoot $T.Fms -MapFile $T.Map -ScopeFile $T.Scope -DestinationRoot $T.Dest -Journal $T.Journal @More 2>&1 | Out-String
    return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Assert { param([string] $Case, $Result, [int] $Code, [string[]] $Contains = @(), [string[]] $Lacks = @())
    $ok = $Result.Code -eq $Code
    foreach ($c in $Contains) { if ($Result.Out -notmatch [regex]::Escape($c)) { $ok = $false } }
    foreach ($c in $Lacks) { if ($Result.Out -match [regex]::Escape($c)) { $ok = $false } }
    if ($ok) { Write-Host "PASS  $Case" } else { $script:failures++; Write-Host "FAIL  $Case (exit $($Result.Code), expected $Code)"; Write-Host ($Result.Out.TrimEnd() -replace '(?m)^', '      ') }
}

$base = @((Rec 'a.one' 'Programs & Tools' 'One'), (Rec 'a.two' 'Programs & Tools' 'Two'), (Rec 'b.hit' 'General' 'A torch thing'), (Rec 'c.other' 'General' 'Other'), (Rec 'c.listed' 'General' 'Listed'), (Rec 'd.gone' 'Programs & Tools' 'Gone' 'removed'))
$goodRows = @(
    (Row 'a.one' 'Programs & Tools' 'present' @{ surface = @('phone/A.kt'); proof = @('phone/ATest.kt') }),
    (Row 'a.two' 'Programs & Tools' 'absent-by-design' @{ group = 'g1' }),
    (Row 'b.hit' 'General' 'gap' @{ ticket = 'S0001' }),
    (Row 'c.listed' 'General' 'absent-by-design' @{ group = 'g1' }))

try {
    $t = New-Tree $base $goodRows
    Assert 'clean map, an open gap is counted but not failed' (Invoke-Script 'check-parity.ps1' $t) 0 @('OK:', '1 gap (open)') @('NEW ')
    Assert 'in-scope record by text pattern and by explicit id need rows; out-of-scope record does not' (Invoke-Script 'check-parity.ps1' $t) 0 @('4 row(s) for 4 in-scope') @('c.other')
    Assert '-FailOnGap fails on the open gap' (Invoke-Script 'check-parity.ps1' $t @('-FailOnGap')) 1 @('GAP      b.hit', 'OPEN GAPS:')

    $t = New-Tree ($base + (Rec 'a.three' 'Programs & Tools' 'Three')) $goodRows
    Assert 'a new record in an included area is NEW' (Invoke-Script 'check-parity.ps1' $t) 1 @('NEW      a.three', 'NEW FUNCTIONALITY:')

    $t = New-Tree ($base + (Rec 'e.torch' 'Camera' 'Camera torch')) $goodRows
    Assert 'a new record matched by the text pattern is NEW' (Invoke-Script 'check-parity.ps1' $t) 1 @('NEW      e.torch')

    $t = New-Tree $base ($goodRows | Where-Object { $_ -notmatch 'a\.one' })
    $rows2 = @($goodRows[1], $goodRows[2], $goodRows[3], (Row 'a.one' 'Programs & Tools' 'present' @{ surface = @('phone/Missing.kt'); proof = @('phone/ATest.kt') }))
    $t = New-Tree $base $rows2
    Assert 'a surface file that does not exist is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @("file 'phone/Missing.kt' does not exist", 'INVALID ROWS:')

    $rows3 = @($goodRows[0], (Row 'a.two' 'Programs & Tools' 'absent-by-design' @{ group = 'nope' }), $goodRows[2], $goodRows[3])
    $t = New-Tree $base $rows3
    Assert 'an absent-by-design row with an unknown group is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @("group 'nope' is not in the scope file")

    $rows4 = @($goodRows[0], $goodRows[1], (Row 'b.hit' 'General' 'gap' @{ ticket = 'S0099' }), $goodRows[3])
    $t = New-Tree $base $rows4
    Assert 'a gap row whose ticket is not in the journal is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @("ticket 'S0099' is not in the journal")

    $rows5 = @((Row 'a.one' 'Programs & Tools' 'present' @{ surface = @('phone/A.kt'); proof = @(); }), $goodRows[1], $goodRows[2], $goodRows[3])
    $t = New-Tree $base $rows5
    Assert 'a present row with no proof and no note is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @('no proof and no note')

    $rows6 = @((Row 'a.one' 'Programs & Tools' 'present' @{ surface = @('phone/A.kt'); proof = @('phone/ATest.kt'); variants = @{ store = 'gap' } }), $goodRows[1], $goodRows[2], $goodRows[3])
    $t = New-Tree $base $rows6
    Assert 'a gap variant on a row that is not a gap is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @('a variant is a gap')

    $t = New-Tree $base ($goodRows + $goodRows[0])
    Assert 'a duplicate row is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @('duplicate row')

    $t = New-Tree $base ($goodRows + (Row 'z.gone' 'Programs & Tools' 'absent-by-design' @{ group = 'g1' }))
    Assert 'a row whose record is gone is STALE and does not fail' (Invoke-Script 'check-parity.ps1' $t) 0 @('STALE    z.gone', 'OK:')

    $t = New-Tree $base $goodRows -NoInventory
    Assert 'a missing inventory is exit 2' (Invoke-Script 'check-parity.ps1' $t) 2 @('could not run')

    $t = New-Tree $base ($goodRows + '{not json')
    Assert 'a malformed map line is exit 2' (Invoke-Script 'check-parity.ps1' $t) 2 @('could not run')

    $t = New-Tree ($base + (Rec 'a.three' 'Programs & Tools' 'Three')) $goodRows
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'a.three', '-State', 'absent-by-design', '-Group', 'g1')
    Assert 'record-parity adds a row' $r 0 @('added a.three')
    Assert 'the new row clears the NEW line' (Invoke-Script 'check-parity.ps1' $t) 0 @('OK:') @('NEW ')
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'a.three', '-State', 'gap', '-Ticket', 'S0002', '-Variant', 'store=gap')
    Assert 'record-parity replaces a row' $r 0 @('replaced a.three')
    $before = [System.IO.File]::ReadAllText($t.Map)
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'a.three', '-State', 'present', '-Surface', 'phone/Nope.kt', '-Proof', 'phone/ATest.kt')
    Assert 'record-parity refuses an invalid row and writes nothing' $r 1 @('INVALID a.three')
    if ([System.IO.File]::ReadAllText($t.Map) -ne $before) { $failures++; Write-Host 'FAIL  the map changed after a refused write' } else { Write-Host 'PASS  the map is untouched after a refused write' }
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'd.gone', '-State', 'absent-by-design', '-Group', 'g1')
    Assert 'record-parity refuses a record that is not active' $r 2 @('not an active record')
    $text = [System.IO.File]::ReadAllText($t.Map); $bytes = [System.IO.File]::ReadAllBytes($t.Map); $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    if ($hasBom -or $text.Contains("`r")) { $failures++; Write-Host "FAIL  the map must be UTF-8 without BOM and LF (bom=$hasBom)" } else { Write-Host 'PASS  the map is UTF-8 without BOM and LF' }

    # The owner's exception to a gap (S0053): no end date (S0086, the catalog's no-deadlines rule), never forged,
    # never on a row that is not a gap.
    $owner = { @{ acceptedOn = '2026-11-14'; by = 'owner'; evidence = 'PLAN/S0099.md section 3.3'; note = 'ships without it' } }
    $acceptedRows = @($goodRows[0], $goodRows[1], (Row 'b.hit' 'General' 'gap' @{ ticket = 'S0001'; exception = (& $owner) }), $goodRows[3])
    $t = New-Tree $base $acceptedRows
    Assert 'an owner exception with no end date takes the gap out of the release count' (Invoke-Script 'check-parity.ps1' $t @('-FailOnGap')) 0 @('ACCEPTED b.hit', 'OK:', '1 gap accepted by the owner', '0 gap (open)') @('OPEN GAPS:')
    $agentRows = @($goodRows[0], $goodRows[1], (Row 'b.hit' 'General' 'gap' @{ ticket = 'S0001'; exception = @{ acceptedOn = '2026-11-14'; by = 'agent'; evidence = 'e'; note = 'n' } }), $goodRows[3])
    $t = New-Tree $base $agentRows
    Assert 'an exception not written by the owner is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @("only the owner accepts a gap", 'INVALID ROWS:')
    $noEvidence = @($goodRows[0], $goodRows[1], (Row 'b.hit' 'General' 'gap' @{ ticket = 'S0001'; exception = @{ acceptedOn = '2026-11-14'; by = 'owner'; note = 'n' } }), $goodRows[3])
    $t = New-Tree $base $noEvidence
    Assert 'an exception with no evidence is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @("exception has no 'evidence'")
    $notGap = @((Row 'a.one' 'Programs & Tools' 'present' @{ surface = @('phone/A.kt'); proof = @('phone/ATest.kt'); exception = (& $owner) }), $goodRows[1], $goodRows[2], $goodRows[3])
    $t = New-Tree $base $notGap
    Assert 'an exception on a row that is not a gap is INVALID' (Invoke-Script 'check-parity.ps1' $t) 1 @('an exception belongs to a gap row')
    $t = New-Tree $base $goodRows
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'b.hit', '-State', 'gap', '-Ticket', 'S0001', '-AcceptGap', '-Evidence', 'PLAN/S0099.md section 3.3', '-Reason', 'ships without it')
    Assert 'record-parity -AcceptGap writes the owner exception with no end date' $r 0 @('replaced b.hit')
    Assert 'the recorded exception clears the release form' (Invoke-Script 'check-parity.ps1' $t @('-FailOnGap')) 0 @('ACCEPTED b.hit', 'OK:')
    $r = Invoke-Script 'record-parity.ps1' $t @('-Id', 'b.hit', '-State', 'gap', '-Ticket', 'S0001', '-AcceptGap', '-Evidence', 'PLAN/S0099.md section 3.3')
    Assert 'record-parity -AcceptGap without evidence and reason is refused' $r 2 @('needs -Evidence and -Reason')
}
finally {
    if (Test-Path $work) { Remove-Item -Recurse -Force $work }
}

if ($failures) { Write-Host "test-parity: $failures case(s) FAILED"; exit 1 }
Write-Host 'test-parity: all cases passed'
exit 0
