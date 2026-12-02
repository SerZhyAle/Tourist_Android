#requires -Version 7.0
<#
.SYNOPSIS
    Exercise tools/release/check-play-upload.ps1 (GOOGLE-PLAY 0.4 sections 4 and 8C) and the foreground-service type reader with
    synthetic facts and histories.
.NOTES
    Exit codes: 0 all cases pass, 1 a case fails, 2 the fixture could not run.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')

$checker = Join-Path $PSScriptRoot 'check-play-upload.ps1'
$dir = Join-Path ([IO.Path]::GetTempPath()) "tourist-play-upload-$PID"
$script:cases = 0

function New-Facts([hashtable] $Phone = @{}, [hashtable] $Wear = @{}) {
    $p = [ordered]@{ applicationId = 'com.sza.tourist'; formFactor = 'phone'; versionCode = 261115203; targetSdk = 36; minSdk = 26
        nativeCode = @(); requiredFeatures = @('android.hardware.faketouch'); fgsPermissions = @('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK'); fgsTypes = @('mediaPlayback') }
    $w = [ordered]@{ applicationId = 'com.sza.tourist'; formFactor = 'wear'; versionCode = 261115208; targetSdk = 36; minSdk = 28
        nativeCode = @(); requiredFeatures = @('android.hardware.type.watch'); fgsPermissions = @(); fgsTypes = @() }
    foreach ($k in $Phone.Keys) { $p[$k] = $Phone[$k] }
    foreach ($k in $Wear.Keys) { $w[$k] = $Wear[$k] }
    return [ordered]@{ version = '2.61.1152.035'; packages = [ordered]@{ 'phone-store' = $p; 'wear-store' = $w } }
}

function New-History([object[]] $Used = @(), [string[]] $Declared = @('mediaPlayback'), $Last = $null, [string] $ReadOn = '2026-11-15') {
    return [ordered]@{
        targetApiFloors = [ordered]@{ readOn = $ReadOn; source = 'https://developer.android.com/google/play/requirements/target-sdk'; phone = 36; wear = 35; watchface = 35 }
        apps = [ordered]@{ 'com.sza.tourist' = [ordered]@{ packages = @('phone-store', 'wear-store'); usedVersionCodes = $Used
            declaredFgsTypes = $Declared; declaredFgsReadOn = '2026-11-15'; lastRelease = $Last } }
    }
}

function Invoke-Case([string] $Name, $Facts, $History, [int] $ExpectExit, [string[]] $ExpectText = @()) {
    $script:cases++
    $f = Join-Path $dir "facts-$($script:cases).json"; $h = Join-Path $dir "history-$($script:cases).json"
    $Facts | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $f -Encoding utf8
    $History | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $h -Encoding utf8
    # In process: the checker's exit ends only the checker and sets $LASTEXITCODE (no child process per case).
    $out = & $checker -Facts $f -History $h -Today ([datetime]'2026-11-16') 2>&1
    $exit = $LASTEXITCODE
    $text = ($out | Out-String)
    if ($exit -ne $ExpectExit) { throw "$Name - expected exit $ExpectExit | actual $exit`n$text" }
    foreach ($t in $ExpectText) { if (-not $text.Contains($t)) { throw "$Name - output lacks '$t'`n$text" } }
}

