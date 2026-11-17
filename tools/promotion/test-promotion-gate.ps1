#requires -Version 7.0
<#
.SYNOPSIS
    Self-test of the promotion gate (S0012 P3): a seeded copy of the real sources with one defect per case; each defect must be
    named by exactly the finding kind that guards it, and the clean copy must pass. A guard that inspects nothing passes as quietly
    as a clean tree, so every case here must fail first.
.DESCRIPTION
    Copies every file the gate reads (Get-PromotionInputPaths) into temp/S0012/promotion-selftest/seed once, then per case edits one
    or two files in place, runs Invoke-PromotionGate in this process, compares the finding kinds and restores the files. Groups keep
    each run short: terms (names, the versus phrasing, a ranking word, a tracker parameter), claims (the over-claims and their
    disclaimers, the negation exemption), fields (limits, topics, agreement, contact, pointers), build (build files, a missing source,
    a defective list). Release tier: it runs with the pre-flight; the timings of each group
    are in CLAUDE.md section 7.
.PARAMETER RepoRoot
    Repository root. Default: two levels above this script's folder.
.PARAMETER Group
    all (default), terms, claims, fields or build.
.NOTES
    Exit codes (CHECK-VERDICT): 0 every case behaved; 1 a case did not; 2 could not run. Last line: promotion-gate-selftest: PASS (n cases) or FAIL.
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [ValidateSet('all', 'terms', 'claims', 'fields', 'build')][string]$Group = 'all'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
. (Join-Path $PSScriptRoot '_promotion.ps1')

$work = Join-Path $RepoRoot 'temp/S0012/promotion-selftest'
$seed = Join-Path $work 'seed'
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
try {
    foreach ($rel in (Get-PromotionInputPaths $RepoRoot)) {
        $src = Join-Path $RepoRoot $rel
        if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { Write-Host "promotion-gate-selftest: COULD NOT RUN (source $rel is missing from the real tree)"; exit 2 }
        $dest = Join-Path $seed $rel
        $null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest)
        Copy-Item -LiteralPath $src -Destination $dest
    }
    # The targets of the positioning pointers: a file is copied, a folder is created empty (the gate only tests that it exists).
    foreach ($p in (Get-PromotionPointers (Read-PromotionText (Join-Path $RepoRoot 'docs/POSITIONING.md')))) {
        $src = Join-Path $RepoRoot $p.TrimEnd('/')
        $dest = Join-Path $seed $p.TrimEnd('/')
        if (Test-Path -LiteralPath $src -PathType Container) { $null = New-Item -ItemType Directory -Force -Path $dest }
        elseif (Test-Path -LiteralPath $src -PathType Leaf) {
            if (-not (Test-Path -LiteralPath $dest)) { $null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest); Copy-Item -LiteralPath $src -Destination $dest }
        }
        else { Write-Host "promotion-gate-selftest: COULD NOT RUN (pointer $p of docs/POSITIONING.md is missing from the real tree)"; exit 2 }
    }
} catch { Write-Host "promotion-gate-selftest: COULD NOT RUN ($($_.Exception.Message))"; exit 2 }

function Edit-Seed([string]$Rel, [string]$Pattern, [string]$Replacement) {
    $path = Join-Path $seed $Rel
    $text = Read-PromotionText $path
    if (-not [regex]::IsMatch($text, $Pattern)) { throw "seed anchor '$Pattern' is not in $Rel" }
    [IO.File]::WriteAllText($path, [regex]::Replace($text, $Pattern, $Replacement.Replace('$', '$$'), 1), $script:PromotionUtf8)
}
function Append-Seed([string]$Rel, [string]$Text) {
    $path = Join-Path $seed $Rel
    [IO.File]::WriteAllText($path, (Read-PromotionText $path) + "`n`n" + $Text + "`n", $script:PromotionUtf8)
}

