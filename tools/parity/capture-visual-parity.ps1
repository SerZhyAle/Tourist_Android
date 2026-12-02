#requires -Version 7.0
<#
.SYNOPSIS
    Captures side-by-side visual parity screenshots of FastMediaSorter (FMS_A) vs Tourist on phone and watch emulators.

.DESCRIPTION
    TOURST-0119: automates installing (or reusing) FMS_A and Tourist debug APKs on leased Android phone and
    Wear OS emulators, drives each kit screen to the same state across light/dark themes and phone
    portrait/landscape + watch round form factors, writes paired PNGs under <OutDir>/png/, writes
    <OutDir>/manifest.json, and generates a side-by-side HTML comparison page at <OutDir>/index.html.

    FMS_A is strictly read-only: this script discovers existing APKs under FMS_A build outputs or DOWNLOADS
    and never builds FMS_A. When an FMS_A APK is missing on disk, it reports which build is needed and exits 2.

    Device runs require emulator serials (emulator-NNNN) and claim device leases via device-lease.ps1
    before touching the target, releasing all claimed leases in finally.

    Exit codes:
      0 - PASS (captures and comparison page written, or -List / -CheckApks / -RenderOnly succeeded)
      1 - FAIL (one or more screen captures failed on device)
      2 - COULD NOT VERIFY (invalid arguments, missing APKs, missing adb/emulator, lease busy, or non-debuggable image)

.PARAMETER PhoneSerial
    ADB serial of a running phone emulator (emulator-NNNN).

.PARAMETER WearSerial
    ADB serial of a running Wear OS emulator (emulator-NNNN).

.PARAMETER Screens
    Optional screen ids to capture (defaults to all 24 screens in visual-parity-screens.json).

.PARAMETER Themes
    Themes to capture: light, dark (default both).

.PARAMETER Orientations
    Phone orientations to capture: portrait, landscape (default both).

.PARAMETER Locale
    Per-app locale tag (default 'en').

.PARAMETER OutDir
    Output directory (default temp/visual-parity).

.PARAMETER FmsRoot
    Path to FastMediaSorter_mob_v2 (default $env:TOURIST_FMS_ROOT or P:\ANDROID\FastMediaSorter_mob_v2).

.PARAMETER FmsPhoneApk
    Explicit path to FMS_A phone APK (overrides discovery).

.PARAMETER FmsWearApk
    Explicit path to FMS_A wear APK (overrides discovery).

.PARAMETER FmsWatchFaceApk
    Explicit path to FMS_A watch face APK (overrides discovery).

.PARAMETER TouristPhoneApk
    Explicit path to Tourist phone APK (overrides discovery).

.PARAMETER TouristWearApk
    Explicit path to Tourist wear APK (overrides discovery).

.PARAMETER TouristWatchFaceApk
    Explicit path to Tourist watch face APK (overrides discovery).

.PARAMETER SkipInstall
    Do not install APKs; assume both apps are already installed on the target emulators.

.PARAMETER SkipLease
    Do not call device-lease.ps1 (for callers that already hold the lease externally).

.PARAMETER LeaseScript
    Optional explicit path to device-lease.ps1.

.PARAMETER List
    Print the configured screen matrix and exit 0 (no adb required).

.PARAMETER CheckApks
    Discover FMS_A and Tourist APKs on disk without adb and exit 0 if all required APKs are found, else 2.

.PARAMETER RenderOnly
    Regenerate <OutDir>/index.html and <OutDir>/manifest.json from existing PNGs in <OutDir>/png/ without adb.

.EXAMPLE
    pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -List

.EXAMPLE
    pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -CheckApks

.EXAMPLE
    pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -PhoneSerial emulator-5554 -WearSerial emulator-5556
#>
[CmdletBinding()]
param(
    [string]$PhoneSerial,
    [string]$WearSerial,
    [string[]]$Screens,
    [string[]]$Themes = @('light', 'dark'),
    [string[]]$Orientations = @('portrait', 'landscape'),
    [string]$Locale = 'en',
    [string]$OutDir,
    [string]$FmsRoot,
    [string]$FmsPhoneApk,
    [string]$FmsWearApk,
    [string]$FmsWatchFaceApk,
    [string]$TouristPhoneApk,
    [string]$TouristWearApk,
    [string]$TouristWatchFaceApk,
    [switch]$SkipInstall,
    [switch]$SkipLease,
    [string]$LeaseScript,
    [switch]$List,
    [switch]$CheckApks,
    [switch]$RenderOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ($Screens) { $Screens = @($Screens | ForEach-Object { $_ -split ',' } | Where-Object { $_ }) }
$Themes = @($Themes | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Orientations = @($Orientations | ForEach-Object { $_ -split ',' } | Where-Object { $_ })

foreach ($t in $Themes) {
    if ($t -notin @('light', 'dark')) {
        Write-Host "visual-parity: COULD NOT VERIFY (invalid theme '$t'; expected light or dark)"
        exit 2
    }
}
foreach ($o in $Orientations) {
    if ($o -notin @('portrait', 'landscape')) {
        Write-Host "visual-parity: COULD NOT VERIFY (invalid orientation '$o'; expected portrait or landscape)"
        exit 2
    }
}

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:SpecFile = Join-Path $PSScriptRoot 'visual-parity-screens.json'
if (-not $OutDir) { $OutDir = Join-Path $script:RepoRoot 'temp\visual-parity' }
if (-not $FmsRoot) {
    $FmsRoot = if ($env:TOURIST_FMS_ROOT) { $env:TOURIST_FMS_ROOT } else { 'P:\ANDROID\FastMediaSorter_mob_v2' }
}

$script:Sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$script:Adb = Join-Path $script:Sdk 'platform-tools\adb.exe'

function Get-Prop {
    param($Object, [string]$Name, $Default = $null)
    if ($null -eq $Object) { return $Default }
    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($Name) -and $null -ne $Object[$Name]) { return $Object[$Name] }
        return $Default
    }
    $p = $Object.PSObject.Properties[$Name]
    if ($null -eq $p -or $null -eq $p.Value) { return $Default }
    return $p.Value
}

function Write-Utf8Lf {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $normal = ($Text -replace "`r`n", "`n").TrimEnd("`n") + "`n"
    [System.IO.File]::WriteAllText($Path, $normal, [System.Text.UTF8Encoding]::new($false))
}

if (-not (Test-Path -LiteralPath $script:SpecFile -PathType Leaf)) {
    Write-Host "visual-parity: COULD NOT VERIFY (missing screen matrix at $script:SpecFile)"
    exit 2
}
$spec = Get-Content -LiteralPath $script:SpecFile -Raw -Encoding utf8 | ConvertFrom-Json
$allScreens = @($spec.screens)
if ($Screens -and $Screens.Count -gt 0) {
    $selected = @($allScreens | Where-Object { $Screens -contains $_.id })
    $knownIds = @($allScreens | ForEach-Object { $_.id })
    foreach ($req in $Screens) {
        if ($req -notin $knownIds) {
            Write-Host "visual-parity: COULD NOT VERIFY (unknown screen id '$req'; run -List for known ids)"
            exit 2
        }
    }
    $allScreens = $selected
}

if ($List) {
    Write-Host "visual-parity: $($allScreens.Count) screen(s) configured"
    foreach ($s in $allScreens) {
        $ff = (@($s.formFactors) -join ',')
        $only = if (Get-Prop $s 'touristOnly' $false) { ' [tourist-only]' } else { '' }
        Write-Host ("  {0,-32} {1,-10} [{2}]{3} - {4}" -f $s.id, $s.target, $ff, $only, $s.title)
    }
    exit 0
}

function Get-Aapt2Path {
    $bt = Join-Path $script:Sdk 'build-tools'
    if (-not (Test-Path -LiteralPath $bt -PathType Container)) { return $null }
    $cand = Get-ChildItem -LiteralPath $bt -Directory | Sort-Object Name -Descending | ForEach-Object {
        $p = Join-Path $_.FullName 'aapt2.exe'
        if (Test-Path -LiteralPath $p -PathType Leaf) { $p }
    } | Select-Object -First 1
    return $cand
}

