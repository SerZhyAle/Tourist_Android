#requires -Version 7.0
<#
.SYNOPSIS
    Exercise the release reach comparison with synthetic prior and candidate packages.
.NOTES
    Exit codes: 0 all cases pass, 1 a case fails, 2 the fixture could not run.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')

try {
    $instant = '2609262322'
    if ((ConvertTo-VersionName $instant) -ne '2.60.9262.322' -or
        (ConvertFrom-VersionName '2.60.9262.322') -ne $instant -or
        (Get-ExpectedVersionCode 'phone' $instant) -ne 260926232 -or
        (Get-ExpectedVersionCode 'wear' $instant) -ne 260926237 -or
        (Get-ExpectedVersionCode 'watchface' $instant) -ne 260926232) {
        throw 'The contract example did not render the expected name and family codes.'
    }
    $baseline = '{"phone":{"minSdk":26,"nativeCode":["arm64-v8a","x86_64"],"requiredFeatures":["android.hardware.touchscreen"]},"wear":{"minSdk":28,"nativeCode":[],"requiredFeatures":[]}}' | ConvertFrom-Json
    $candidate = [ordered]@{
        phone = [ordered]@{ minSdk = 26; nativeCode = @('arm64-v8a', 'x86_64'); requiredFeatures = @('android.hardware.touchscreen') }
        wear = [ordered]@{ minSdk = 28; nativeCode = @(); requiredFeatures = @() }
    }
    if (@(Get-ReachShrinks $baseline $candidate).Count -ne 0) { throw 'Unchanged reach was rejected.' }

    $candidate.phone.minSdk = 27
    $candidate.phone.nativeCode = @('arm64-v8a')
    $candidate.phone.requiredFeatures += 'android.hardware.camera'
    $candidate.wear.nativeCode = @('arm64-v8a')
    $findings = @(Get-ReachShrinks $baseline $candidate)
    foreach ($expected in @('phone minSdk 26 -> 27', 'phone drops ABI x86_64',
            'phone now requires android.hardware.camera', 'wear ABIs any -> arm64-v8a')) {
        if ($expected -notin $findings) { throw "Reach shrink was missed: $expected" }
    }
    $candidate.Remove('wear')
    if ('wear is gone' -notin @(Get-ReachShrinks $baseline $candidate)) { throw 'A missing package was missed.' }

    $candidate.phone.minSdk = 25
    $candidate.phone.nativeCode = @()
    $candidate.phone.requiredFeatures = @()
    $candidate.wear = [ordered]@{ minSdk = 28; nativeCode = @(); requiredFeatures = @() }
    if (@(Get-ReachShrinks $baseline $candidate).Count -ne 0) { throw 'Expanded reach was rejected.' }
    Write-Output 'release-selftest: PASS (contract version example; unchanged and expanded reach; minSdk, ABI, feature and package shrink rejected)'
    exit 0
} catch {
    Write-Error "release-selftest: FAIL - $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
