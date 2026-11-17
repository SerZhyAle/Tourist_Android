#requires -Version 7.0
<#
.SYNOPSIS
    Exercise the final verdict against synthetic pre-flights, packages and review records.
.NOTES
    Exit codes: 0 PASS, 1 FAIL, 2 fixture unavailable.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')
$fixtureRoot = Join-Path $script:RepoRoot ("temp\release-tests\" + [guid]::NewGuid().ToString('N'))
$finalizer = Join-Path $PSScriptRoot 'finalize-release.ps1'
$version = '2.60.9262.322'

function New-Fixture([string] $Name, [switch] $Dry) {
    $dir = Join-Path $fixtureRoot $Name
    $pkgDir = Join-Path $dir 'packages'
    New-Item -ItemType Directory -Force -Path $pkgDir | Out-Null
    $ids = @('source', 'drift', 'help', 'ui-source', 'strings', 'docs', 'site', 'promotion', 'docs-selftest',
        'ledger-selftest', 'strings-selftest', 'release-selftest', 'update-selftest', 'finalizer-selftest', 'family-selftest', 'parity-selftest', 'promotion-selftest',
        'family-drift', 'family-new-source', 'family-parity', 'family-contracts', 'family-help-docs', 'family-independence', 'family-gate',
        'plan', 'leaks', 'keys',
        'build-logic', 'build', 'packages', 'apk-metadata', 'ids', 'signatures', 'version', 'bundle-metadata', 'families',
        'contracts', 'reach', 'notices', 'notices-review', 'privacy-page', 'privacy', 'distribution-reach', 'channels')
    $checks = @($ids | ForEach-Object {
        $status = if ($_ -in @('privacy', 'distribution-reach', 'notices-review') -or ($Dry -and $_ -in @('source', 'keys', 'contracts'))) { 'OPEN' } else { 'PASS' }
        [pscustomobject]@{ id = $_; status = $status; detail = 'synthetic fixture' }
    })
    $expected = @(
        @{ key = 'phone-store'; kind = 'apk' }, @{ key = 'phone-store'; kind = 'aab' },
        @{ key = 'phone-noLegal'; kind = 'apk' }, @{ key = 'wear-store'; kind = 'apk' },
        @{ key = 'wear-store'; kind = 'aab' }, @{ key = 'wear-noLegal'; kind = 'apk' },
        @{ key = 'watchface'; kind = 'apk' }, @{ key = 'watchface'; kind = 'aab' })
    $artifacts = @()
    foreach ($item in $expected) {
        $file = "tourist-$($item.key)-$version.$($item.kind)"
        $path = Join-Path $pkgDir $file
        Set-Content -LiteralPath $path -Value "synthetic $($item.key) $($item.kind)"
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        $artifacts += [pscustomobject]@{ key = $item.key; kind = $item.kind; file = $file; sha256 = $hash }
        if ($item.kind -ne 'apk') { continue }
        $stepIds = @('identity', 'order', 'device-clear', 'prior', 'update', 'version', 'same-install', 'artifacts', 'data')
        if ($item.key -ne 'watchface') { $stepIds += @('prior-run', 'candidate-run') }
        $steps = @($stepIds | ForEach-Object { [pscustomobject]@{ id = $_; status = 'PASS'; detail = 'synthetic' } })
        $proof = [ordered]@{
            verdict = 'PASS'; package = $(if ($item.key -eq 'watchface') { $script:WatchFaceId } else { $script:PhoneWatchId })
            prior = @{ versionCode = 100; sha256 = ('a' * 64) }
            candidate = @{ file = $file; versionName = $version; versionCode = 101; sha256 = $hash }
            before = @{ versionCode = 100; firstInstallTime = 'fixture-time' }
            after = @{ versionCode = 101; firstInstallTime = 'fixture-time' }; steps = $steps
        }
        $proof | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $dir "update-proof-$([IO.Path]::GetFileNameWithoutExtension($file)).json") -Encoding utf8
    }
    $preflight = Join-Path $dir 'preflight.json'
    $build = [ordered]@{
        verdict = 'PASS'; version = $version
        source = $(if ($Dry) { 'working-tree snapshot on 0123456789ab' } else { 'commit ' + ('a' * 40) })
        checks = $checks; artifacts = $artifacts
    }
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $preflight -Encoding utf8
    $evidencePath = Join-Path $dir 'manual-evidence.txt'
    Set-Content -LiteralPath $evidencePath -Value 'synthetic review evidence'
    $evidenceHash = (Get-FileHash -LiteralPath $evidencePath -Algorithm SHA256).Hash.ToLowerInvariant()
    $review = [ordered]@{
        version = $version; preflightSha256 = (Get-FileHash -LiteralPath $preflight -Algorithm SHA256).Hash.ToLowerInvariant()
        reviewer = 'synthetic fixture'; checks = @('privacy', 'distribution-reach', 'notices-review', 'help-walk', 'ui-matrix', 'independence-absent', 'independence-beside' | ForEach-Object {
            [pscustomobject]@{ id = $_; status = 'PASS'; evidence = 'synthetic review'; file = 'manual-evidence.txt'; sha256 = $evidenceHash }
        })
    }
    $reviewPath = Join-Path $dir 'manual-review.json'
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reviewPath -Encoding utf8
    return [pscustomobject]@{ dir = $dir; preflight = $preflight; review = $reviewPath }
}