function Get-ApkInfo {
    param([Parameter(Mandatory)][string]$ApkPath, [Parameter(Mandatory)][string]$FallbackPkg)
    $pkg = $FallbackPkg
    $ver = ''
    $aapt2 = Get-Aapt2Path
    if ($aapt2 -and (Test-Path -LiteralPath $ApkPath -PathType Leaf)) {
        $out = & $aapt2 dump badging $ApkPath 2>$null | Out-String
        if ($out -match "package:\s+name='([^']+)'") { $pkg = $Matches[1] }
        if ($out -match "versionName='([^']*)'") { $ver = $Matches[1] }
    }
    return [pscustomobject]@{ Path = $ApkPath; Package = $pkg; Version = $ver }
}

function Get-AbiScore {
    param([string]$FileName, [string]$DeviceAbi)
    $knownAbis = @('arm64-v8a', 'armeabi-v7a', 'x86_64', 'x86')
    if (-not $DeviceAbi) {
        if ($FileName -match 'universal') { return 3 }
        if ($FileName -match 'x86_64') { return 2 }
        foreach ($a in $knownAbis) { if ($FileName -match [regex]::Escape($a)) { return 1 } }
        return 2
    }
    if ($FileName -match [regex]::Escape($DeviceAbi)) { return 4 }
    if ($FileName -match 'universal') { return 3 }
    foreach ($a in $knownAbis) {
        if ($a -ne $DeviceAbi -and $FileName -match [regex]::Escape($a)) { return 0 }
    }
    return 2
}

function Find-ApkCandidates {
    param(
        [string]$ExplicitPath,
        [string[]]$SearchDirs,
        [string]$FallbackFile,
        [string]$DeviceAbi,
        [string]$Label
    )
    if ($ExplicitPath) {
        if (-not (Test-Path -LiteralPath $ExplicitPath -PathType Leaf)) {
            throw "explicit $Label APK not found: $ExplicitPath"
        }
        return (Resolve-Path -LiteralPath $ExplicitPath).Path
    }
    $found = [System.Collections.Generic.List[object]]::new()
    foreach ($dir in $SearchDirs) {
        if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $dir -Filter '*.apk' -Recurse -File -ErrorAction SilentlyContinue) {
            if ($f.Name -match 'unsigned|unaligned|androidTest') { continue }
            $score = Get-AbiScore $f.Name $DeviceAbi
            if ($DeviceAbi -and $score -eq 0) { continue }
            $found.Add([pscustomobject]@{
                Path = $f.FullName
                Score = $score
                Time = $f.LastWriteTimeUtc
            })
        }
    }
    if ($found.Count -gt 0) {
        $best = $found | Sort-Object -Property @{ Expression = 'Score'; Descending = $true }, @{ Expression = 'Time'; Descending = $true } | Select-Object -First 1
        return $best.Path
    }
    if ($FallbackFile -and (Test-Path -LiteralPath $FallbackFile -PathType Leaf)) {
        return (Resolve-Path -LiteralPath $FallbackFile).Path
    }
    return $null
}

function Resolve-AllApks {
    param([string]$PhoneAbi, [string]$WearAbi)
    $tPhone = Find-ApkCandidates -ExplicitPath $TouristPhoneApk -SearchDirs @(
        (Join-Path $script:RepoRoot 'phone\build\outputs\apk\store\debug'),
        (Join-Path $script:RepoRoot 'phone\build\outputs\apk\noLegal\debug'),
        (Join-Path $script:RepoRoot 'phone\build\outputs\apk')
    ) -FallbackFile $null -DeviceAbi $PhoneAbi -Label 'Tourist phone'

    $tWear = Find-ApkCandidates -ExplicitPath $TouristWearApk -SearchDirs @(
        (Join-Path $script:RepoRoot 'wear\build\outputs\apk\store\debug'),
        (Join-Path $script:RepoRoot 'wear\build\outputs\apk\noLegal\debug'),
        (Join-Path $script:RepoRoot 'wear\build\outputs\apk')
    ) -FallbackFile $null -DeviceAbi $WearAbi -Label 'Tourist wear'

    $tFace = Find-ApkCandidates -ExplicitPath $TouristWatchFaceApk -SearchDirs @(
        (Join-Path $script:RepoRoot 'watchface\build\outputs\apk\debug'),
        (Join-Path $script:RepoRoot 'watchface\build\outputs\apk\release'),
        (Join-Path $script:RepoRoot 'watchface\build\outputs\apk')
    ) -FallbackFile $null -DeviceAbi $WearAbi -Label 'Tourist watchface'

    $fPhone = Find-ApkCandidates -ExplicitPath $FmsPhoneApk -SearchDirs @(
        (Join-Path $FmsRoot 'app_v2\build\outputs\apk\standard\debug'),
        (Join-Path $FmsRoot 'app_v2\build\outputs\apk\noLegal\debug'),
        (Join-Path $FmsRoot 'app_v2\build\outputs\apk')
    ) -FallbackFile (Join-Path $FmsRoot 'DOWNLOADS\FastMediaSorter_standard_debug.apk') -DeviceAbi $PhoneAbi -Label 'FMS_A phone'

    $fWear = Find-ApkCandidates -ExplicitPath $FmsWearApk -SearchDirs @(
        (Join-Path $FmsRoot 'wear\build\outputs\apk\standard\debug'),
        (Join-Path $FmsRoot 'wear\build\outputs\apk\noLegal\debug'),
        (Join-Path $FmsRoot 'wear\build\outputs\apk')
    ) -FallbackFile (Join-Path $FmsRoot 'DOWNLOADS\FastMediaSorter_wear_debug.apk') -DeviceAbi $WearAbi -Label 'FMS_A wear'

    $fFace = Find-ApkCandidates -ExplicitPath $FmsWatchFaceApk -SearchDirs @(
        (Join-Path $FmsRoot 'watchface\build\outputs\apk\debug'),
        (Join-Path $FmsRoot 'watchface\build\outputs\apk\release'),
        (Join-Path $FmsRoot 'watchface\build\outputs\apk')
    ) -FallbackFile $null -DeviceAbi $WearAbi -Label 'FMS_A watchface'

    return [ordered]@{
        touristPhone     = $tPhone
        touristWear      = $tWear
        touristWatchFace = $tFace
        fmsPhone         = $fPhone
        fmsWear          = $fWear
        fmsWatchFace     = $fFace
    }
}

