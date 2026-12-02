#requires -Version 7.0
<#
.SYNOPSIS
    Takes the Google Play screenshots of the phone app, the watch app and the watch face from the real build on
    emulators (TOURST-0104, PRODUCT-IDENTITY rule 7): per listing locale, in the theme the listing shows.

.DESCRIPTION
    Host-side over adb, the same way tools/help/capture-help.ps1 takes the help pictures: the language is set per
    app (cmd locale), the theme with cmd uimode, the phone's status bar is pinned with the System UI demo mode, a
    screen is reached by an Activity intent and taps, and the image comes from screencap, stored at full size as
    PNG. What is taken is written in tools/store/play-shots.json; nothing is edited by hand afterwards. The site
    copies under site/assets/shots/ are refreshed from these files by tools/site/build-site.ps1.

    Writes:
      docs/play/screenshots/phone/<locale>/NN_*.png   (1080 x 1920; -PhoneSerial)
      docs/play/screenshots/wear/<locale>/NN_*.png    (454 x 454;  -WearSerial)
      docs/play/screenshots/watchface/NN_*.png        (454 x 454;  -WearSerial, locale-free)

    Demo content only: the dashboard's position is the synthetic fix of docs/help/src/capture.json; no account,
    path, name or key is on screen. The release build of the store variant must be installed on each target.
    Only emulators are accepted; the per-app language, night mode, demo status bar and the active watch face are
    put back at the end where the platform allows it.

    Exit codes (CHECK-VERDICT section 2): 0 captured, 1 a screen was not reached or a size is wrong, 2 could not run.

.EXAMPLE
    pwsh -NoProfile -File tools/store/capture-play-screenshots.ps1 -PhoneSerial emulator-5554 -WearSerial emulator-5556
#>
[CmdletBinding()]
param(
    [string]$PhoneSerial,
    [string]$WearSerial,
    [string[]]$Locales,
    [string[]]$Targets = @('phone', 'wear', 'watchface')
)

$ErrorActionPreference = 'Stop'
if ($Locales) { $Locales = @($Locales | ForEach-Object { $_ -split ',' }) }
$Targets = @($Targets | ForEach-Object { $_ -split ',' })
. (Join-Path $PSScriptRoot '..\help\lib.ps1')
Add-Type -AssemblyName System.Drawing

$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$adb = Join-Path $sdk 'platform-tools\adb.exe'
if (-not (Test-Path $adb)) { Write-Host "play-capture: COULD NOT VERIFY (no adb at $adb)"; exit 2 }

$needPhone = $Targets -contains 'phone'
$needWear = ($Targets -contains 'wear') -or ($Targets -contains 'watchface')
foreach ($pair in @(@($needPhone, $PhoneSerial, 'PhoneSerial'), @($needWear, $WearSerial, 'WearSerial'))) {
    if (-not $pair[0]) { continue }
    if ($pair[1] -notmatch '^emulator-\d+$') {
        Write-Host "play-capture: COULD NOT VERIFY (-$($pair[2]) must name an emulator; got '$($pair[1])')"
        exit 2
    }
}

