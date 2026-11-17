#requires -Version 7.0
<#
.SYNOPSIS
    Install an already built debug APK on one device or emulator (no launch).

.DESCRIPTION
    Reads the APK a Gradle debug build left under <module>/build/outputs/apk and runs `adb install -r`. It builds
    nothing: run the matching build first (a.ps1 d / nd / wd / wnd / wfd). The console shows the version and build time
    of the APK, and flags one older than 24 hours.

    Several devices attached is a refusal that lists them, never an install on each one: the owner's phone may be
    among them, and emulators belong to the sessions that started them. Name the device with -DeviceId.

.PARAMETER Module
    phone (default), wear or watchface.

.PARAMETER Variant
    store (default) or noLegal. Ignored by watchface.

.PARAMETER DeviceId
    The adb serial. Optional when exactly one device is attached.

.PARAMETER DryRun
    Resolve the APK and the device, print the install, run nothing.

.NOTES
    Exit codes: 0 installed (or a dry run that resolved both); 1 bad argument, APK not built, no device or several
    without -DeviceId, or adb refused.
#>
[CmdletBinding()]
param(
    [string] $Module = 'phone',
    [string] $Variant = 'store',
    [string] $DeviceId,
    [switch] $DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\release\_release.ps1')

function Stop-Install([string] $Message) {
    Write-Error "install-debug: $Message" -ErrorAction Continue
    exit 1
}

$moduleName = @('phone', 'wear', 'watchface') | Where-Object { $_ -ieq $Module } | Select-Object -First 1
if (-not $moduleName) { Stop-Install "unknown module '$Module' (phone, wear, watchface)" }
$variantName = @('store', 'noLegal') | Where-Object { $_ -ieq $Variant } | Select-Object -First 1
if (-not $variantName) { Stop-Install "unknown variant '$Variant' (store, noLegal)" }

$apkDir = if ($moduleName -eq 'watchface') { "$moduleName\build\outputs\apk\debug" } else { "$moduleName\build\outputs\apk\$variantName\debug" }
$apkName = if ($moduleName -eq 'watchface') { 'watchface-debug.apk' } else { "$moduleName-$variantName-debug.apk" }
$apk = Join-Path $script:RepoRoot "$apkDir\$apkName"
if (-not (Test-Path -LiteralPath $apk -PathType Leaf)) {
    $hint = if ($moduleName -eq 'watchface') { 'wfd' } else { ('d', 'nd', 'wd', 'wnd')[[int]($moduleName -eq 'wear') * 2 + [int]($variantName -eq 'noLegal')] }
    Stop-Install "$apkName is not built; run .\a.ps1 $hint first."
}
$apkItem = Get-Item -LiteralPath $apk
$version = 'v?'
try {
    $meta = Get-Content -LiteralPath (Join-Path $apkItem.DirectoryName 'output-metadata.json') -Raw | ConvertFrom-Json
    $version = 'v' + ($meta.elements | Where-Object { $_.outputFile -eq $apkName } | Select-Object -First 1).versionName
} catch { }

$adb = Get-Adb
if (-not (Test-Path -LiteralPath $adb)) { Stop-Install "adb not found at $adb" }
$attached = @(& $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split '\t')[0] })
if ($DeviceId) {
    if ($attached -notcontains $DeviceId) { Stop-Install "device '$DeviceId' is not attached (attached: $($attached -join ', '))" }
    $serial = $DeviceId
}
elseif ($attached.Count -eq 1) { $serial = $attached[0] }
elseif ($attached.Count -eq 0) { Stop-Install 'no device attached.' }
else { Stop-Install "several devices attached ($($attached -join ', ')); name one with -DeviceId <serial>." }

$stale = if (((Get-Date) - $apkItem.LastWriteTime).TotalHours -gt 24) { '  [STALE: older than 24 h, rebuild if this is not intended]' } else { '' }
Write-Host ("install-debug: {0}  {1}  built {2:yyyy-MM-dd HH:mm}  -> {3}{4}" -f $apkName, $version, $apkItem.LastWriteTime, $serial, $stale)
if ($DryRun) { Write-Host 'install-debug: dry run, nothing installed.'; exit 0 }

& $adb -s $serial install -r $apk
exit $LASTEXITCODE