function Write-ComparisonPage {
    param(
        [Parameter(Mandatory)][string]$OutRoot,
        [Parameter(Mandatory)]$ScreenList,
        [Parameter(Mandatory)][string[]]$ThemeList,
        [Parameter(Mandatory)][string[]]$OrientationList,
        [Parameter(Mandatory)]$Meta
    )
    Add-Type -AssemblyName System.Drawing
    $pngRoot = Join-Path $OutRoot 'png'
    $rows = [System.Collections.Generic.List[object]]::new()

    foreach ($scr in $ScreenList) {
        $forms = if ($scr.target -eq 'phone') {
            @($scr.formFactors | Where-Object { $_ -in $OrientationList })
        } else {
            @($scr.formFactors)
        }
        $isTouristOnly = [bool](Get-Prop $scr 'touristOnly' $false)
        foreach ($ff in $forms) {
            foreach ($th in $ThemeList) {
                $fmsRel = "png/$($scr.id)/$ff-$th-fms.png"
                $turRel = "png/$($scr.id)/$ff-$th-tourist.png"
                $fmsAbs = Join-Path $pngRoot "$($scr.id)\$ff-$th-fms.png"
                $turAbs = Join-Path $pngRoot "$($scr.id)\$ff-$th-tourist.png"
                $hasFms = (-not $isTouristOnly) -and (Test-Path -LiteralPath $fmsAbs -PathType Leaf)
                $hasTur = Test-Path -LiteralPath $turAbs -PathType Leaf

                $fmsDim = ''
                if ($hasFms) {
                    $img = [System.Drawing.Image]::FromFile($fmsAbs)
                    try { $fmsDim = "$($img.Width)x$($img.Height)" } finally { $img.Dispose() }
                }
                $turDim = ''
                if ($hasTur) {
                    $img = [System.Drawing.Image]::FromFile($turAbs)
                    try { $turDim = "$($img.Width)x$($img.Height)" } finally { $img.Dispose() }
                }
                $state = if ($isTouristOnly) {
                    if ($hasTur) { 'tourist-only' } else { 'missing' }
                } elseif ($hasFms -and $hasTur) {
                    'paired'
                } else {
                    'missing'
                }
                $rows.Add([pscustomobject]@{
                    id          = $scr.id
                    title       = $scr.title
                    target      = $scr.target
                    formFactor  = $ff
                    theme       = $th
                    touristOnly = $isTouristOnly
                    state       = $state
                    fmsPath     = if ($hasFms) { $fmsRel } else { $null }
                    fmsDim      = $fmsDim
                    touristPath = if ($hasTur) { $turRel } else { $null }
                    touristDim  = $turDim
                })
            }
        }
    }

    $pairedCount = @($rows | Where-Object { $_.state -eq 'paired' }).Count
    $touristOnlyCount = @($rows | Where-Object { $_.state -eq 'tourist-only' }).Count
    $missingCount = @($rows | Where-Object { $_.state -eq 'missing' }).Count

    $manifest = [ordered]@{
        generatedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        meta        = $Meta
        counts      = [ordered]@{
            total       = $rows.Count
            paired      = $pairedCount
            touristOnly = $touristOnlyCount
            missing     = $missingCount
        }
        items       = $rows.ToArray()
    }
    Write-Utf8Lf (Join-Path $OutRoot 'manifest.json') ($manifest | ConvertTo-Json -Depth 6)

    $enc = { param([string]$s) [System.Net.WebUtility]::HtmlEncode($s) }
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine('<!doctype html>')
    [void]$sb.AppendLine('<html lang="en">')
    [void]$sb.AppendLine('<head>')
    [void]$sb.AppendLine('  <meta charset="utf-8" />')
    [void]$sb.AppendLine('  <meta name="viewport" content="width=device-width, initial-scale=1" />')
    [void]$sb.AppendLine('  <title>Visual parity - FMS_A vs Tourist</title>')
    [void]$sb.AppendLine('  <style>')
    [void]$sb.AppendLine('    :root { --bg: #0f1318; --card: #181f27; --border: #2a3441; --text: #edf2f7; --muted: #9aa7b6; --accent: #4aa3ff; --ok: #2ea043; --warn: #d29922; --miss: #f85149; }')
    [void]$sb.AppendLine('    * { box-sizing: border-box; }')
    [void]$sb.AppendLine('    body { margin: 0; padding: 16px; background: var(--bg); color: var(--text); font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif; width: 100%; }')
    [void]$sb.AppendLine('    header { display: flex; flex-wrap: wrap; gap: 12px 24px; align-items: baseline; justify-content: space-between; border-bottom: 1px solid var(--border); padding-bottom: 12px; margin-bottom: 14px; }')
    [void]$sb.AppendLine('    h1 { margin: 0; font-size: 20px; }')
    [void]$sb.AppendLine('    .stats { color: var(--muted); font-size: 13px; display: flex; flex-wrap: wrap; gap: 14px; }')
    [void]$sb.AppendLine('    .filters { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 16px; align-items: center; }')
    [void]$sb.AppendLine('    .filter-group { display: inline-flex; gap: 4px; background: var(--card); border: 1px solid var(--border); border-radius: 8px; padding: 3px; }')
    [void]$sb.AppendLine('    button.chip { background: transparent; color: var(--muted); border: 0; border-radius: 6px; padding: 6px 10px; font-size: 12px; cursor: pointer; }')
    [void]$sb.AppendLine('    button.chip.active { background: var(--accent); color: #081018; font-weight: 600; }')
    [void]$sb.AppendLine('    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(540px, 1fr)); gap: 14px; }')
    [void]$sb.AppendLine('    .card { background: var(--card); border: 1px solid var(--border); border-radius: 10px; padding: 12px; }')
    [void]$sb.AppendLine('    .card.hidden { display: none; }')
    [void]$sb.AppendLine('    .card-head { display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 10px; }')
    [void]$sb.AppendLine('    .card-title { font-weight: 600; font-size: 15px; }')
    [void]$sb.AppendLine('    .badges { display: flex; gap: 6px; flex-wrap: wrap; }')
    [void]$sb.AppendLine('    .badge { font-size: 11px; padding: 2px 7px; border-radius: 999px; border: 1px solid var(--border); color: var(--muted); }')
    [void]$sb.AppendLine('    .badge.paired { border-color: var(--ok); color: #7ee787; }')
    [void]$sb.AppendLine('    .badge.tourist-only { border-color: var(--warn); color: #f2cc60; }')
    [void]$sb.AppendLine('    .badge.missing { border-color: var(--miss); color: #ffa198; }')
    [void]$sb.AppendLine('    .pair { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }')
    [void]$sb.AppendLine('    .pair.single { grid-template-columns: 1fr; }')
    [void]$sb.AppendLine('    .slot { background: #0c1015; border: 1px solid var(--border); border-radius: 8px; padding: 8px; display: flex; flex-direction: column; gap: 6px; }')
    [void]$sb.AppendLine('    .slot-label { font-size: 12px; color: var(--muted); display: flex; justify-content: space-between; }')
    [void]$sb.AppendLine('    .slot img { width: 100%; height: auto; max-height: 460px; object-fit: contain; border-radius: 4px; cursor: zoom-in; background: #050709; }')
    [void]$sb.AppendLine('    .slot-empty { min-height: 180px; display: flex; align-items: center; justify-content: center; color: var(--muted); font-size: 12px; border: 1px dashed var(--border); border-radius: 4px; padding: 12px; text-align: center; }')
    [void]$sb.AppendLine('    .lightbox { position: fixed; inset: 0; background: rgba(0,0,0,0.88); display: none; align-items: center; justify-content: center; padding: 20px; z-index: 99; cursor: zoom-out; }')
    [void]$sb.AppendLine('    .lightbox.open { display: flex; }')
    [void]$sb.AppendLine('    .lightbox img { max-width: 96vw; max-height: 94vh; object-fit: contain; border-radius: 6px; }')
    [void]$sb.AppendLine('  </style>')
    [void]$sb.AppendLine('</head>')
    [void]$sb.AppendLine('<body>')
    [void]$sb.AppendLine('  <header>')
    [void]$sb.AppendLine('    <h1>Visual parity: FMS_A (original) vs Tourist (copy)</h1>')
    [void]$sb.AppendLine("    <div class=""stats""><span>Generated: $(& $enc $manifest.generatedAt)</span><span>Total: $($rows.Count)</span><span>Paired: $pairedCount</span><span>Tourist-only: $touristOnlyCount</span><span>Missing: $missingCount</span></div>")
    [void]$sb.AppendLine('  </header>')
    [void]$sb.AppendLine('  <div class="filters">')
    [void]$sb.AppendLine('    <div class="filter-group" data-filter="formFactor"><button class="chip active" data-val="all">All forms</button><button class="chip" data-val="portrait">Portrait</button><button class="chip" data-val="landscape">Landscape</button><button class="chip" data-val="round">Watch round</button></div>')
    [void]$sb.AppendLine('    <div class="filter-group" data-filter="theme"><button class="chip active" data-val="all">All themes</button><button class="chip" data-val="light">Light</button><button class="chip" data-val="dark">Dark</button></div>')
    [void]$sb.AppendLine('    <div class="filter-group" data-filter="state"><button class="chip active" data-val="all">All states</button><button class="chip" data-val="paired">Paired</button><button class="chip" data-val="tourist-only">Tourist only</button><button class="chip" data-val="missing">Missing</button></div>')
    [void]$sb.AppendLine('  </div>')
    [void]$sb.AppendLine('  <main class="grid">')

    foreach ($r in $rows) {
        $pairCls = if ($r.touristOnly) { 'pair single' } else { 'pair' }
        [void]$sb.AppendLine("    <section class=""card"" data-formfactor=""$(& $enc $r.formFactor)"" data-theme=""$(& $enc $r.theme)"" data-state=""$(& $enc $r.state)"">")
        [void]$sb.AppendLine('      <div class="card-head">')
        [void]$sb.AppendLine("        <div class=""card-title"">$(& $enc $r.title) <span class=""badge"">$(& $enc $r.id)</span></div>")
        [void]$sb.AppendLine("        <div class=""badges""><span class=""badge"">$(& $enc $r.target) / $(& $enc $r.formFactor)</span><span class=""badge"">$(& $enc $r.theme)</span><span class=""badge $(& $enc $r.state)"">$(& $enc $r.state)</span></div>")
        [void]$sb.AppendLine('      </div>')
        [void]$sb.AppendLine("      <div class=""$pairCls"">")
        if (-not $r.touristOnly) {
            [void]$sb.AppendLine('        <div class="slot">')
            [void]$sb.AppendLine("          <div class=""slot-label""><span>FMS_A (original)</span><span>$(& $enc $r.fmsDim)</span></div>")
            if ($r.fmsPath) {
                [void]$sb.AppendLine("          <img src=""$(& $enc $r.fmsPath)"" alt=""FMS_A $(& $enc $r.id) $(& $enc $r.formFactor) $(& $enc $r.theme)"" loading=""lazy"" />")
            } else {
                [void]$sb.AppendLine("          <div class=""slot-empty"">No FMS_A PNG captured ($($r.formFactor)-$($r.theme)-fms.png)</div>")
            }
            [void]$sb.AppendLine('        </div>')
        }
        [void]$sb.AppendLine('        <div class="slot">')
        [void]$sb.AppendLine("          <div class=""slot-label""><span>Tourist (copy)</span><span>$(& $enc $r.touristDim)</span></div>")
        if ($r.touristPath) {
            [void]$sb.AppendLine("          <img src=""$(& $enc $r.touristPath)"" alt=""Tourist $(& $enc $r.id) $(& $enc $r.formFactor) $(& $enc $r.theme)"" loading=""lazy"" />")
        } else {
            [void]$sb.AppendLine("          <div class=""slot-empty"">No Tourist PNG captured ($($r.formFactor)-$($r.theme)-tourist.png)</div>")
        }
        [void]$sb.AppendLine('        </div>')
        [void]$sb.AppendLine('      </div>')
        [void]$sb.AppendLine('    </section>')
    }

    [void]$sb.AppendLine('  </main>')
    [void]$sb.AppendLine('  <div class="lightbox" id="lightbox"><img id="lightbox-img" alt="" /></div>')
    [void]$sb.AppendLine('  <script>')
    [void]$sb.AppendLine('    const state = { formFactor: "all", theme: "all", state: "all" };')
    [void]$sb.AppendLine('    const cards = Array.from(document.querySelectorAll(".card"));')
    [void]$sb.AppendLine('    function applyFilters() {')
    [void]$sb.AppendLine('      for (const c of cards) {')
    [void]$sb.AppendLine('        const ok = (state.formFactor === "all" || c.dataset.formfactor === state.formFactor) &&')
    [void]$sb.AppendLine('                   (state.theme === "all" || c.dataset.theme === state.theme) &&')
    [void]$sb.AppendLine('                   (state.state === "all" || c.dataset.state === state.state);')
    [void]$sb.AppendLine('        c.classList.toggle("hidden", !ok);')
    [void]$sb.AppendLine('      }')
    [void]$sb.AppendLine('    }')
    [void]$sb.AppendLine('    for (const grp of document.querySelectorAll(".filter-group")) {')
    [void]$sb.AppendLine('      const key = grp.dataset.filter;')
    [void]$sb.AppendLine('      grp.addEventListener("click", (e) => {')
    [void]$sb.AppendLine('        const btn = e.target.closest("button.chip");')
    [void]$sb.AppendLine('        if (!btn) return;')
    [void]$sb.AppendLine('        for (const b of grp.querySelectorAll("button.chip")) b.classList.remove("active");')
    [void]$sb.AppendLine('        btn.classList.add("active");')
    [void]$sb.AppendLine('        state[key] = btn.dataset.val;')
    [void]$sb.AppendLine('        applyFilters();')
    [void]$sb.AppendLine('      });')
    [void]$sb.AppendLine('    }')
    [void]$sb.AppendLine('    const lb = document.getElementById("lightbox");')
    [void]$sb.AppendLine('    const lbImg = document.getElementById("lightbox-img");')
    [void]$sb.AppendLine('    document.addEventListener("click", (e) => {')
    [void]$sb.AppendLine('      const img = e.target.closest(".slot img");')
    [void]$sb.AppendLine('      if (img) { lbImg.src = img.src; lb.classList.add("open"); }')
    [void]$sb.AppendLine('    });')
    [void]$sb.AppendLine('    lb.addEventListener("click", () => { lb.classList.remove("open"); lbImg.removeAttribute("src"); });')
    [void]$sb.AppendLine('  </script>')
    [void]$sb.AppendLine('</body>')
    [void]$sb.AppendLine('</html>')

    $htmlPath = Join-Path $OutRoot 'index.html'
    Write-Utf8Lf $htmlPath $sb.ToString()
    return $manifest
}

