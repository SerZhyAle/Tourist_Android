#requires -Version 7.0
<#
.SYNOPSIS
    Copy built Tourist APKs to the Google Drive work folder (c:\GD\WORK\Tourist by default).

.DESCRIPTION
    A sideload build is handed to a person or a device through the Drive share. This script puts the APKs a
    Gradle build left in the working tree there, raw, so nobody copies them by hand.

    Three sources, one at a time:
      (default)        every APK under phone, wear and watchface build/outputs/apk: the debug and the release
                       builds of both variants and of the watch face. The copy gets a stable name that
                       overwrites the previous build instead of piling up, for example
                       Tourist_phone_store_debug.apk, Tourist_wear_noLegal_release_unsigned.apk,
                       Tourist_watchface_debug.apk. A release APK built without the keystore ends in
                       _unsigned: it is not installable, and the name says so.
      -Release <ver>   the APKs of a pre-flight, temp/release/<ver>/packages, under their own versioned names
                       (tourist-phone-store-<ver>.apk). AABs are never copied: nobody sideloads one.
      -Path <file,..>  the named files, under their own names.

    It builds nothing. Run the Gradle build first; the console shows the version and the build time of every APK
    so a stale output is visible, and warns when one is older than -MaxAgeHours.

    It never fails a build: when c:\GD\WORK is not on this machine the copy is reported and skipped (exit 0).
    A file that is already there with the same SHA-256 is left alone, so Drive does not upload it again.
    -WhatIf lists what would be copied and writes nothing.

.PARAMETER Path
    Files to copy, under their own names.

.PARAMETER Release
    A pre-flight version name, for example 2.61.0282.052.

.PARAMETER BuildType
    Default mode only: debug, release or all (default).

.PARAMETER Module
    Default mode only: phone, wear and/or watchface (default: all three).

.PARAMETER Variant
    Default mode only: store and/or noLegal (default: both). The watch face has no variants and is not filtered by it.

.PARAMETER Destination
    Target folder. Defaults to $env:TOURIST_APK_DEST, then c:\GD\WORK\Tourist. Its parent must exist; the folder
    itself is created.

.PARAMETER MaxAgeHours
    A source older than this is copied but flagged (default 24). A warning only.

.EXAMPLE
    pwsh -NoProfile -File tools/release/publish-apk.ps1
    pwsh -NoProfile -File tools/release/publish-apk.ps1 -BuildType debug -WhatIf
    pwsh -NoProfile -File tools/release/publish-apk.ps1 -Release 2.61.0282.052
    pwsh -NoProfile -File tools/release/publish-apk.ps1 -Path phone/build/outputs/apk/store/debug/phone-store-debug.apk

.NOTES
    Exit codes:
      0 - every file was copied or was already there, or the Drive folder is not on this machine (skipped)
      1 - nothing to copy, a named source is missing, or a copy failed
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]] $Path,
    [string] $Release,
    [ValidateSet('debug', 'release', 'all')] [string] $BuildType = 'all',
    [string[]] $Module = @('phone', 'wear', 'watchface'),
    [string[]] $Variant = @('store', 'noLegal'),
    [string] $Destination,
    [int] $MaxAgeHours = 24
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

if ($Path -and $Release) {
    Write-Error 'publish-apk: -Path and -Release are two sources; name one.' -ErrorAction Continue
    exit 1
}

# `pwsh -File` (and the a.ps1 launcher) hands a list over as one string, 'phone,wear' or 'phone wear': split it, and
# return each name in its canonical spelling.
function Expand-NameList([string[]] $Value, [string[]] $Allowed, [string] $What) {
    $out = @()
    foreach ($name in @($Value | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ })) {
        $canonical = $Allowed | Where-Object { $_ -ieq $name } | Select-Object -First 1
        if (-not $canonical) {
            Write-Error "publish-apk: unknown $What '$name' (one of: $($Allowed -join ', '))" -ErrorAction Continue
            exit 1
        }
        $out += $canonical
    }
    return $out
}
$Module = Expand-NameList $Module @('phone', 'wear', 'watchface') 'module'
$Variant = Expand-NameList $Variant @('store', 'noLegal') 'variant'

# --- what to copy: a list of @{ File; Name; Version } ---------------------------------------------
function Read-MetadataVersion([System.IO.FileInfo] $Apk) {
    $meta = Join-Path $Apk.DirectoryName 'output-metadata.json'
    if (-not (Test-Path -LiteralPath $meta)) { return $null }
    try {
        $element = (Get-Content -LiteralPath $meta -Raw | ConvertFrom-Json).elements |
            Where-Object { $_.outputFile -eq $Apk.Name } | Select-Object -First 1
        if ($element) { return [string] $element.versionName }
    } catch { }
    return $null
}

