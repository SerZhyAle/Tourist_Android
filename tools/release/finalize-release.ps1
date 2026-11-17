#requires -Version 7.0
<#
.SYNOPSIS
    Combine a build verdict, package update proofs and version-bound manual reviews into a release verdict.
.DESCRIPTION
    The script only writes release-verdict.json beside the pre-flight. It never tags, uploads or publishes.
    -DryRun permits external preconditions to remain OPEN and can never produce a shippable verdict.
.NOTES
    Exit codes: 0 PASS, 1 FAIL, 2 invalid input or the verdict could not be written.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Preflight,
    [Parameter(Mandatory)][string] $ManualReview,
    [switch] $DryRun,
    [switch] $ExcludeWatchFace
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot '_release.ps1')

function Field($Object, [string] $Name) {
    if ($null -eq $Object -or -not $Object.PSObject.Properties[$Name]) { return $null }
    return $Object.PSObject.Properties[$Name].Value
}

$checks = [System.Collections.Generic.List[object]]::new()
function Add-FinalCheck([string] $Id, [string] $Status, [string] $Detail) {
    $checks.Add([pscustomobject]@{ id = $Id; status = $Status; detail = $Detail })
    Write-Output ("  {0,-5} {1,-24} {2}" -f $Status, $Id, $Detail)
}