if ($CheckApks) {
    $apks = Resolve-AllApks -PhoneAbi '' -WearAbi ''
    $missing = @()
    foreach ($k in $apks.Keys) {
        $val = $apks[$k]
        if ($val) {
            Write-Host ("  FOUND   {0,-18} {1}" -f $k, $val)
        } else {
            Write-Host ("  MISSING {0,-18} (build required in its own repository)" -f $k)
            $missing += $k
        }
    }
    if ($missing.Count -gt 0) {
        Write-Host "visual-parity: COULD NOT VERIFY (missing APK(s): $($missing -join ', '))"
        exit 2
    }
    Write-Host "visual-parity: PASS (all 6 APKs found on disk)"
    exit 0
}

if ($RenderOnly) {
    $meta = [ordered]@{ mode = 'render-only'; locale = $Locale; themes = $Themes; orientations = $Orientations }
    $manifest = Write-ComparisonPage -OutRoot $OutDir -ScreenList $allScreens -ThemeList $Themes -OrientationList $Orientations -Meta $meta
    Write-Host "visual-parity: PASS (rendered $OutDir\index.html; total=$($manifest.counts.total), paired=$($manifest.counts.paired), touristOnly=$($manifest.counts.touristOnly), missing=$($manifest.counts.missing))"
    exit 0
}

# ---- Live emulator capture path ----
if (-not (Test-Path -LiteralPath $script:Adb -PathType Leaf)) {
    Write-Host "visual-parity: COULD NOT VERIFY (adb not found at $script:Adb)"
    exit 2
}

$needPhone = @($allScreens | Where-Object { $_.target -eq 'phone' }).Count -gt 0
$needWear = @($allScreens | Where-Object { $_.target -in @('wear', 'watchface') }).Count -gt 0

if ($needPhone -and $PhoneSerial -notmatch '^emulator-\d+$') {
    Write-Host "visual-parity: COULD NOT VERIFY (-PhoneSerial must be an emulator-NNNN serial; got '$PhoneSerial')"
    exit 2
}
if ($needWear -and $WearSerial -notmatch '^emulator-\d+$') {
    Write-Host "visual-parity: COULD NOT VERIFY (-WearSerial must be an emulator-NNNN serial; got '$WearSerial')"
    exit 2
}

function Resolve-LeaseScriptPath {
    if ($LeaseScript -and (Test-Path -LiteralPath $LeaseScript -PathType Leaf)) { return $LeaseScript }
    $candidates = @(
        $(if ($env:SZA_CANON_ROOT) { Join-Path $env:SZA_CANON_ROOT 'tools\harness\devices\device-lease.ps1' }),
        'P:\WEB\sza-unified-rules\tools\harness\devices\device-lease.ps1',
        (Join-Path $env:USERPROFILE '.gemini\config\plugins\sza\tools\harness\devices\device-lease.ps1')
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { return $c }
    }
    return $null
}

$script:ClaimedLeases = [System.Collections.Generic.List[string]]::new()
$script:LeaseTool = Resolve-LeaseScriptPath

function Invoke-Adb {
    param([Parameter(Mandatory)][string]$Serial)
    $rest = $args
    $out = & $script:Adb -s $Serial @rest 2>&1
    return ($out | Out-String)
}

function Claim-EmulatorLease {
    param([Parameter(Mandatory)][string]$Serial)
    if ($SkipLease) { return }
    if (-not $script:LeaseTool) {
        throw "device-lease.ps1 not found; pass -LeaseScript or use -SkipLease if externally leased"
    }
    $avdRaw = Invoke-Adb $Serial emu avd name
    $avdName = ($avdRaw -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne 'OK' } | Select-Object -First 1)
    if (-not $avdName) { throw "could not read AVD name for $Serial ($($avdRaw.Trim()))" }
    $leaseId = "avd:$avdName"
    $leaseOut = & pwsh -NoProfile -File $script:LeaseTool -Verb Claim -Id $leaseId -Reason "TOURST-0119 visual-parity" 2>&1
    $ec = $LASTEXITCODE
    if ($ec -ne 0) {
        Write-Host ($leaseOut | Out-String)
        throw "could not claim device lease '$leaseId' (exit $ec)"
    }
    $script:ClaimedLeases.Add($leaseId)
}