function Invoke-Fixture($Fixture, [int] $ExpectedExit, [bool] $ExpectedShippable, [switch] $Dry) {
    $args_ = @('-Preflight', $Fixture.preflight, '-ManualReview', $Fixture.review)
    if ($Dry) { $args_ += '-DryRun' }
    & pwsh -NoProfile -File $finalizer @args_ *> (Join-Path $Fixture.dir 'finalizer.log')
    if ($LASTEXITCODE -ne $ExpectedExit) { throw "$($Fixture.dir): finalizer exit $LASTEXITCODE, expected $ExpectedExit." }
    $file = Join-Path $Fixture.dir $(if ($Dry) { 'dry-run-verdict.json' } else { 'release-verdict.json' })
    $result = Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json
    if ($result.shippable -ne $ExpectedShippable -or $result.version -ne $version -or
        $result.verdict -ne $(if ($ExpectedExit -eq 0) { 'PASS' } else { 'FAIL' })) { throw "$($Fixture.dir): incorrect final verdict." }
}

try {
    $good = New-Fixture 'valid'
    Invoke-Fixture $good 0 $true
    $tampered = New-Fixture 'tampered'
    Add-Content -LiteralPath (Join-Path $tampered.dir "packages\tourist-phone-store-$version.apk") -Value 'changed after pre-flight'
    Invoke-Fixture $tampered 1 $false
    $badReview = New-Fixture 'wrong-review'
    $review = Get-Content -LiteralPath $badReview.review -Raw | ConvertFrom-Json
    $review.preflightSha256 = '0' * 64
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $badReview.review -Encoding utf8
    Invoke-Fixture $badReview 1 $false
    $changedEvidence = New-Fixture 'changed-evidence'
    Add-Content -LiteralPath (Join-Path $changedEvidence.dir 'manual-evidence.txt') -Value 'changed after review'
    Invoke-Fixture $changedEvidence 1 $false
    $red = New-Fixture 'red-gate'
    $build = Get-Content -LiteralPath $red.preflight -Raw | ConvertFrom-Json
    ($build.checks | Where-Object id -eq 'help').status = 'FAIL'
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $red.preflight -Encoding utf8
    $review = Get-Content -LiteralPath $red.review -Raw | ConvertFrom-Json
    $review.preflightSha256 = (Get-FileHash -LiteralPath $red.preflight -Algorithm SHA256).Hash.ToLowerInvariant()
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $red.review -Encoding utf8
    Invoke-Fixture $red 1 $false
    $family = New-Fixture 'red-family-gate'
    $build = Get-Content -LiteralPath $family.preflight -Raw | ConvertFrom-Json
    ($build.checks | Where-Object id -eq 'family-parity').status = 'FAIL'
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $family.preflight -Encoding utf8
    $review = Get-Content -LiteralPath $family.review -Raw | ConvertFrom-Json
    $review.preflightSha256 = (Get-FileHash -LiteralPath $family.preflight -Algorithm SHA256).Hash.ToLowerInvariant()
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $family.review -Encoding utf8
    Invoke-Fixture $family 1 $false
    $noDevice = New-Fixture 'missing-independence-review'
    $review = Get-Content -LiteralPath $noDevice.review -Raw | ConvertFrom-Json
    $review.checks = @($review.checks | Where-Object id -ne 'independence-beside')
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $noDevice.review -Encoding utf8
    Invoke-Fixture $noDevice 1 $false
    $newGate = New-Fixture 'new-open-gate'
    $build = Get-Content -LiteralPath $newGate.preflight -Raw | ConvertFrom-Json
    $build.checks += [pscustomobject]@{ id = 'new-required-gate'; status = 'OPEN'; detail = 'synthetic' }
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $newGate.preflight -Encoding utf8
    $review = Get-Content -LiteralPath $newGate.review -Raw | ConvertFrom-Json
    $review.preflightSha256 = (Get-FileHash -LiteralPath $newGate.preflight -Algorithm SHA256).Hash.ToLowerInvariant()
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $newGate.review -Encoding utf8
    Invoke-Fixture $newGate 1 $false
    $notice = New-Fixture 'notice-inventory'
    $build = Get-Content -LiteralPath $notice.preflight -Raw | ConvertFrom-Json
    ($build.checks | Where-Object id -eq 'notices').status = 'OPEN'
    $build | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $notice.preflight -Encoding utf8
    $review = Get-Content -LiteralPath $notice.review -Raw | ConvertFrom-Json
    $review.preflightSha256 = (Get-FileHash -LiteralPath $notice.preflight -Algorithm SHA256).Hash.ToLowerInvariant()
    $review.checks += [pscustomobject]@{ id = 'notices'; status = 'PASS'; evidence = 'synthetic inventory'; file = 'manual-evidence.txt'; sha256 = $review.checks[0].sha256 }
    $review | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $notice.review -Encoding utf8
    Invoke-Fixture $notice 0 $true
    $missing = New-Fixture 'missing-proof'
    $missingProof = Join-Path $missing.dir "update-proof-tourist-phone-store-$version.json"
    Remove-Item -LiteralPath $missingProof
    Invoke-Fixture $missing 1 $false
    $dry = New-Fixture 'dry-run' -Dry
    Invoke-Fixture $dry 0 $false -Dry
    Write-Output 'final-verdict-selftest: PASS (valid and inventoried cases; modified evidence, red or new open gate, missing proof and non-shippable dry run)'
    exit 0
} catch {
    Write-Error "final-verdict-selftest: FAIL - $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