$items = @()
if ($Path) {
    $missing = @($Path | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($missing) {
        Write-Error "publish-apk: file not found: $($missing -join ', ')" -ErrorAction Continue
        exit 1
    }
    foreach ($p in $Path) {
        $file = Get-Item -LiteralPath $p
        $items += [pscustomobject]@{ File = $file; Name = $file.Name; Version = (Read-MetadataVersion $file) }
    }
}
elseif ($Release) {
    $dir = Join-Path $repoRoot "temp\release\$Release\packages"
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
        Write-Error "publish-apk: no pre-flight packages for $Release at $dir" -ErrorAction Continue
        exit 1
    }
    foreach ($file in Get-ChildItem -LiteralPath $dir -Filter '*.apk' -File | Sort-Object Name) {
        $items += [pscustomobject]@{ File = $file; Name = $file.Name; Version = $Release }
    }
}
else {
    foreach ($moduleName in 'phone', 'wear', 'watchface') {
        if ($Module -notcontains $moduleName) { continue }
        $root = Join-Path $repoRoot "$moduleName\build\outputs\apk"
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $root -Filter '*.apk' -File -Recurse | Sort-Object FullName) {
            $base = [IO.Path]::GetFileNameWithoutExtension($file.Name)
            $isDebug = $base -match '(^|-)debug($|-)'
            if ($BuildType -eq 'debug' -and -not $isDebug) { continue }
            if ($BuildType -eq 'release' -and $isDebug) { continue }
            # phone-store-debug, wear-noLegal-release-unsigned: the second segment is the variant; the face has none.
            if ($moduleName -ne 'watchface' -and ($Variant -notcontains ($base -split '-')[1])) { continue }
            $items += [pscustomobject]@{
                File = $file; Name = 'Tourist_' + ($base -replace '-', '_') + '.apk'; Version = (Read-MetadataVersion $file)
            }
        }
    }
}

if ($items.Count -eq 0) {
    Write-Error 'publish-apk: no APK found. Build first (gradlew --no-daemon :phone:assembleStoreDebug ..) or name -Path.' -ErrorAction Continue
    exit 1
}

# --- where to copy -------------------------------------------------------------------------------
if (-not $Destination) { $Destination = $env:TOURIST_APK_DEST }
if (-not $Destination) { $Destination = 'c:\GD\WORK\Tourist' }
$parent = Split-Path -Path $Destination -Parent
if ($parent -and -not (Test-Path -LiteralPath $parent -PathType Container)) {
    Write-Warning "publish-apk: $parent is not on this machine; $($items.Count) APK(s) not copied."
    exit 0
}

# --- copy ---------------------------------------------------------------------------------------
$failed = 0
$copied = 0
$same = 0
foreach ($item in $items) {
    $src = $item.File
    $target = Join-Path $Destination $item.Name
    $size = '{0,7:N2} MB' -f ($src.Length / 1MB)
    $built = $src.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
    $version = if ($item.Version) { "v$($item.Version)" } else { 'v?' }
    $note = ''
    if (((Get-Date) - $src.LastWriteTime).TotalHours -gt $MaxAgeHours) {
        $note = "  [STALE: older than $MaxAgeHours h, rebuild if this is not intended]"
    }
    try {
        if ((Test-Path -LiteralPath $target -PathType Leaf) -and (Get-Item -LiteralPath $target).Length -eq $src.Length -and
            (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $src.FullName -Algorithm SHA256).Hash) {
            Write-Host ("SAME  {0}  {1}  {2}  built {3}" -f $item.Name, $size, $version, $built)
            $same++
            continue
        }
        if ($PSCmdlet.ShouldProcess($target, "copy $($src.FullName)")) {
            New-Item -ItemType Directory -Force -Path $Destination | Out-Null
            Copy-Item -LiteralPath $src.FullName -Destination $target -Force
            Write-Host ("COPY  {0}  {1}  {2}  built {3}{4}" -f $item.Name, $size, $version, $built, $note) -ForegroundColor Green
            $copied++
        }
    }
    catch {
        Write-Error "publish-apk: $($item.Name): $_" -ErrorAction Continue
        $failed++
    }
}

Write-Host "publish-apk: $copied copied, $same unchanged, $failed failed -> $Destination"
if ($failed) { exit 1 }
exit 0