function Release-EmulatorLeases {
    if ($SkipLease -or -not $script:LeaseTool) { return }
    foreach ($id in $script:ClaimedLeases) {
        & pwsh -NoProfile -File $script:LeaseTool -Verb Release -Id $id 2>&1 | Out-Null
    }
    $script:ClaimedLeases.Clear()
}

# ---- Protobuf writer for Jetpack Preferences DataStore (.preferences_pb) ----
function Write-Varint([System.IO.Stream]$s, [uint64]$v) {
    while ($v -ge 0x80) {
        $s.WriteByte([byte](($v -band 0x7F) -bor 0x80))
        $v = $v -shr 7
    }
    $s.WriteByte([byte]$v)
}

function Write-LengthDelimited([System.IO.Stream]$s, [int]$fieldNumber, [byte[]]$payload) {
    Write-Varint $s ([uint64](($fieldNumber -shl 3) -bor 2))
    Write-Varint $s ([uint64]$payload.Length)
    if ($payload.Length -gt 0) { $s.Write($payload, 0, $payload.Length) }
}

function ConvertTo-PreferencesPbBytes([hashtable]$Map) {
    $root = [System.IO.MemoryStream]::new()
    foreach ($key in $Map.Keys) {
        $val = $Map[$key]
        $valStream = [System.IO.MemoryStream]::new()
        if ($val -is [bool]) {
            Write-Varint $valStream ([uint64]((1 -shl 3) -bor 0))
            Write-Varint $valStream ([uint64]$(if ($val) { 1 } else { 0 }))
        } elseif ($val -is [int] -or $val -is [long]) {
            Write-Varint $valStream ([uint64]((3 -shl 3) -bor 0))
            Write-Varint $valStream ([uint64][uint32]$val)
        } else {
            $strBytes = [System.Text.Encoding]::UTF8.GetBytes([string]$val)
            Write-LengthDelimited $valStream 5 $strBytes
        }
        $entryStream = [System.IO.MemoryStream]::new()
        Write-LengthDelimited $entryStream 1 ([System.Text.Encoding]::UTF8.GetBytes([string]$key))
        Write-LengthDelimited $entryStream 2 ($valStream.ToArray())
        Write-LengthDelimited $root 1 ($entryStream.ToArray())
    }
    return $root.ToArray()
}