try {
    if ($DryRun -and $ExcludeWatchFace) { throw 'The dry run must include the watch face.' }
    $Preflight = (Resolve-Path -LiteralPath $Preflight).Path
    $dir = Split-Path -Parent $Preflight
    $output = Join-Path $dir $(if ($DryRun) { 'dry-run-verdict.json' } else { 'release-verdict.json' })
    if (Test-Path -LiteralPath $output) { throw "A final verdict already exists at $output." }
    $build = Get-Content -LiteralPath $Preflight -Raw -Encoding utf8 | ConvertFrom-Json
    $version = [string](Field $build 'version')
    if (-not (ConvertFrom-VersionName $version)) { throw 'The pre-flight has no valid version name.' }
    $preflightHash = (Get-FileHash -LiteralPath $Preflight -Algorithm SHA256).Hash.ToLowerInvariant()
    $source = [string](Field $build 'source')
    $buildChecks = @(Field $build 'checks')
    $artifacts = @(Field $build 'artifacts')
    $review = $null
    try { $review = Get-Content -LiteralPath $ManualReview -Raw -Encoding utf8 | ConvertFrom-Json }
    catch { Add-FinalCheck 'manual-review' 'FAIL' 'Manual review is missing or unreadable.' }
    if ($review) {
        $validReview = (Field $review 'version') -eq $version -and (Field $review 'preflightSha256') -eq $preflightHash -and
            -not [string]::IsNullOrWhiteSpace([string](Field $review 'reviewer'))
        Add-FinalCheck 'manual-review' $(if ($validReview) { 'PASS' } else { 'FAIL' }) `
            $(if ($validReview) { 'review names this version and the exact pre-flight hash' } else { 'reviewer, version or pre-flight hash is missing or mismatched' })
        if (-not $validReview) { $review = $null }
    }

    function Check-Review([string] $Id) {
        $rows = @(if ($review) { (Field $review 'checks') | Where-Object { (Field $_ 'id') -eq $Id } })
        $valid = $rows.Count -eq 1 -and (Field $rows[0] 'status') -eq 'PASS' -and
            -not [string]::IsNullOrWhiteSpace([string](Field $rows[0] 'evidence'))
        if ($valid) {
            $file = [string](Field $rows[0] 'file')
            $hash = [string](Field $rows[0] 'sha256')
            if (-not $file -or [IO.Path]::IsPathRooted($file) -or $hash -notmatch '^[0-9a-f]{64}$') { $valid = $false }
            else {
                $path = [IO.Path]::GetFullPath((Join-Path $dir $file))
                $prefix = [IO.Path]::GetFullPath($dir).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
                $valid = $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
                    (Test-Path -LiteralPath $path -PathType Leaf) -and
                    (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -eq $hash
            }
        }
        Add-FinalCheck "review-$Id" $(if ($valid) { 'PASS' } else { 'FAIL' }) `
            $(if ($valid) { [string](Field $rows[0] 'evidence') } else { 'review or its evidence file is missing, invalid or mismatched' })
    }

    Add-FinalCheck 'build-verdict' $(if ((Field $build 'verdict') -eq 'PASS') { 'PASS' } else { 'FAIL' }) `
        "pre-flight verdict: $(Field $build 'verdict')"
    if (@($buildChecks | Where-Object { (Field $_ 'status') -eq 'FAIL' }).Count) {
        Add-FinalCheck 'build-failures' 'FAIL' 'the pre-flight contains a failed check'
    }
    $sourceOk = $source -match '^commit [0-9a-fA-F]{40}$'
    Add-FinalCheck 'commit-source' $(if ($sourceOk) { 'PASS' } elseif ($DryRun -and $source -match '^working-tree snapshot on ') { 'OPEN' } else { 'FAIL' }) $source

    $requiredChecks = @('source', 'drift', 'help', 'ui-source', 'strings', 'docs', 'site', 'promotion', 'docs-selftest',
        'ledger-selftest', 'strings-selftest', 'release-selftest', 'update-selftest', 'finalizer-selftest', 'family-selftest', 'parity-selftest', 'promotion-selftest',
        'family-drift', 'family-new-source', 'family-parity', 'family-contracts', 'family-help-docs', 'family-independence', 'family-gate',
        'plan', 'leaks', 'keys',
        'build-logic', 'build', 'packages', 'apk-metadata', 'ids', 'signatures', 'version', 'bundle-metadata', 'families',
        'contracts', 'reach', 'notices', 'notices-review', 'privacy-page', 'privacy', 'distribution-reach', 'channels')
    $manualIds = @('privacy', 'distribution-reach', 'notices', 'notices-review')
    $dryOpenIds = @('source', 'keys', 'families', 'contracts', 'privacy-page', 'channels')
    foreach ($check in $buildChecks) {
        $id = [string](Field $check 'id')
        $status = [string](Field $check 'status')
        if ($id -notin $requiredChecks -and $status -ne 'PASS') {
            Add-FinalCheck "build-extra-$id" 'FAIL' "unrecognized pre-flight check has status $status"
        }
    }
    foreach ($id in $requiredChecks) {
        $rows = @($buildChecks | Where-Object { (Field $_ 'id') -eq $id })
        if ($rows.Count -ne 1) { Add-FinalCheck "build-$id" 'FAIL' 'missing or duplicated pre-flight check'; continue }
        $status = [string](Field $rows[0] 'status')
        if ($status -eq 'PASS' -or ($id -eq 'plan' -and $status -eq 'WARN')) {
            Add-FinalCheck "build-$id" $status ([string](Field $rows[0] 'detail'))
        } elseif ($status -eq 'OPEN' -and $id -in $manualIds) {
            Check-Review $id
        } elseif ($status -eq 'OPEN' -and $DryRun -and $id -in $dryOpenIds) {
            Add-FinalCheck "build-$id" 'OPEN' ([string](Field $rows[0] 'detail'))
        } else {
            Add-FinalCheck "build-$id" 'FAIL' "pre-flight status $status"
        }
    }
    # The device half of the independence proof (S0053, tools/release/README.md): the kit installed and walked with
    # FastMediaSorter absent, and installed beside it with no clash.
    foreach ($reviewId in 'help-walk', 'ui-matrix', 'independence-absent', 'independence-beside') { Check-Review $reviewId }

    $expected = @(
        @{ key = 'phone-store'; kind = 'apk' }, @{ key = 'phone-store'; kind = 'aab' },
        @{ key = 'phone-noLegal'; kind = 'apk' }, @{ key = 'wear-store'; kind = 'apk' },
        @{ key = 'wear-store'; kind = 'aab' }, @{ key = 'wear-noLegal'; kind = 'apk' },
        @{ key = 'watchface'; kind = 'apk' }, @{ key = 'watchface'; kind = 'aab' })
    $apkByKey = @{}
    foreach ($item in $expected) {
        $matches = @($artifacts | Where-Object { (Field $_ 'key') -eq $item.key -and (Field $_ 'kind') -eq $item.kind })
        $id = "$($item.key).$($item.kind)"
        if ($matches.Count -ne 1) { Add-FinalCheck "artifact-$id" 'FAIL' 'missing or duplicated artifact record'; continue }
        $record = $matches[0]
        $name = [string](Field $record 'file')
        $hash = [string](Field $record 'sha256')
        if (-not $name -or [IO.Path]::GetFileName($name) -ne $name -or $hash -notmatch '^[0-9a-f]{64}$') {
            Add-FinalCheck "artifact-$id" 'FAIL' 'invalid artifact name or hash'; continue
        }
        $path = Join-Path (Join-Path $dir 'packages') $name
        $valid = (Test-Path -LiteralPath $path -PathType Leaf) -and
            (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -eq $hash
        Add-FinalCheck "artifact-$id" $(if ($valid) { 'PASS' } else { 'FAIL' }) `
            $(if ($valid) { 'file matches the pre-flight hash' } else { 'file missing or hash differs from the pre-flight' })
        if ($valid -and $item.kind -eq 'apk') { $apkByKey[$item.key] = $record }
    }

    $shippingApks = @('phone-store', 'phone-noLegal', 'wear-store', 'wear-noLegal')
    if (-not $ExcludeWatchFace) { $shippingApks += 'watchface' }
    foreach ($key in $shippingApks) {
        if (-not $apkByKey.ContainsKey($key)) { Add-FinalCheck "update-$key" 'FAIL' 'candidate APK is unavailable'; continue }
        $record = $apkByKey[$key]
        $name = [string](Field $record 'file')
        $proofPath = Join-Path $dir ("update-proof-{0}.json" -f [IO.Path]::GetFileNameWithoutExtension($name))
        $proof = $null
        try { $proof = Get-Content -LiteralPath $proofPath -Raw -Encoding utf8 | ConvertFrom-Json } catch { }
        $candidate = Field $proof 'candidate'
        $prior = Field $proof 'prior'
        $before = Field $proof 'before'
        $after = Field $proof 'after'
        $steps = @(Field $proof 'steps')
        $expectedId = if ($key -eq 'watchface') { $script:WatchFaceId } else { $script:PhoneWatchId }
        $proofOk = $proof -and (Field $proof 'verdict') -eq 'PASS' -and (Field $proof 'package') -eq $expectedId -and
            (Field $candidate 'file') -eq $name -and (Field $candidate 'sha256') -eq (Field $record 'sha256') -and
            (Field $candidate 'versionName') -eq $version -and (Field $candidate 'versionCode') -gt (Field $prior 'versionCode') -and
            ([string](Field $prior 'sha256')) -match '^[0-9a-f]{64}$' -and
            (Field $before 'versionCode') -eq (Field $prior 'versionCode') -and
            (Field $after 'versionCode') -eq (Field $candidate 'versionCode') -and
            -not [string]::IsNullOrWhiteSpace([string](Field $before 'firstInstallTime')) -and
            (Field $before 'firstInstallTime') -eq (Field $after 'firstInstallTime') -and
            @($steps | Where-Object { (Field $_ 'status') -eq 'FAIL' }).Count -eq 0
        $requiredSteps = @('identity', 'order', 'device-clear', 'prior', 'update', 'version', 'same-install', 'artifacts')
        if ($key -ne 'watchface') { $requiredSteps += @('prior-run', 'candidate-run') }
        foreach ($stepId in $requiredSteps) {
            $stepRows = @($steps | Where-Object { (Field $_ 'id') -eq $stepId })
            if ($stepRows.Count -ne 1 -or (Field $stepRows[0] 'status') -ne 'PASS') { $proofOk = $false }
        }
        Add-FinalCheck "update-$key" $(if ($proofOk) { 'PASS' } else { 'FAIL' }) `
            $(if ($proofOk) { 'prior install updated to this exact candidate APK' } else { 'update proof is missing, failed or belongs to another artifact' })
        $dataRows = @($steps | Where-Object { (Field $_ 'id') -eq 'data' })
        if ($dataRows.Count -ne 1) { Add-FinalCheck "data-$key" 'FAIL' 'data preservation result missing or duplicated' }
        elseif ((Field $dataRows[0] 'status') -eq 'PASS') { Add-FinalCheck "data-$key" 'PASS' 'prior data files kept their hashes after update' }
        elseif ((Field $dataRows[0] 'status') -eq 'SKIP' -and $key -eq 'watchface' -and
                (Field $dataRows[0] 'detail') -eq 'no prior data files to compare for this package') {
            Add-FinalCheck "data-$key" 'PASS' 'launcherless watch face had no prior files to compare'
        } elseif ((Field $dataRows[0] 'status') -eq 'SKIP') { Check-Review "data-$key" }
        else { Add-FinalCheck "data-$key" 'FAIL' 'the update data check failed' }
    }

    $failed = @($checks | Where-Object status -eq 'FAIL')
    $open = @($checks | Where-Object status -eq 'OPEN')
    if (-not $DryRun -and $open.Count) { Add-FinalCheck 'open-checks' 'FAIL' "$($open.Count) checks remain OPEN"; $failed = @($checks | Where-Object status -eq 'FAIL') }
    $verdict = if ($failed.Count) { 'FAIL' } else { 'PASS' }
    $result = [ordered]@{
        verdict = $verdict; shippable = ($verdict -eq 'PASS' -and -not $DryRun -and $open.Count -eq 0)
        dryRun = [bool]$DryRun; version = $version; source = $source; preflightSha256 = $preflightHash
        reviewer = if ($review) { Field $review 'reviewer' } else { $null }
        packages = $shippingApks; judgedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'); checks = $checks
    }
    $result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $output -Encoding utf8
    Write-Output "RELEASE VERDICT: $verdict for $version (shippable: $($result.shippable)) -> $output"
    exit $(if ($verdict -eq 'PASS') { 0 } else { 1 })
} catch {
    Write-Error "finalize-release could not run: $($_.Exception.Message)" -ErrorAction Continue
    exit 2
}