$results = [Collections.Generic.List[string]]::new()
$failed = 0
function Test-Case([string]$Name, [string[]]$Touch, [scriptblock]$Mutate, [string[]]$Expect, [string[]]$Forbid = @()) {
    $err = $null
    try {
        & $Mutate
        $findings = @((Invoke-PromotionGate -Root $seed).Findings)
        $kinds = @($findings | ForEach-Object { ($_ -split ' ', 2)[0] } | Select-Object -Unique)
        $missing = @($Expect | Where-Object { $_ -ne 'PASS' -and $kinds -notcontains $_ })
        $extra = @($Forbid | Where-Object { $kinds -contains $_ })
        if ($Expect -contains 'PASS' -and $findings.Count -ne 0) { $err = "expected a clean pass, got: $($findings -join ' || ')" }
        elseif ($missing.Count) { $err = "expected kind(s) $($missing -join ', '), got: $(if ($kinds.Count) { $kinds -join ', ' } else { 'none' })" }
        elseif ($extra.Count) { $err = "kind(s) $($extra -join ', ') must not appear, got: $($kinds -join ', ')" }
    } catch { $err = "case threw: $($_.Exception.Message)" }
    foreach ($rel in $Touch) {
        $real = Join-Path $RepoRoot $rel
        $dest = Join-Path $seed $rel
        Copy-Item -LiteralPath $real -Destination $dest -Force
    }
    if ($err) { $script:failed++; $script:results.Add("FAIL $Name - $err") } else { $script:results.Add("ok   $Name") }
}

$readme = 'README.md'
$en = 'docs/play/PLAY_LISTING.md'
$ru = 'docs/play/PLAY_LISTING-ru.md'
$pos = 'docs/POSITIONING.md'

if ($Group -in 'all', 'terms') {
    Test-Case 'the seeded copy of the real tree passes' @() { } @('PASS')
    Test-Case 'a competitor name in the README' @($readme) { Append-Seed $readme 'Tourist works well next to Komoot on long trips.' } @('FORBIDDEN-TERM')
    Test-Case 'a competitor name in a site page' @('site/index.html') { Edit-Seed 'site/index.html' '</body>' '<p>Compare Strava.</p></body>' } @('FORBIDDEN-TERM')
    Test-Case 'an "alternative to" phrasing' @($readme) { Append-Seed $readme 'Tourist is an alternative to Foo.' } @('FORBIDDEN-TERM')
    Test-Case 'a ranking word in the short description' @($en) { Edit-Seed $en 'Compass dashboard, SOS' 'Best compass dashboard, SOS' } @('FORBIDDEN-TERM', 'AGREE')
    Test-Case 'a utm parameter on a link' @($readme) { Append-Seed $readme '[site](https://example.org/?utm_source=a)' } @('FORBIDDEN-TERM')
}

if ($Group -in 'all', 'claims') {
    Test-Case 'an emergency-service claim' @($readme) { Append-Seed $readme 'Tourist is an emergency service for hikers.' } @('FORBIDDEN-TERM')
    Test-Case 'a waterproof claim' @($readme) { Append-Seed $readme 'The flashlight is waterproof.' } @('FORBIDDEN-TERM')
    Test-Case 'a certified-instrument claim' @($readme) { Append-Seed $readme 'The compass is a certified instrument.' } @('FORBIDDEN-TERM')
    Test-Case 'an SMS claim' @($readme) { Append-Seed $readme 'SOS sends an SMS to your friends.' } @('FORBIDDEN-TERM')
    Test-Case 'the disclaimers of the same words pass' @($readme) {
        Append-Seed $readme 'SOS does not replace calling the emergency services. The light is a touch lock, not waterproofing, and the readings are not a certified instrument. It sends no SMS.'
    } @('PASS')
    Test-Case 'a Russian disclaimer passes' @($readme) { Append-Seed $readme 'Сигнал не заменяет вызов экстренных служб, а водный фонарик - блокировка касаний, а не водонепроницаемость.' } @('PASS')
    Test-Case 'a Russian over-claim' @($readme) { Append-Seed $readme 'Сигнал SOS - это экстренная служба для туристов.' } @('FORBIDDEN-TERM')
}