$spec = Read-Json (Join-Path $PSScriptRoot 'play-shots.json')
$geo = (Read-Json (Join-Path $script:SrcRoot 'capture.json')).geo
$pkg = $spec.package
if (-not $Locales) { $Locales = Get-ShippedLocales }
$outRoot = Join-Path $script:RepoRoot 'docs\play\screenshots'

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('play-capture-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

$Serial = $null
. (Join-Path $PSScriptRoot '..\help\adb-lib.ps1')

function Save-Png([string]$Dest, [int[]]$Size) {
    Invoke-Adb shell screencap -p /sdcard/play-shot.png | Out-Null
    $png = Join-Path $tmp 'shot.png'
    Invoke-Adb pull /sdcard/play-shot.png $png | Out-Null
    $src = [System.Drawing.Image]::FromFile($png)
    try {
        if ($src.Width -ne $Size[0] -or $src.Height -ne $Size[1]) {
            throw "screen is $($src.Width)x$($src.Height), the listing needs $($Size[0])x$($Size[1]) (wrong emulator profile)"
        }
        $dir = Split-Path -Parent $Dest
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    } finally { $src.Dispose() }
    Copy-Item -LiteralPath $png -Destination $Dest -Force
}

function Get-MeanLuma([string]$Path) {
    $bmp = [System.Drawing.Bitmap]::FromFile($Path)
    try {
        $sum = 0.0; $n = 0
        foreach ($yy in 0..9) { foreach ($xx in 0..9) {
            $c = $bmp.GetPixel([int]($bmp.Width * ($xx + 0.5) / 10), [int]($bmp.Height * ($yy + 0.5) / 10))
            $sum += 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B; $n++ } }
        return $sum / $n
    } finally { $bmp.Dispose() }
}

function Get-TextNodes {
    # Compose draws the watch screens, so their nodes have text but no resource id: read every node of the window.
    for ($try = 0; $try -lt 10; $try++) {
        $r = Invoke-Adb shell uiautomator dump /sdcard/play-ui.xml
        if ($r -match 'dumped to') {
            $local = Join-Path $tmp 'ui.xml'
            Invoke-Adb pull /sdcard/play-ui.xml $local | Out-Null
            $xml = New-Object System.Xml.XmlDocument
            $xml.Load($local)
            $nodes = @()
            foreach ($n in $xml.SelectNodes('//node')) {
                if ($n.GetAttribute('bounds') -notmatch '\[(\d+),(\d+)\]\[(\d+),(\d+)\]') { continue }
                $nodes += [pscustomobject]@{ Text = $n.GetAttribute('text'); Desc = $n.GetAttribute('content-desc'); L = [int]$Matches[1]; T = [int]$Matches[2]; R = [int]$Matches[3]; B = [int]$Matches[4] }
            }
            return $nodes
        }
        Wait-Seconds 0.6
    }
    throw 'uiautomator could not dump the window in front'
}

function Invoke-WearSteps($Steps, $Strings) {
    # tapText: the target's own string in the current language, scrolled to on the round screen when asked.
    $rest = @()
    foreach ($step in @($Steps)) {
        if (-not (Get-Prop $step 'tapText')) { $rest += $step; continue }
        if ($rest.Count) { Invoke-Steps $rest $Strings; $rest = @() }
        $text = $Strings[$step.tapText]
        if (-not $text) { throw "no string '$($step.tapText)' in the wear table" }
        $node = $null
        for ($attempt = 0; $attempt -lt 8; $attempt++) {
            $node = Get-TextNodes | Where-Object { ($_.Text -eq $text -or $_.Desc -eq $text) -and $_.R -gt $_.L } | Select-Object -First 1
            if ($null -ne $node -or -not (Get-Prop $step 'scroll' $false)) { break }
            Invoke-Adb shell input swipe 227 360 227 120 300 | Out-Null
            Wait-Seconds 0.6
        }
        if ($null -eq $node) { throw "step target '$text' not found on the watch" }
        Invoke-Tap $node
        Wait-Seconds 0.8
    }
    if ($rest.Count) { Invoke-Steps $rest $Strings }
}

function Enter-Target([string]$TargetSerial) {
    $script:Serial = $TargetSerial
    if ((Invoke-Adb shell getprop ro.debuggable).Trim() -ne '1') { throw "$TargetSerial is not a debuggable image; adb root is not possible" }
    Invoke-Adb root | Out-Null
    & $adb -s $TargetSerial wait-for-device | Out-Null
    Start-Sleep -Seconds 2
    $script:NightBefore = ((Invoke-Adb shell cmd uimode night) -replace 'Night mode:', '').Trim()
}

function Exit-Target {
    Invoke-Adb shell am force-stop $pkg | Out-Null
    Invoke-Adb shell cmd locale set-app-locales $pkg --locales '' | Out-Null
    Invoke-Adb shell cmd uimode night $(if ($script:NightBefore -match 'yes') { 'yes' } elseif ($script:NightBefore -match 'auto') { 'auto' } else { 'no' }) | Out-Null
    Invoke-Adb shell am broadcast -a com.android.systemui.demo -e command exit | Out-Null
    Invoke-Adb unroot | Out-Null
}

function Get-Version {
    $v = ((Invoke-Adb shell dumpsys package $pkg) | Select-String -Pattern 'versionName=(\S+)' | Select-Object -First 1)
    if (-not $v) { throw "$pkg is not installed on $script:Serial" }
    return $v.Matches[0].Groups[1].Value
}

function Invoke-AppShots([string]$Target, $Section) {
    Invoke-Adb shell cmd uimode night $(if ($spec.theme -eq 'dark') { 'yes' } else { 'no' }) | Out-Null
    $version = Get-Version
    Write-Host "play-capture: $Target on $script:Serial, $pkg $version, theme $($spec.theme)"
    foreach ($locale in $Locales) {
        $strings = if ($Target -eq 'wear') { Read-WearStrings $locale } else { Read-Strings $locale }
        foreach ($shot in $Section.shots) {
            Write-Host "== $Target / $locale / $($shot.file)"
            try {
                Invoke-Adb shell am force-stop $pkg | Out-Null
                Invoke-Adb shell pm clear $pkg | Out-Null
                Grant-All
                Invoke-Adb shell cmd locale set-app-locales $pkg --locales $locale | Out-Null
                if (Get-Prop $shot 'seed') { Seed-Prefs $shot.seed }
                $script:DumpMode = 'hierarchy'
                if (Get-Prop $shot 'geo' $false) { Invoke-Adb emu geo fix $geo.lon $geo.lat | Out-Null }
                Invoke-Adb shell am start -W -n "$pkg/$($shot.start)" | Out-Null
                Wait-Seconds ([double](Get-Prop $shot 'settle' 3))
                if (Get-Prop $shot 'steps') {
                    if ($Target -eq 'wear') { Invoke-WearSteps $shot.steps $strings } else { Invoke-Steps $shot.steps $strings }
                }
                Assert-Screen $shot.expect
                Wait-Seconds 1
                $dest = Join-Path $outRoot "$Target\$locale\$($shot.file)"
                Save-Png $dest $Section.size
                if (Get-Prop $shot 'avoidWhite' $false) {
                    for ($k = 0; $k -lt 8 -and (Get-MeanLuma (Join-Path $tmp 'shot.png')) -gt 200; $k++) {
                        Wait-Seconds 0.35
                        Save-Png $dest $Section.size
                    }
                }
            } catch {
                Add-Failure "$Target/$locale/$($shot.file) : $($_.Exception.Message)"
            }
        }
    }
}

function Invoke-FaceShots($Section) {
    # The face is set active through the Wear debug surface and put into ambient by the sleep key, then woken.
    $face = $spec.watchfacePackage
    if (-not ((Invoke-Adb shell pm list packages $face) -match [regex]::Escape("package:$face"))) { throw "$face is not installed on $script:Serial" }
    Invoke-Adb shell cmd uimode night no | Out-Null
    Invoke-Adb shell am broadcast -a com.google.android.wearable.app.DEBUG_SURFACE --es operation set-watchface --es watchFaceId $face | Out-Null
    Wait-Seconds 3
    foreach ($shot in $Section.shots) {
        Write-Host "== watchface / $($shot.file)"
        try {
            Invoke-Adb shell input keyevent KEYCODE_WAKEUP | Out-Null
            Invoke-Adb shell input keyevent KEYCODE_HOME | Out-Null
            Wait-Seconds 2
            if ($shot.ambient) {
                Invoke-Adb shell input keyevent KEYCODE_SLEEP | Out-Null
                Wait-Seconds 3
            }
            Save-Png (Join-Path $outRoot "watchface\$($shot.file)") $Section.size
        } catch {
            Add-Failure "watchface/$($shot.file) : $($_.Exception.Message)"
        } finally {
            Invoke-Adb shell input keyevent KEYCODE_WAKEUP | Out-Null
        }
    }
}

try {
    if ($needPhone) {
        Enter-Target $PhoneSerial
        try {
            Invoke-Adb shell settings put global sysui_demo_allowed 1 | Out-Null
            foreach ($demo in @(
                    @('enter'),
                    @('clock', '-e', 'hhmm', '1000'),
                    @('battery', '-e', 'level', '100', '-e', 'plugged', 'false'),
                    @('network', '-e', 'wifi', 'show', '-e', 'level', '4'),
                    @('network', '-e', 'mobile', 'hide'),
                    @('notifications', '-e', 'visible', 'false'))) {
                $bargs = @('shell', 'am', 'broadcast', '-a', 'com.android.systemui.demo', '-e', 'command') + $demo
                Invoke-Adb @bargs | Out-Null
            }
            Grant-All
            Invoke-AppShots 'phone' $spec.phone
        } catch { Add-Failure "phone : $($_.Exception.Message)" } finally { Exit-Target }
    }
    if ($needWear) {
        Enter-Target $WearSerial
        try {
            if ($Targets -contains 'wear') { Grant-All; Invoke-AppShots 'wear' $spec.wear }
            if ($Targets -contains 'watchface') { Invoke-FaceShots $spec.watchface }
        } catch { Add-Failure "wear : $($_.Exception.Message)" } finally { Exit-Target }
    }
} finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

if ($script:Failures.Count -gt 0) {
    Write-Host "play-capture: FAIL ($($script:Failures.Count) problem(s))"
    exit 1
}
Write-Host "play-capture: PASS ($($Targets -join ', '); $($Locales.Count) locale(s)); next: tools/site/build-site.ps1, tools/identity/build-identity.ps1"
exit 0