$script:TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ('visual-parity-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $script:TmpDir | Out-Null
$script:Failures = [System.Collections.Generic.List[string]]::new()

function Write-SharedPrefs {
    param([string]$Serial, [string]$Pkg, [string]$FileName, [hashtable]$Entries)
    $lines = @('<?xml version="1.0" encoding="utf-8" standalone="yes" ?>', '<map>')
    foreach ($k in $Entries.Keys) {
        $v = $Entries[$k]
        if ($v -is [bool]) { $lines += ("    <boolean name=""{0}"" value=""{1}"" />" -f $k, $v.ToString().ToLowerInvariant()) }
        elseif ($v -is [int] -or $v -is [long]) { $lines += ("    <int name=""{0}"" value=""{1}"" />" -f $k, $v) }
        else { $lines += ("    <string name=""{0}"">{1}</string>" -f $k, [System.Security.SecurityElement]::Escape([string]$v)) }
    }
    $lines += '</map>'
    $local = Join-Path $script:TmpDir "$FileName.xml"
    Write-Utf8Lf $local ($lines -join "`n")
    & $script:Adb -s $Serial push $local "/data/local/tmp/vp-$FileName.xml" | Out-Null
    $cmd = "OWNER=`$(stat -c %u:%g /data/data/$Pkg); mkdir -p /data/data/$Pkg/shared_prefs && cp /data/local/tmp/vp-$FileName.xml /data/data/$Pkg/shared_prefs/$FileName.xml && chown -R `$OWNER /data/data/$Pkg/shared_prefs && chmod 660 /data/data/$Pkg/shared_prefs/$FileName.xml"
    & $script:Adb -s $Serial shell sh -c "'$cmd'" | Out-Null
}

function Write-DataStorePb {
    param([string]$Serial, [string]$Pkg, [string]$StoreName, [hashtable]$Entries)
    $bytes = ConvertTo-PreferencesPbBytes $Entries
    $local = Join-Path $script:TmpDir "$StoreName.preferences_pb"
    [System.IO.File]::WriteAllBytes($local, $bytes)
    & $script:Adb -s $Serial push $local "/data/local/tmp/vp-$StoreName.preferences_pb" | Out-Null
    $cmd = "OWNER=`$(stat -c %u:%g /data/data/$Pkg); mkdir -p /data/data/$Pkg/files/datastore && cp /data/local/tmp/vp-$StoreName.preferences_pb /data/data/$Pkg/files/datastore/$StoreName.preferences_pb && chown -R `$OWNER /data/data/$Pkg/files/datastore && chmod 660 /data/data/$Pkg/files/datastore/$StoreName.preferences_pb"
    & $script:Adb -s $Serial shell sh -c "'$cmd'" | Out-Null
}

function Grant-AppPermissions {
    param([string]$Serial, [string]$Pkg, [string]$Target)
    $perms = if ($Target -eq 'wear') {
        @('ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'ACTIVITY_RECOGNITION', 'POST_NOTIFICATIONS')
    } else {
        @('ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'ACTIVITY_RECOGNITION', 'POST_NOTIFICATIONS', 'CAMERA')
    }
    foreach ($p in $perms) {
        & $script:Adb -s $Serial shell pm grant $Pkg "android.permission.$p" 2>$null | Out-Null
    }
}

function Get-ScreenSize {
    param([string]$Serial)
    $raw = Invoke-Adb $Serial shell wm size
    if ($raw -match 'Override size:\s*(\d+)x(\d+)' -or $raw -match 'Physical size:\s*(\d+)x(\d+)') {
        return [pscustomobject]@{ W = [int]$Matches[1]; H = [int]$Matches[2] }
    }
    return [pscustomobject]@{ W = 1080; H = 1920 }
}

function Invoke-PhoneSwipe {
    param([string]$Serial, [string]$Dir)
    $sz = Get-ScreenSize $Serial
    $cx = [int]($sz.W / 2)
    $yTop = [int]($sz.H * 0.25)
    $yBot = [int]($sz.H * 0.78)
    if ($Dir -eq 'up') { & $script:Adb -s $Serial shell input swipe $cx $yBot $cx $yTop 350 | Out-Null }
    else { & $script:Adb -s $Serial shell input swipe $cx $yTop $cx $yBot 350 | Out-Null }
    Start-Sleep -Milliseconds 600
}

function Get-TopNodes {
    param([string]$Serial, [string]$Pkg)
    $text = Invoke-Adb $Serial shell dumpsys activity top
    $nodes = @()
    $stack = [System.Collections.Generic.List[object]]::new()
    foreach ($line in ($text -split "`n")) {
        if ($line -notmatch '^(\s+)[\w.$]+\{[0-9a-f]+ (\S{8,9}) \S+ (-?\d+),(-?\d+)-(-?\d+),(-?\d+)(?: #[0-9a-f]+)?(?: (\S+):id/(\S+?))?[ }]') { continue }
        $indent = $Matches[1].Length
        $visible = $Matches[2].StartsWith('V')
        $l = [int]$Matches[3]; $tp = [int]$Matches[4]; $r = [int]$Matches[5]; $b = [int]$Matches[6]
        $entry = if ($Matches[8]) { $Matches[8] } else { '' }
        while ($stack.Count -gt 0 -and $stack[$stack.Count - 1].Indent -ge $indent) { $stack.RemoveAt($stack.Count - 1) }
        $parent = if ($stack.Count -gt 0) { $stack[$stack.Count - 1] } else { $null }
        $ox = if ($parent) { $parent.X } else { 0 }
        $oy = if ($parent) { $parent.Y } else { 0 }
        $vis = $visible -and (($null -eq $parent) -or $parent.Visible)
        $node = [pscustomobject]@{ Indent = $indent; X = $ox + $l; Y = $oy + $tp; Visible = $vis }
        $stack.Add($node)
        if ($entry -and $vis) {
            $nodes += [pscustomobject]@{ Id = "${Pkg}:id/$entry"; L = $ox + $l; T = $oy + $tp; R = $ox + $r; B = $oy + $b }
        }
    }
    return , @($nodes)
}

function Get-UiDumpNodes {
    param([string]$Serial)
    for ($try = 0; $try -lt 8; $try++) {
        $r = Invoke-Adb $Serial shell uiautomator dump /sdcard/vp-ui.xml
        if ($r -match 'dumped to') {
            $local = Join-Path $script:TmpDir 'vp-ui.xml'
            & $script:Adb -s $Serial pull /sdcard/vp-ui.xml $local | Out-Null
            $xml = [xml](Get-Content -LiteralPath $local -Raw -Encoding utf8)
            $nodes = @()
            foreach ($n in $xml.SelectNodes('//node')) {
                if ($n.GetAttribute('bounds') -notmatch '\[(\d+),(\d+)\]\[(\d+),(\d+)\]') { continue }
                $nodes += [pscustomobject]@{
                    Id   = $n.GetAttribute('resource-id')
                    Text = $n.GetAttribute('text')
                    Desc = $n.GetAttribute('content-desc')
                    L = [int]$Matches[1]; T = [int]$Matches[2]; R = [int]$Matches[3]; B = [int]$Matches[4]
                }
            }
            return , @($nodes)
        }
        Start-Sleep -Milliseconds 500
    }
    return , @()
}

function Invoke-PhoneSteps {
    param([string]$Serial, [string]$Pkg, $Steps)
    foreach ($step in @($Steps)) {
        $waitSec = Get-Prop $step 'wait'
        if ($null -ne $waitSec) { Start-Sleep -Milliseconds ([int]([double]$waitSec * 1000)); continue }
        if (Get-Prop $step 'scrollTop' $false) { 1..4 | ForEach-Object { Invoke-PhoneSwipe $Serial 'down' }; continue }
        $swipeDir = Get-Prop $step 'swipe'
        if ($swipeDir) { Invoke-PhoneSwipe $Serial $swipeDir; continue }
        $tapId = Get-Prop $step 'tapId'
        if ($tapId) {
            $scroll = [bool](Get-Prop $step 'scroll' $false)
            $node = $null
            for ($attempt = 0; $attempt -lt 8; $attempt++) {
                $nodes = Get-TopNodes $Serial $Pkg
                $node = $nodes | Where-Object { $_.Id -eq "${Pkg}:id/$tapId" -and $_.R -gt $_.L -and $_.B -gt $_.T } | Select-Object -First 1
                if ($null -ne $node -or -not $scroll) { break }
                Invoke-PhoneSwipe $Serial 'up'
            }
            if ($null -eq $node) { throw "view '$tapId' not found in $Pkg" }
            $x = [int](($node.L + $node.R) / 2); $y = [int](($node.T + $node.B) / 2)
            & $script:Adb -s $Serial shell input tap $x $y | Out-Null
            Start-Sleep -Milliseconds 700
        }
    }
}

function Invoke-WearSteps {
    param([string]$Serial, $Steps, [string]$CounterLabel)
    foreach ($step in @($Steps)) {
        $waitSec = Get-Prop $step 'wait'
        if ($null -ne $waitSec) { Start-Sleep -Milliseconds ([int]([double]$waitSec * 1000)); continue }
        $resKey = Get-Prop $step 'tapWearTextRes'
        if ($resKey) {
            $scroll = [bool](Get-Prop $step 'scroll' $false)
            $sz = Get-ScreenSize $Serial
            $cx = [int]($sz.W / 2)
            $node = $null
            for ($attempt = 0; $attempt -lt 8; $attempt++) {
                $nodes = Get-UiDumpNodes $Serial
                $node = $nodes | Where-Object { ($_.Text -eq $CounterLabel -or $_.Desc -eq $CounterLabel) -and $_.R -gt $_.L } | Select-Object -First 1
                if ($null -ne $node -or -not $scroll) { break }
                & $script:Adb -s $Serial shell input swipe $cx ([int]($sz.H * 0.78)) $cx ([int]($sz.H * 0.25)) 300 | Out-Null
                Start-Sleep -Milliseconds 500
            }
            if ($null -eq $node) { throw "wear text '$CounterLabel' not found" }
            $x = [int](($node.L + $node.R) / 2); $y = [int](($node.T + $node.B) / 2)
            & $script:Adb -s $Serial shell input tap $x $y | Out-Null
            Start-Sleep -Milliseconds 700
        }
    }
}

function Save-DevicePng {
    param([string]$Serial, [string]$DestPath, [bool]$AvoidWhite = $false)
    Add-Type -AssemblyName System.Drawing
    $dir = Split-Path -Parent $DestPath
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    for ($try = 0; $try -lt $(if ($AvoidWhite) { 8 } else { 1 }); $try++) {
        & $script:Adb -s $Serial shell screencap -p /sdcard/vp-shot.png | Out-Null
        & $script:Adb -s $Serial pull /sdcard/vp-shot.png $DestPath | Out-Null
        if (-not $AvoidWhite) { break }
        $bmp = [System.Drawing.Bitmap]::FromFile($DestPath)
        $luma = 0.0
        try {
            $n = 0
            foreach ($yy in 0..9) { foreach ($xx in 0..9) {
                $c = $bmp.GetPixel([int]($bmp.Width * ($xx + 0.5) / 10), [int]($bmp.Height * ($yy + 0.5) / 10))
                $luma += 0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B; $n++
            } }
            $luma /= $n
        } finally { $bmp.Dispose() }
        if ($luma -le 200) { break }
        Start-Sleep -Milliseconds 350
    }
}

function Assert-TopScreen {
    param([string]$Serial, [string]$Expect)
    if (-not $Expect) { return }
    $top = Invoke-Adb $Serial shell dumpsys activity activities
    $line = ($top -split "`n" | Where-Object { $_ -match 'topResumedActivity' } | Select-Object -First 1)
    if ($line -notmatch [regex]::Escape($Expect)) {
        throw "expected '$Expect' in foreground, got '$($line.Trim())'"
    }
}

function Read-WearCounterText {
    param([string]$LocaleTag, [bool]$IsFms)
    $rel = if ($IsFms) { 'wear\src\main\res' } else { 'wear\src\main\res' }
    $base = if ($IsFms) { Join-Path $FmsRoot $rel } else { Join-Path $script:RepoRoot $rel }
    $candidates = @(Join-Path $base 'values\strings.xml')
    if ($LocaleTag -ne 'en') { $candidates += (Join-Path $base "values-$LocaleTag\strings.xml") }
    $val = 'Counter'
    foreach ($f in $candidates) {
        if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { continue }
        $xml = [xml](Get-Content -LiteralPath $f -Raw -Encoding utf8)
        $n = $xml.SelectSingleNode("/resources/string[@name='wear_tourist_counter']")
        if ($n) { $val = $n.InnerText }
    }
    return $val
}

function Capture-WidgetsScreen {
    param([string]$Serial, [string]$AppLabel, [string]$DestPath)
    & $script:Adb -s $Serial shell input keyevent KEYCODE_HOME | Out-Null
    Start-Sleep -Milliseconds 1200
    $sz = Get-ScreenSize $Serial
    $lx = [int]($sz.W * 0.5); $ly = [int]($sz.H * 0.35)
    & $script:Adb -s $Serial shell input swipe $lx $ly $lx $ly 1200 | Out-Null
    Start-Sleep -Milliseconds 1000
    $nodes = Get-UiDumpNodes $Serial
    $wBtn = $nodes | Where-Object { $_.Text -match '^Widgets$' -or $_.Desc -match '^Widgets$' } | Select-Object -First 1
    if ($null -eq $wBtn) { throw "launcher 'Widgets' button not found" }
    & $script:Adb -s $Serial shell input tap ([int](($wBtn.L + $wBtn.R) / 2)) ([int](($wBtn.T + $wBtn.B) / 2)) | Out-Null
    Start-Sleep -Milliseconds 1200
    $appNode = $null
    for ($i = 0; $i -lt 10; $i++) {
        $nodes = Get-UiDumpNodes $Serial
        $appNode = $nodes | Where-Object { $_.Text -eq $AppLabel -or $_.Desc -eq $AppLabel } | Select-Object -First 1
        if ($null -ne $appNode) { break }
        Invoke-PhoneSwipe $Serial 'up'
    }
    if ($null -eq $appNode) { throw "widget group '$AppLabel' not found in launcher widget picker" }
    & $script:Adb -s $Serial shell input tap ([int](($appNode.L + $appNode.R) / 2)) ([int](($appNode.T + $appNode.B) / 2)) | Out-Null
    Start-Sleep -Milliseconds 1200
    Save-DevicePng $Serial $DestPath $false
    & $script:Adb -s $Serial shell input keyevent KEYCODE_HOME | Out-Null
}

function Capture-PhoneSide {
    param(
        [string]$Serial,
        [string]$SideKey,
        [string]$Pkg,
        $ScreenObj,
        [string]$FormFactor,
        [string]$Theme,
        [string]$DestPng
    )
    $side = Get-Prop $ScreenObj $SideKey
    if ($null -eq $side) { return }
    $mode = Get-Prop $ScreenObj 'mode' ''
    if ($mode -eq 'widgets') {
        Capture-WidgetsScreen $Serial $side.appLabel $DestPng
        return
    }
    & $script:Adb -s $Serial shell am force-stop $Pkg | Out-Null
    & $script:Adb -s $Serial shell pm clear $Pkg | Out-Null
    if ([bool](Get-Prop $ScreenObj 'grantPermissions' $true)) { Grant-AppPermissions $Serial $Pkg 'phone' }
    & $script:Adb -s $Serial shell cmd locale set-app-locales $Pkg --locales $Locale | Out-Null

    $seed = Get-Prop $side 'seed'
    if ($seed) {
        $fmsSettings = Get-Prop $seed 'fmsSettings'
        if ($fmsSettings) {
            $ht = @{}
            foreach ($p in $fmsSettings.PSObject.Properties) { $ht[$p.Name] = $p.Value }
            Write-DataStorePb $Serial $Pkg 'settings' $ht
        }
        $sp = Get-Prop $seed 'sharedPrefs'
        if ($sp) {
            foreach ($pf in $sp.PSObject.Properties) {
                $ht = @{}
                foreach ($k in $pf.Value.PSObject.Properties) { $ht[$k.Name] = $k.Value }
                Write-SharedPrefs $Serial $Pkg $pf.Name $ht
            }
        }
    }

    if ([bool](Get-Prop $ScreenObj 'geo' $false)) {
        & $script:Adb -s $Serial emu geo fix $spec.geo.lon $spec.geo.lat | Out-Null
    }

    $amArgs = @('shell', 'am', 'start', '-W', '-n', "$Pkg/$($side.start)")
    foreach ($ex in @(Get-Prop $side 'extras' @())) {
        if ($ex.type -eq 'int') { $amArgs += @('--ei', $ex.key, [string]$ex.value) }
        else { $amArgs += @('--es', $ex.key, [string]$ex.value) }
    }
    & $script:Adb -s $Serial @amArgs | Out-Null
    Start-Sleep -Milliseconds ([int](([double](Get-Prop $side 'settle' 2.5)) * 1000))
    Invoke-PhoneSteps $Serial $Pkg (Get-Prop $side 'steps' @())
    Assert-TopScreen $Serial (Get-Prop $side 'expect' '')
    Save-DevicePng $Serial $DestPng ([bool](Get-Prop $ScreenObj 'avoidWhite' $false))
    $cleanup = Get-Prop $side 'cleanup' @()
    if ($cleanup.Count -gt 0) { Invoke-PhoneSteps $Serial $Pkg $cleanup }
    & $script:Adb -s $Serial shell am force-stop $Pkg | Out-Null
}

function Capture-WearSide {
    param(
        [string]$Serial,
        [string]$SideKey,
        [string]$Pkg,
        [string]$FacePkg,
        $ScreenObj,
        [string]$DestPng
    )
    $side = Get-Prop $ScreenObj $SideKey
    if ($null -eq $side) { return }
    $mode = Get-Prop $ScreenObj 'mode' ''
    if ($mode -eq 'watchface') {
        & $script:Adb -s $Serial shell am broadcast -a com.google.android.wearable.app.DEBUG_SURFACE --es operation set-watchface --es watchFaceId $FacePkg | Out-Null
        Start-Sleep -Seconds 3
        & $script:Adb -s $Serial shell input keyevent KEYCODE_WAKEUP | Out-Null
        & $script:Adb -s $Serial shell input keyevent KEYCODE_HOME | Out-Null
        Start-Sleep -Seconds 2
        Save-DevicePng $Serial $DestPng $false
        return
    }

    & $script:Adb -s $Serial shell am force-stop $Pkg | Out-Null
    & $script:Adb -s $Serial shell pm clear $Pkg | Out-Null
    Grant-AppPermissions $Serial $Pkg 'wear'
    & $script:Adb -s $Serial shell cmd locale set-app-locales $Pkg --locales $Locale | Out-Null
    if ($SideKey -eq 'fms') {
        Write-DataStorePb $Serial $Pkg 'wear_settings' @{ 'wear_onboarding_completed' = $true }
    }
    if ([bool](Get-Prop $ScreenObj 'geo' $false)) {
        & $script:Adb -s $Serial emu geo fix $spec.geo.lon $spec.geo.lat | Out-Null
    }
    $ns = if ($SideKey -eq 'fms') { 'com.sza.fastmediasorter.wear' } else { 'com.sza.tourist.wear' }
    $destId = Get-Prop $side 'destination' 'HOME'
    & $script:Adb -s $Serial shell am start -W -n "$Pkg/$($side.start)" --es "${ns}.launch.mode" 'destination' --es "${ns}.launch.destination" $destId | Out-Null
    Start-Sleep -Milliseconds ([int](([double](Get-Prop $side 'settle' 2.5)) * 1000))
    $counterLabel = Read-WearCounterText $Locale ($SideKey -eq 'fms')
    Invoke-WearSteps $Serial (Get-Prop $side 'steps' @()) $counterLabel
    Assert-TopScreen $Serial (Get-Prop $side 'expect' '')
    Save-DevicePng $Serial $DestPng ([bool](Get-Prop $ScreenObj 'avoidWhite' $false))
    & $script:Adb -s $Serial shell am force-stop $Pkg | Out-Null
}

function Enter-Emulator {
    param([string]$Serial)
    if ((Invoke-Adb $Serial shell getprop ro.debuggable).Trim() -ne '1') {
        throw "$Serial is not a debuggable image; adb root is required"
    }
    & $script:Adb -s $Serial root | Out-Null
    & $script:Adb -s $Serial wait-for-device | Out-Null
    Start-Sleep -Seconds 2
    $night = ((Invoke-Adb $Serial shell cmd uimode night) -replace 'Night mode:', '').Trim()
    $acc = (Invoke-Adb $Serial shell settings get system accelerometer_rotation).Trim()
    $rot = (Invoke-Adb $Serial shell settings get system user_rotation).Trim()
    $abi = (Invoke-Adb $Serial shell getprop ro.product.cpu.abi).Trim()
    return [pscustomobject]@{ Serial = $Serial; Night = $night; Acc = $acc; Rot = $rot; Abi = $abi }
}

function Exit-Emulator {
    param($State, [string[]]$Packages)
    if ($null -eq $State) { return }
    foreach ($p in $Packages) {
        if (-not $p) { continue }
        & $script:Adb -s $State.Serial shell am force-stop $p 2>$null | Out-Null
        & $script:Adb -s $State.Serial shell cmd locale set-app-locales $p --locales '' 2>$null | Out-Null
    }
    $nightVal = if ($State.Night -match 'yes') { 'yes' } elseif ($State.Night -match 'auto') { 'auto' } else { 'no' }
    & $script:Adb -s $State.Serial shell cmd uimode night $nightVal 2>$null | Out-Null
    if ($State.Acc -match '^\d+$') { & $script:Adb -s $State.Serial shell settings put system accelerometer_rotation $State.Acc 2>$null | Out-Null }
    if ($State.Rot -match '^\d+$') { & $script:Adb -s $State.Serial shell settings put system user_rotation $State.Rot 2>$null | Out-Null }
    & $script:Adb -s $State.Serial shell am broadcast -a com.android.systemui.demo -e command exit 2>$null | Out-Null
    & $script:Adb -s $State.Serial unroot 2>$null | Out-Null
}

$phoneState = $null
$wearState = $null
$installedPkgsPhone = @()
$installedPkgsWear = @()

try {
    if ($needPhone) { Claim-EmulatorLease $PhoneSerial }
    if ($needWear) { Claim-EmulatorLease $WearSerial }

    if ($needPhone) { $phoneState = Enter-Emulator $PhoneSerial }
    if ($needWear) { $wearState = Enter-Emulator $WearSerial }

    $phoneAbi = if ($phoneState) { $phoneState.Abi } else { '' }
    $wearAbi = if ($wearState) { $wearState.Abi } else { '' }
    $apks = Resolve-AllApks -PhoneAbi $phoneAbi -WearAbi $wearAbi

    $fmsPhoneInfo = if ($apks.fmsPhone) { Get-ApkInfo $apks.fmsPhone 'com.sza.fastmediasorter.debug' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.fastmediasorter.debug'; Version = '' } }
    $turPhoneInfo = if ($apks.touristPhone) { Get-ApkInfo $apks.touristPhone 'com.sza.tourist.debug' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.tourist.debug'; Version = '' } }
    $fmsWearInfo = if ($apks.fmsWear) { Get-ApkInfo $apks.fmsWear 'com.sza.fastmediasorter.debug' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.fastmediasorter.debug'; Version = '' } }
    $turWearInfo = if ($apks.touristWear) { Get-ApkInfo $apks.touristWear 'com.sza.tourist.debug' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.tourist.debug'; Version = '' } }
    $fmsFaceInfo = if ($apks.fmsWatchFace) { Get-ApkInfo $apks.fmsWatchFace 'com.sza.fastmediasorter.watchface.debug' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.fastmediasorter.watchface.debug'; Version = '' } }
    $turFaceInfo = if ($apks.touristWatchFace) { Get-ApkInfo $apks.touristWatchFace 'com.sza.tourist.watchface' } else { [pscustomobject]@{ Path = $null; Package = 'com.sza.tourist.watchface'; Version = '' } }

    if (-not $SkipInstall) {
        if ($needPhone) {
            if (-not $fmsPhoneInfo.Path -or -not $turPhoneInfo.Path) {
                throw "missing phone APK(s) - FMS_A='$($fmsPhoneInfo.Path)', Tourist='$($turPhoneInfo.Path)'. Build the missing APK in its own repo or pass -FmsPhoneApk / -TouristPhoneApk."
            }
            & $script:Adb -s $PhoneSerial install -r -d $fmsPhoneInfo.Path | Out-Null
            & $script:Adb -s $PhoneSerial install -r -d $turPhoneInfo.Path | Out-Null
        }
        if ($needWear) {
            if (-not $fmsWearInfo.Path -or -not $turWearInfo.Path -or -not $fmsFaceInfo.Path -or -not $turFaceInfo.Path) {
                throw "missing wear/watchface APK(s) - FMS_A wear='$($fmsWearInfo.Path)', Tourist wear='$($turWearInfo.Path)', FMS_A face='$($fmsFaceInfo.Path)', Tourist face='$($turFaceInfo.Path)'."
            }
            & $script:Adb -s $WearSerial install -r -d $fmsWearInfo.Path | Out-Null
            & $script:Adb -s $WearSerial install -r -d $turWearInfo.Path | Out-Null
            & $script:Adb -s $WearSerial install -r -d $fmsFaceInfo.Path | Out-Null
            & $script:Adb -s $WearSerial install -r -d $turFaceInfo.Path | Out-Null
        }
    }

    $installedPkgsPhone = @($fmsPhoneInfo.Package, $turPhoneInfo.Package)
    $installedPkgsWear = @($fmsWearInfo.Package, $turWearInfo.Package)

    if ($needPhone) {
        & $script:Adb -s $PhoneSerial shell settings put global sysui_demo_allowed 1 | Out-Null
        foreach ($demo in @(
                @('enter'),
                @('clock', '-e', 'hhmm', '1000'),
                @('battery', '-e', 'level', '100', '-e', 'plugged', 'false'),
                @('network', '-e', 'wifi', 'show', '-e', 'level', '4'),
                @('network', '-e', 'mobile', 'hide'),
                @('notifications', '-e', 'visible', 'false'))) {
            $bargs = @('shell', 'am', 'broadcast', '-a', 'com.android.systemui.demo', '-e', 'command') + $demo
            & $script:Adb -s $PhoneSerial @bargs | Out-Null
        }
        & $script:Adb -s $PhoneSerial shell settings put system accelerometer_rotation 0 | Out-Null
        foreach ($orient in $Orientations) {
            $rotVal = if ($orient -eq 'landscape') { '1' } else { '0' }
            & $script:Adb -s $PhoneSerial shell settings put system user_rotation $rotVal | Out-Null
            Start-Sleep -Seconds 1
            foreach ($th in $Themes) {
                & $script:Adb -s $PhoneSerial shell cmd uimode night $(if ($th -eq 'dark') { 'yes' } else { 'no' }) | Out-Null
                Start-Sleep -Seconds 1
                foreach ($scr in @($allScreens | Where-Object { $_.target -eq 'phone' })) {
                    if ($orient -notin @($scr.formFactors)) { continue }
                    Write-Host "== phone / $orient / $th / $($scr.id)"
                    if (-not [bool](Get-Prop $scr 'touristOnly' $false)) {
                        try {
                            Capture-PhoneSide $PhoneSerial 'fms' $fmsPhoneInfo.Package $scr $orient $th (Join-Path $OutDir "png\$($scr.id)\$orient-$th-fms.png")
                        } catch {
                            $msg = "$($scr.id)/$orient/$th/fms : $($_.Exception.Message)"
                            $script:Failures.Add($msg); Write-Host "  FAIL: $msg"
                        }
                    }
                    try {
                        Capture-PhoneSide $PhoneSerial 'tourist' $turPhoneInfo.Package $scr $orient $th (Join-Path $OutDir "png\$($scr.id)\$orient-$th-tourist.png")
                    } catch {
                        $msg = "$($scr.id)/$orient/$th/tourist : $($_.Exception.Message)"
                        $script:Failures.Add($msg); Write-Host "  FAIL: $msg"
                    }
                }
            }
        }
    }

    if ($needWear) {
        foreach ($th in $Themes) {
            & $script:Adb -s $WearSerial shell cmd uimode night $(if ($th -eq 'dark') { 'yes' } else { 'no' }) | Out-Null
            Start-Sleep -Seconds 1
            foreach ($scr in @($allScreens | Where-Object { $_.target -in @('wear', 'watchface') })) {
                Write-Host "== $($scr.target) / round / $th / $($scr.id)"
                try {
                    Capture-WearSide $WearSerial 'fms' $fmsWearInfo.Package $fmsFaceInfo.Package $scr (Join-Path $OutDir "png\$($scr.id)\round-$th-fms.png")
                } catch {
                    $msg = "$($scr.id)/round/$th/fms : $($_.Exception.Message)"
                    $script:Failures.Add($msg); Write-Host "  FAIL: $msg"
                }
                try {
                    Capture-WearSide $WearSerial 'tourist' $turWearInfo.Package $turFaceInfo.Package $scr (Join-Path $OutDir "png\$($scr.id)\round-$th-tourist.png")
                } catch {
                    $msg = "$($scr.id)/round/$th/tourist : $($_.Exception.Message)"
                    $script:Failures.Add($msg); Write-Host "  FAIL: $msg"
                }
            }
        }
    }

    $meta = [ordered]@{
        mode         = 'device-capture'
        locale       = $Locale
        themes       = $Themes
        orientations = $Orientations
        phoneSerial  = $PhoneSerial
        wearSerial   = $WearSerial
        apks         = $apks
    }
    $manifest = Write-ComparisonPage -OutRoot $OutDir -ScreenList $allScreens -ThemeList $Themes -OrientationList $Orientations -Meta $meta
    Write-Host "visual-parity: rendered $OutDir\index.html (paired=$($manifest.counts.paired), missing=$($manifest.counts.missing))"
} catch {
    Write-Host "visual-parity: COULD NOT VERIFY ($($_.Exception.Message))"
    exit 2
} finally {
    Exit-Emulator $phoneState $installedPkgsPhone
    Exit-Emulator $wearState $installedPkgsWear
    Release-EmulatorLeases
    Remove-Item -Recurse -Force $script:TmpDir -ErrorAction SilentlyContinue
}

if ($script:Failures.Count -gt 0) {
    Write-Host "visual-parity: FAIL ($($script:Failures.Count) capture failure(s))"
    exit 1
}
Write-Host "visual-parity: PASS ($($allScreens.Count) screen(s), output at $OutDir\index.html)"
exit 0