if ($Group -in 'all', 'fields') {
    Test-Case 'a promotion word in the short description' @($en) { Edit-Seed $en 'Compass dashboard, SOS' 'Free compass dashboard, SOS' } @('FORBIDDEN-FIELD')
    Test-Case 'a title over 30 characters' @($en) { Edit-Seed $en '(?m)^Tourist: Hiking Kit[ \t]*$' 'Tourist: Hiking Kit for every hiker and trail' } @('LIMIT')
    Test-Case 'a short description over 80 characters' @($en) {
        Edit-Seed $en '(?m)^Compass dashboard, SOS, flashlights and a stopwatch for hikes, phone and watch[ \t]*$' 'Compass dashboard, SOS, flashlights and a stopwatch for hikes, on your phone and on your watch, in the rain'
    } @('LIMIT')
    Test-Case 'twenty-one topics' @($pos) { Edit-Seed $pos ', wear-os \|' ', wear-os, a1, a2, a3, a4, a5, a6, a7 |' } @('TOPICS')
    Test-Case 'a topic GitHub would refuse' @($pos) { Edit-Seed $pos 'altimeter,' 'Wear OS,' } @('TOPICS')
    Test-Case 'a competitor name as a topic' @($pos) { Edit-Seed $pos 'altimeter,' 'komoot,' } @('FORBIDDEN-TERM')
    Test-Case 'a foreign contact address' @($readme) { Append-Seed $readme 'Write to someone@example.com.' } @('CONTACT')
    Test-Case 'a positioning title that differs from the listing' @($pos) { Edit-Seed $pos '\| Tourist: набор для похода \|' '| Tourist: набор для турпохода |' } @('AGREE')
    Test-Case 'a full description that does not open with the product sentence' @($ru) { Edit-Seed $ru 'Tourist собирает инструменты' 'Tourist собирает все инструменты' } @('AGREE')
    Test-Case 'a pointer to a file that does not exist' @($pos) { Edit-Seed $pos 'ui/sos/SosCommandFromWatchHandler\.kt' 'ui/sos/SosCommandGone.kt' } @('POINTER')
}

if ($Group -in 'all', 'build') {
    Test-Case 'an analytics SDK in a build file' @('phone/build.gradle.kts') { Append-Seed 'phone/build.gradle.kts' 'dependencies { implementation("com.google.firebase:firebase-analytics:1.0") }' } @('FORBIDDEN-BUILD')
    Test-Case 'a missing listing file' @('docs/play/PLAY_LISTING-uk.md') { Remove-Item -LiteralPath (Join-Path $seed 'docs/play/PLAY_LISTING-uk.md') } @('MISSING')
    Test-Case 'a list pattern that does not compile' @('tools/promotion/forbidden-terms.json') { Edit-Seed 'tools/promotion/forbidden-terms.json' '"pattern": "firebase\|' '"pattern": "(firebase|' } @('BAD-LIST')
    Test-Case 'a repeated list id' @('tools/promotion/forbidden-terms.json') { Edit-Seed 'tools/promotion/forbidden-terms.json' '"id": "ranking-words"' '"id": "versus-phrasing"' } @('BAD-LIST')
    Test-Case 'a list reason under four words' @('tools/promotion/forbidden-terms.json') { Edit-Seed 'tools/promotion/forbidden-terms.json' '"reason": "no ranking or superlative claim[^"]*"' '"reason": "too short"' } @('BAD-LIST')
}

Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
foreach ($r in $results) { Write-Host $r }
if ($failed -eq 0) { Write-Host "promotion-gate-selftest: PASS ($($results.Count) cases, group $Group)"; exit 0 }
Write-Host "promotion-gate-selftest: FAIL ($failed of $($results.Count) cases, group $Group)"
exit 1