try {
    New-Item -ItemType Directory -Force $dir | Out-Null

    # The type reader: decimal, hex and typed forms, a combined mask.
    $lines = @(
        '        A: http://schemas.android.com/apk/res/android:foregroundServiceType(0x01010599)=2',
        '        A: http://schemas.android.com/apk/res/android:foregroundServiceType(0x01010599)=(type 0x11)0x48',
        '        A: http://schemas.android.com/apk/res/android:name(0x01010003)="x.Service" (Raw: "x.Service")')
    $types = @(Get-FgsTypesFromXmlTree $lines)
    if (($types -join ',') -ne 'camera,location,mediaPlayback') { throw "FGS reader - expected camera,location,mediaPlayback | actual $($types -join ',')" }
    $script:cases++

    Invoke-Case 'first release, all declared' (New-Facts) (New-History) 0 @('PLAY-UPLOAD PASS', 'defines the baseline')
    Invoke-Case 'code used before' (New-Facts) (New-History -Used @(261115203)) 1 @('phone-store code 261115203 was used before')
    Invoke-Case 'code below the highest' (New-Facts) (New-History -Used @(261116001)) 1 @('is not above 261116001')
    Invoke-Case 'shared code in one app' (New-Facts -Wear @{ versionCode = 261115203 }) (New-History) 1 @('share code 261115203')
    Invoke-Case 'below the target floor' (New-Facts -Wear @{ targetSdk = 34 }) (New-History) 1 @('wear-store targets 34, floor 35')
    Invoke-Case 'stale floors' (New-Facts) (New-History -ReadOn '2026-09-01') 4 @('PLAY-UPLOAD OPEN', 're-read')
    Invoke-Case 'first bundle, undeclared type' (New-Facts) (New-History -Declared @()) 4 @('PLAY-UPLOAD OPEN', 'first bundle of com.sza.tourist', 'stop before API upload')

    $last = [ordered]@{ version = '2.61.1101.000'; packages = [ordered]@{
        'phone-store' = [ordered]@{ minSdk = 26; nativeCode = @(); requiredFeatures = @('android.hardware.faketouch'); fgsPermissions = @('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK'); fgsTypes = @('mediaPlayback') }
        'wear-store' = [ordered]@{ minSdk = 28; nativeCode = @(); requiredFeatures = @('android.hardware.type.watch'); fgsPermissions = @(); fgsTypes = @() } } }
    Invoke-Case 'update, unchanged' (New-Facts) (New-History -Used @(261101000, 261101006) -Last $last) 0 @('no new required feature')
    Invoke-Case 'update, undeclared type' (New-Facts) (New-History -Used @(261101000) -Declared @() -Last $last) 1 @('type mediaPlayback is not declared in App content')
    Invoke-Case 'update, new required feature' (New-Facts -Phone @{ requiredFeatures = @('android.hardware.faketouch', 'android.hardware.screen.portrait') }) `
        (New-History -Used @(261101000) -Last $last) 1 @('phone-store now requires android.hardware.screen.portrait')
    Invoke-Case 'update, higher minSdk' (New-Facts -Wear @{ minSdk = 30 }) (New-History -Used @(261101000) -Last $last) 1 @('wear-store minSdk 28 -> 30')
    Invoke-Case 'update, feature dropped widens' (New-Facts -Phone @{ requiredFeatures = @() }) (New-History -Used @(261101000) -Last $last) 0 @('PLAY-UPLOAD PASS')
    $newType = New-Facts -Wear @{ fgsTypes = @('health'); fgsPermissions = @('android.permission.FOREGROUND_SERVICE_HEALTH') }
    $delta = 'wear-store added types [health], permissions [android.permission.FOREGROUND_SERVICE_HEALTH]'
    Invoke-Case 'update, new type declared' $newType (New-History -Used @(261101000) -Declared @('mediaPlayback', 'health') -Last $last) 0 @('PLAY-UPLOAD PASS', $delta)
    Invoke-Case 'update, new type undeclared' $newType (New-History -Used @(261101000) -Last $last) 1 @('PLAY-UPLOAD FAIL', 'wear-store type health is not declared', 'stop before API upload', $delta)
    Invoke-Case 'unknown app' ([ordered]@{ version = 'x'; packages = [ordered]@{ face = [ordered]@{ applicationId = 'com.example'; formFactor = 'watchface'
        versionCode = 1; targetSdk = 36; minSdk = 36; nativeCode = @(); requiredFeatures = @(); fgsPermissions = @(); fgsTypes = @() } } }) (New-History) 1 @('com.example has no entry')

    Write-Output "play-upload-selftest: PASS ($($script:cases) cases: FGS mask reader; rules 6, 8, 9 and 22 on a first release and an update)"
    exit 0
} catch {
    Write-Error "play-upload-selftest: FAIL - $($_.Exception.Message)" -ErrorAction Continue
    exit 1
} finally {
    Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
}
