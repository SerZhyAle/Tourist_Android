#requires -Version 7.0
<#
.SYNOPSIS
    The one generator of the Tourist mark (PRODUCT-IDENTITY 0.6/0.8 section 5, TOURST-0097, TOURST-0112, TOURST-0113):
    writes the rich master SVG, the small/mono master SVG, every rendition the repository keeps and
    assets/identity/identity-manifest.json.

.DESCRIPTION
    The mark is anchored to the ICON-SET glyph feature.tourist (the twin-peak mountain and the sun), copied by file from
    the shared library into assets/identity/glyphs/ and pinned below by SHA-256, over the plate #2E7D32
    (launcher_background of both modules, checked here). In one run this script:

    1. checks the pins of every vendored glyph (the mark's and the ones the help pages show, CONTEXT-HELP 0.6 item R);
    2. writes the small/mono master assets/identity/master/tourist-mark-small.svg (PRODUCT-IDENTITY section 2: the flat
       24-unit silhouette of feature.tourist) and the rich full master assets/identity/master/tourist-mark.svg (rule 33:
       defined as code on the same 24-unit grid and fit, with 3D shaded/sunlit mountain facets, snow-capped summits,
       beveled plinth and drop shadow, inner alpine valley with foreground foothills and a winding golden trail, and a
       layered warm golden sun with corona rings);
    3. writes the vector renditions from the masters: both main launcher foregrounds (from master.svg) and monochrome
       layers (from master.small/mono) plus their mipmap-anydpi-v26 adaptive-icon XMLs (app.launcher, app.wear), both
       debug launcher foregrounds and badged monochrome layers plus their mipmap-anydpi-v26 adaptive-icon overlays
       (TOURST-0113, PRODUCT-IDENTITY 0.8 rules 5, 23 and 28), both status-bar icons from master.small (app.notification),
       and the round-plated SVG that is the help pages' head picture and favicon and the site's favicon (help.head,
       web.favicon-svg, rule 37);
    4. runs tools/store/render-store-assets.ps1 (the PNGs, cut from the master's path data, and the watch face's captures)
       and tools/ui/generate-splash-brand.ps1 (the splash, whose mark is read from the master);
    5. writes the manifest: master.svg, master.small, master.mono, every rendition with its surface, size and SHA-256, and
       the captured images of rule 16 as other.<name> rows with their source and licence.

    -Check runs the same steps and fails when any output changed: a rerun on an unchanged master must change no byte
    (rung 3). The reference checker then proves the manifest against the files:
        pwsh -NoProfile -File P:\Contracts\product-identity\reference\Test-ProductIdentity.ps1 -RepoRoot .

    Exit codes: 0 written (or, under -Check, nothing changed); 1 a step failed or -Check found a changed file; 2 could not
    run (a vendored glyph is missing or its pin does not hold).
#>
[CmdletBinding()]
param(
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$inv = [System.Globalization.CultureInfo]::InvariantCulture
. (Join-Path $PSScriptRoot 'svg-path.ps1')

$generatorCommand = 'pwsh -NoProfile -File tools/identity/build-identity.ps1'
$background = '#2E7D32'
$debugBadgeColor = '#FFF3821D' # PRODUCT-IDENTITY 0.8 family.debug.hue (#F3821D)
$debugBadgeCx = 36.5           # 146 / 4 on the 432-unit grid -> 36.5 dp on the 108 dp adaptive canvas
$debugBadgeCy = 36.5
$debugBadgeR = 4.0             # 16 / 4 on the 432-unit grid -> 4 dp radius
$masterRel = 'assets/identity/master/tourist-mark.svg'
$smallMasterRel = 'assets/identity/master/tourist-mark-small.svg'
$manifestRel = 'assets/identity/identity-manifest.json'
$catalogGlyphs = 'P:\Contracts\iconography\glyphs'

# The vendored ICON-SET drawings (copied by file from the catalog's iconography/glyphs, never redrawn). feature.tourist is
# the mark; the others are the glyphs the help pages show beside an element's name (CONTEXT-HELP 0.6 item R).
$glyphPins = [ordered]@{
    'feature.tourist'   = '022cd1924eb8a8cad0dbcb1164e4c92b13a21672d4e60b1b3f3c489d309be63f'
    'feature.compass'   = '0651528639e2254710edaeb3f445babeaea682812e4b3617298065eb3faa637f'
    'camera.flash'      = 'a42ad23493332d25e5740133214a1e3f5a06ae6594dc1f54042f19feecc8a9a0'
    'feature.sos'       = '587aa14a2a1cbc62ebd0a3b40b248983ef0307eec3ad7b07c7e3e80e9ebfbb7c'
    'feature.stopwatch' = '1fee2eb3f4253bd1c620e9027d3379104b2174c7225fa85d7448ada614163980'
    'app.settings'      = '0f527bd938c6c5cbfd2c7d544dcb9ee38ba5ea1287491ac7e2b1d4bf2c2df7de'
    'app.help'          = 'fb1e2fa9efb662d3bd3dfe513b28f96b8aea2c1bc989e281f2093e8b2631174a'
    'action.reset'      = '98352e91f6679aa022aed1c139eede396f8daa59042867510c93d41b35058d57'
    'content.map'       = 'fc451ac78af2a07199d5fe8aea8e507296549f2ac8c105924811e276bca197fe'
    'action.share'      = 'bd2d4c1601b79c8069fcc0dfaabed52784489a6783e0d62d950044331cbf9301'
    'app.info'          = 'bee8e268059d56aeda5b1c0c64f186c24809c9407301a81f5a76a5cccff14b14'
}

function Get-Sha([string]$Rel) { (Get-FileHash -LiteralPath (Join-Path $root $Rel) -Algorithm SHA256).Hash.ToLowerInvariant() }
function Write-Text([string]$Rel, [string]$Text) {
    $full = Join-Path $root $Rel
    $dir = Split-Path -Parent $full
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $normal = ($Text -replace "`r`n", "`n").TrimEnd("`n") + "`n"
    [System.IO.File]::WriteAllText($full, $normal, $utf8NoBom)
}
function Format-Num([double]$v) { $v.ToString('0.#######', $inv) }
function Get-Rel([string]$Full) { [System.IO.Path]::GetRelativePath($root, $Full).Replace('\', '/') }

# ---- 1. the pins --------------------------------------------------------------------------------------------------
foreach ($id in $glyphPins.Keys) {
    $rel = "assets/identity/glyphs/$id.svg"
    if (-not (Test-Path -LiteralPath (Join-Path $root $rel))) { Write-Error "build-identity: $rel is missing; copy it from $catalogGlyphs" -ErrorAction Continue; exit 2 }
    $sha = Get-Sha $rel
    if ($sha -ne $glyphPins[$id]) { Write-Error "build-identity: $rel hashes to $sha, the pin is $($glyphPins[$id]); re-vendor it from the catalog and move the pin in the same edit" -ErrorAction Continue; exit 2 }
    $catalogFile = Join-Path $catalogGlyphs "$id.svg"
    if ((Test-Path -LiteralPath $catalogFile) -and ((Get-FileHash -LiteralPath $catalogFile -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sha)) {
        Write-Host "NOTE  the catalog's $id.svg differs from the vendored copy: the library moved; re-vendor it and move the pin"
    }
}

foreach ($module in 'phone', 'wear') {
    $colors = [System.IO.File]::ReadAllText((Join-Path $root "$module/src/main/res/values/colors.xml"))
    $m = [regex]::Match($colors, '<color name="launcher_background">#(?:FF)?([0-9A-Fa-f]{6})</color>')
    if (-not $m.Success -or ('#' + $m.Groups[1].Value.ToUpperInvariant()) -ne $background) {
        Write-Error "build-identity: $module launcher_background is not $background (master.background); change both together" -ErrorAction Continue; exit 1
    }
}

# Every file this run writes or lists, hashed before and after for -Check.
$outputs = New-Object System.Collections.Generic.List[string]
$before = @{}
function Register-Output([string]$Rel) {
    if (-not $outputs.Contains($Rel)) {
        $outputs.Add($Rel)
        $full = Join-Path $root $Rel
        $before[$Rel] = if (Test-Path -LiteralPath $full) { Get-Sha $Rel } else { '' }
    }
}

# ---- 2. the masters (small/mono and rich full master) -------------------------------------------------------------
$glyph = Read-MarkSvg -Path (Join-Path $root 'assets/identity/glyphs/feature.tourist.svg')
$fit = 'translate(' + (Format-Num $glyph.FitX) + ' ' + (Format-Num $glyph.FitY) + ')'

# 2a. Small and mono form (PRODUCT-IDENTITY section 2): the flat 24-unit feature.tourist silhouette for notifications and
# Android 13+ themed monochrome launcher icons.
$smallPathLines = ($glyph.Paths | ForEach-Object { "    <path d=`"$_`"/>" }) -join "`n"
Register-Output $smallMasterRel
Write-Text $smallMasterRel @"
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <!-- The Tourist small and mono mark (PRODUCT-IDENTITY 0.8 section 2, TOURST-0112): the ICON-SET glyph feature.tourist,
       copied by file into assets/identity/glyphs/, painted white on its 24 grid. Written by
       $generatorCommand; never edit by hand. -->
  <g transform="$fit" fill="#FFFFFF">
$smallPathLines
  </g>
</svg>
"@
$smallMark = Read-MarkSvg -Path (Join-Path $root $smallMasterRel)

# 2b. Rich full master (PRODUCT-IDENTITY rule 33, TOURST-0112): defined as code on the same 24-unit grid and translate(0 2)
# fit, decomposing the exact outer and inner contours of feature.tourist into 3D shaded/sunlit mountain facets, snow summit
# caps, a beveled foundation plinth with drop shadow, an inner alpine valley with foreground foothills and a winding golden
# trail, and a warm layered golden sun at (19, 6).
function Get-CirclePath([double]$Cx, [double]$Cy, [double]$R) {
    $f = { param([double]$v) $v.ToString('0.###', $inv) }
    $k = 0.55228475 * $R
    $x0 = & $f ($Cx - $R); $x1 = & $f ($Cx + $R); $cxS = & $f $Cx
    $y0 = & $f ($Cy - $R); $y1 = & $f ($Cy + $R); $cyS = & $f $Cy
    $kx0 = & $f ($Cx - $k); $kx1 = & $f ($Cx + $k)
    $ky0 = & $f ($Cy - $k); $ky1 = & $f ($Cy + $k)
    "M$cxS,$y0 C$kx1,$y0 $x1,$ky0 $x1,$cyS C$x1,$ky1 $kx1,$y1 $cxS,$y1 C$kx0,$y1 $x0,$ky1 $x0,$cyS C$x0,$ky0 $kx0,$y0 $cxS,$y0 Z"
}

$masterShapes = @(
    # Sun outer halo ring, middle corona, main golden disc (r=3 at (19, 6)) and warm sunlit core
    [pscustomobject]@{ Fill = '#FFE082'; Opacity = 0.22; Data = (Get-CirclePath 19.0 6.0 4.2) }
    [pscustomobject]@{ Fill = '#FFD54F'; Opacity = 0.40; Data = (Get-CirclePath 19.0 6.0 3.5) }
    [pscustomobject]@{ Fill = '#FFCA28'; Opacity = 1.00; Data = (Get-CirclePath 19.0 6.0 3.0) }
    [pscustomobject]@{ Fill = '#FFF8E1'; Opacity = 1.00; Data = (Get-CirclePath 18.85 5.85 2.1) }

    # Drop shadow and lower 3D bevel plinth beneath the mountain base (y=16.5)
    [pscustomobject]@{ Fill = '#0B2E0E'; Opacity = 0.50; Data = 'M14,6.75 L10.25,11.75 L8,9.25 L1.75,17.25 H22.25 L14,6.75 Z' }
    [pscustomobject]@{ Fill = '#81C784'; Opacity = 1.00; Data = 'M2,16.5 H22 L21.55,16.95 H2.45 Z' }

    # Solid outer mountain base (prevents anti-aliasing seams between adjacent slope quads)
    [pscustomobject]@{ Fill = '#FFFFFF'; Opacity = 1.00; Data = 'M14,6 L10.25,11 L8,8.5 L2,16.5 H22 L14,6 Z' }

    # 5-quad bevel decomposition of the outer mountain frame A(2,16.5)-B(8,8.5)-C(10.25,11)-D(14,6)-E(22,16.5)
    [pscustomobject]@{ Fill = '#B9E2BC'; Opacity = 1.00; Data = 'M2,16.5 L8,8.5 L8.55,11.55 L6.25,14.55 Z' }
    [pscustomobject]@{ Fill = '#EFF8F0'; Opacity = 1.00; Data = 'M8,8.5 L10.25,11 L10.75,14.17 L8.5,11.5 Z' }
    [pscustomobject]@{ Fill = '#FFFFFF'; Opacity = 1.00; Data = 'M8,8.5 L6.45,10.55 L7.55,10.25 L8.3,10.9 L9.35,10.0 Z' }
    [pscustomobject]@{ Fill = '#81C784'; Opacity = 0.55; Data = 'M10.25,11 L10.75,14.17 L9.85,13.1 L9.65,10.35 Z' }
    [pscustomobject]@{ Fill = '#C8E6C9'; Opacity = 1.00; Data = 'M10.25,11 L14,6 L14.04,9.67 L10.75,14.17 Z' }
    [pscustomobject]@{ Fill = '#F1F8E9'; Opacity = 1.00; Data = 'M14,6 L11.75,9.0 L12.9,8.55 L14.02,9.67 Z' }
    [pscustomobject]@{ Fill = '#FFFFFF'; Opacity = 1.00; Data = 'M14,6 L22,16.5 L17.75,14.5 L14,9.67 Z' }
    [pscustomobject]@{ Fill = '#E2F2E3'; Opacity = 1.00; Data = 'M2,16.5 L6.25,14.5 H17.75 L22,16.5 Z' }
    [pscustomobject]@{ Fill = '#FFFFFF'; Opacity = 1.00; Data = 'M4.35,15.4 L6.25,14.5 H17.75 L19.65,15.4 Z' }

    # Inner alpine valley a(6.25,14.5)-b(8.5,11.5)-c(10.75,14.17)-d(14,9.67)-e(17.75,14.5): forest slopes, foothills & trail
    [pscustomobject]@{ Fill = '#154C19'; Opacity = 1.00; Data = 'M14,9.67 L17.75,14.5 H6.25 L8.5,11.5 L10.75,14.17 L14,9.67 Z' }
    [pscustomobject]@{ Fill = '#256E2A'; Opacity = 1.00; Data = 'M8.5,11.5 L10.75,14.17 L10.75,14.5 H8.5 Z' }
    [pscustomobject]@{ Fill = '#358A3A'; Opacity = 1.00; Data = 'M14,9.67 L17.75,14.5 H14 Z' }
    [pscustomobject]@{ Fill = '#43A047'; Opacity = 1.00; Data = 'M7.5,14.5 L10.05,13.2 L12.35,13.95 L14.85,12.65 L17.75,14.5 Z' }
    [pscustomobject]@{ Fill = '#66BB6A'; Opacity = 1.00; Data = 'M14.85,12.65 L17.75,14.5 H14.35 Z' }
    [pscustomobject]@{ Fill = '#FFE082'; Opacity = 0.95; Data = 'M11.15,14.5 C11.45,13.9 12.75,13.65 13.05,13.0 C13.3,12.45 12.85,12.0 13.55,11.2 C13.25,11.95 13.95,12.35 13.75,13.05 C13.55,13.7 12.45,14.0 12.25,14.5 Z' }
)

$masterPathLines = ($masterShapes | ForEach-Object {
    $opAttr = if ($_.Opacity -lt 0.999) { " fill-opacity=`"$(Format-Num $_.Opacity)`"" } else { '' }
    "    <path fill=`"$($_.Fill)`"$opAttr d=`"$($_.Data)`"/>"
}) -join "`n"
Register-Output $masterRel
Write-Text $masterRel @"
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <!-- The Tourist mark (PRODUCT-IDENTITY 0.8 rules 1 and 33, TOURST-0097, TOURST-0112): the twin-peak mountain and sun
       anchored to the ICON-SET glyph feature.tourist in assets/identity/glyphs/, dressed with 3D alpine facets, snow
       summit caps, inner valley foothills and trail, and a warm layered golden sun over master.background $background.
       Written by $generatorCommand; never edit by hand. -->
  <g transform="$fit">
$masterPathLines
  </g>
</svg>
"@
$mark = Read-MarkSvg -Path (Join-Path $root $masterRel)

# ---- 3. the vector renditions -------------------------------------------------------------------------------------
function Get-AndroidPaths([object[]]$Shapes, [string]$Indent) {
    ($Shapes | ForEach-Object {
        $fillColor = if ($_.Fill -match '^#[0-9A-Fa-f]{6}$') { '#FF' + $_.Fill.Substring(1).ToUpperInvariant() } else { $_.Fill.ToUpperInvariant() }
        $alphaAttr = if ($_.Opacity -lt 0.999) { "`n$Indent    android:fillAlpha=`"$(Format-Num $_.Opacity)`"" } else { '' }
        "$Indent<path`n$Indent    android:fillColor=`"$fillColor`"$alphaAttr`n$Indent    android:pathData=`"$($_.Data)`"/>"
    }) -join "`n"
}
$fitAttrs = ''
if ($mark.FitX -ne 0) { $fitAttrs += "`n            android:translateX=`"$(Format-Num $mark.FitX)`"" }
if ($mark.FitY -ne 0) { $fitAttrs += "`n            android:translateY=`"$(Format-Num $mark.FitY)`"" }

$launcher = @"
<?xml version="1.0" encoding="utf-8"?>
<!--
    Generated by $generatorCommand (TOURST-0097, TOURST-0112) from $masterRel; never edit by hand.
    The launcher foreground (PRODUCT-IDENTITY app.launcher and app.wear): the rich Tourist mark, its 24 grid spanning 44 of
    the 108 canvas units, centred - the proportion of FastMediaSorter's ic_shortcut_* adaptive icons (S0096) - so the
    launcher's mask shapes the plate launcher_background ($background).
-->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <group
        android:pivotX="12"
        android:pivotY="12"
        android:scaleX="0.4074074"
        android:scaleY="0.4074074">
        <group$fitAttrs>
$(Get-AndroidPaths $mark.Shapes '            ')
        </group>
    </group>
</vector>
"@
foreach ($rel in 'phone/src/main/res/drawable/ic_launcher_foreground.xml', 'wear/src/main/res/drawable/ic_launcher_foreground.xml') {
    Register-Output $rel; Write-Text $rel $launcher
}

$markSpanDp = 44.0
$markScale = Format-Num ($markSpanDp / 24.0)
$markOffset = Format-Num ((108.0 - $markSpanDp) / 2.0)
$badgeCxStr = Format-Num $debugBadgeCx
$badgeCyStr = Format-Num $debugBadgeCy
$badgeRStr = Format-Num $debugBadgeR
$badgeLeft = Format-Num ($debugBadgeCx - $debugBadgeR)
$badgeRight = Format-Num ($debugBadgeCx + $debugBadgeR)
$debugBadgePath = "M$badgeLeft,$badgeCyStr A$badgeRStr,$badgeRStr 0 1,0 $badgeRight,$badgeCyStr A$badgeRStr,$badgeRStr 0 1,0 $badgeLeft,$badgeCyStr Z"

$mainLauncherMonochrome = @"
<?xml version="1.0" encoding="utf-8"?>
<!--
    Generated by $generatorCommand (TOURST-0112) from $smallMasterRel; never edit by hand.
    The launcher monochrome layer (API 33+ themed icons, ICON-RENDER section 3 rule 9; app.launcher and app.wear): the flat
    24-unit feature.tourist silhouette at 44 of 108 dp.
-->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:translateX="$markOffset"
        android:translateY="$markOffset"
        android:scaleX="$markScale"
        android:scaleY="$markScale">
        <group$fitAttrs>
$(Get-AndroidPaths $smallMark.Shapes '            ')
        </group>
    </group>
</vector>
"@
$mainAdaptiveIcon = @"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
"@
foreach ($module in 'phone', 'wear') {
    $monoRel = "$module/src/main/res/drawable/ic_launcher_monochrome.xml"
    $iconRel = "$module/src/main/res/mipmap-anydpi-v26/ic_launcher.xml"
    $roundRel = "$module/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml"
    Register-Output $monoRel; Write-Text $monoRel $mainLauncherMonochrome
    Register-Output $iconRel; Write-Text $iconRel $mainAdaptiveIcon
    Register-Output $roundRel; Write-Text $roundRel $mainAdaptiveIcon
}

function Get-DebugLauncherVector([object[]]$Shapes, [string]$SourceRel, [string]$BadgeFill, [string]$RoleNote) {
    @"
<?xml version="1.0" encoding="utf-8"?>
<!--
    Generated by $generatorCommand (TOURST-0112, TOURST-0113) from $SourceRel; never edit by hand.
    $RoleNote
-->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:translateX="$markOffset"
        android:translateY="$markOffset"
        android:scaleX="$markScale"
        android:scaleY="$markScale">
        <group$fitAttrs>
$(Get-AndroidPaths $Shapes '            ')
        </group>
    </group>
    <path
        android:fillColor="$BadgeFill"
        android:pathData="$debugBadgePath"/>
</vector>
"@
}

$debugLauncherForeground = Get-DebugLauncherVector $mark.Shapes $masterRel $debugBadgeColor `
    "The debug launcher foreground (PRODUCT-IDENTITY 0.8 rules 5, 23 and 28; app.launcher and app.wear): the unchanged master`n    mark at 44 of 108 dp plus the orange (#F3821D) debug corner badge disc at ($badgeCxStr, $badgeCyStr) dp, radius $badgeRStr dp, with no letters."
$debugLauncherMonochrome = Get-DebugLauncherVector $smallMark.Shapes $smallMasterRel '#FFFFFFFF' `
    "The debug launcher monochrome layer (API 33+ themed icons, ICON-RENDER section 3 rule 9): the small/mono mark`n    silhouette at 44 of 108 dp plus the debug corner badge disc at ($badgeCxStr, $badgeCyStr) dp, radius $badgeRStr dp."
$debugAdaptiveIcon = @"
<?xml version="1.0" encoding="utf-8"?>
<!--
    Generated by $generatorCommand (TOURST-0113); never edit by hand.
    Debug adaptive launcher icon: keeps the main plate ($background) and swaps in the badged debug foreground and monochrome layers.
-->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
"@
foreach ($module in 'phone', 'wear') {
    $fgRel = "$module/src/debug/res/drawable/ic_launcher_foreground.xml"
    $monoRel = "$module/src/debug/res/drawable/ic_launcher_monochrome.xml"
    $iconRel = "$module/src/debug/res/mipmap-anydpi-v26/ic_launcher.xml"
    $roundRel = "$module/src/debug/res/mipmap-anydpi-v26/ic_launcher_round.xml"
    Register-Output $fgRel; Write-Text $fgRel $debugLauncherForeground
    Register-Output $monoRel; Write-Text $monoRel $debugLauncherMonochrome
    Register-Output $iconRel; Write-Text $iconRel $debugAdaptiveIcon
    Register-Output $roundRel; Write-Text $roundRel $debugAdaptiveIcon
}

$notificationFit = ''
if ($smallMark.FitX -ne 0) { $notificationFit += "`n        android:translateX=`"$(Format-Num $smallMark.FitX)`"" }
if ($smallMark.FitY -ne 0) { $notificationFit += "`n        android:translateY=`"$(Format-Num $smallMark.FitY)`"" }
$notification = @"
<?xml version="1.0" encoding="utf-8"?>
<!--
    Generated by $generatorCommand (TOURST-0097) from $masterRel; never edit by hand.
    The status-bar icon of every notification (PRODUCT-IDENTITY 0.5 app.notification): the mark's silhouette in its 24 grid.
    Never add a tint: a theme attribute cannot resolve outside the app theme, and posting then throws. The system renders it
    as an alpha silhouette, so the white fill is the shape rather than the colour.
-->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <group$notificationFit>
$(Get-AndroidPaths $smallMark.Shapes '        ')
    </group>
</vector>
"@
foreach ($rel in 'phone/src/main/res/drawable/ic_notification.xml', 'wear/src/main/res/drawable/ic_notification_app_logo.xml') {
    Register-Output $rel; Write-Text $rel $notification
}

# The round-plated mark: the help pages' head picture and favicon, and the site's favicon (rule 37: cut from the master,
# never from the mono form). The mark sits on its #2E7D32 plate so a page in either theme shows it clearly (rule 28);
# the 24-unit grid spans 0.6 of the plate.
$plated = @"
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="12" fill="$background"/>
  <g transform="translate(4.8 4.8) scale(0.6) $fit">
$masterPathLines
  </g>
</svg>
"@
foreach ($rel in 'phone/src/main/assets/help/tourist-mark.svg', 'site/help/tourist-mark.svg', 'site/assets/favicon.svg') {
    Register-Output $rel; Write-Text $rel $plated
}

# ---- 4. the raster renditions and the splash ----------------------------------------------------------------------
$rasterOutputs = @('docs/play/icon-512.png', 'docs/play/feature-graphic-1024x500.png', 'docs/github/social-preview-1280x640.png',
    'site/assets/icon-512.png', 'site/assets/social-1280x640.png', 'docs/play/watchface/icon-512.png',
    'docs/play/watchface/feature-graphic-1024x500.png')
$rasterOutputs += @('mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi' | ForEach-Object { "watchface/src/main/res/mipmap-$_/ic_watch_face_launcher.png" })
foreach ($rel in $rasterOutputs) { Register-Output $rel }
$splashFiles = @(Get-ChildItem -LiteralPath (Join-Path $root 'phone/src/main/res') -Directory -Filter 'drawable*' |
        Sort-Object Name -Culture $inv | ForEach-Object { Join-Path $_.FullName 'ic_splash_app_brand.xml' } |
        Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Get-Rel $_ })
foreach ($rel in $splashFiles) { Register-Output $rel }

& pwsh -NoProfile -File (Join-Path $root 'tools/store/render-store-assets.ps1') -Root $root | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Error "build-identity: render-store-assets.ps1 exited $LASTEXITCODE" -ErrorAction Continue; exit 1 }
& pwsh -NoProfile -File (Join-Path $root 'tools/ui/generate-splash-brand.ps1') | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Error "build-identity: generate-splash-brand.ps1 exited $LASTEXITCODE" -ErrorAction Continue; exit 1 }

# ---- 5. the manifest ----------------------------------------------------------------------------------------------
$rows = New-Object System.Collections.Generic.List[object]
function Add-Row([string]$Surface, [string]$Rel, [string]$Source = '', [string]$Licence = '') {
    if (-not (Test-Path -LiteralPath (Join-Path $root $Rel))) { throw "rendition missing after the run: $Rel" }
    $rows.Add([pscustomobject]@{ Surface = $Surface; Path = $Rel; Source = $Source; Licence = $Licence })
}
Add-Row 'app.launcher' 'phone/src/main/res/drawable/ic_launcher_foreground.xml'
Add-Row 'app.launcher' 'phone/src/main/res/drawable/ic_launcher_monochrome.xml'
Add-Row 'app.launcher' 'phone/src/debug/res/drawable/ic_launcher_foreground.xml'
Add-Row 'app.launcher' 'phone/src/debug/res/drawable/ic_launcher_monochrome.xml'
Add-Row 'app.wear' 'wear/src/main/res/drawable/ic_launcher_foreground.xml'
Add-Row 'app.wear' 'wear/src/main/res/drawable/ic_launcher_monochrome.xml'
Add-Row 'app.wear' 'wear/src/debug/res/drawable/ic_launcher_foreground.xml'
Add-Row 'app.wear' 'wear/src/debug/res/drawable/ic_launcher_monochrome.xml'
Add-Row 'app.notification' 'phone/src/main/res/drawable/ic_notification.xml'
Add-Row 'app.notification' 'wear/src/main/res/drawable/ic_notification_app_logo.xml'
foreach ($rel in $splashFiles) { Add-Row 'app.splash' $rel }
Add-Row 'play.icon' 'docs/play/icon-512.png'
Add-Row 'play.feature-graphic' 'docs/play/feature-graphic-1024x500.png'
Add-Row 'github.social-preview' 'docs/github/social-preview-1280x640.png'
Add-Row 'web.og-image' 'site/assets/social-1280x640.png'
Add-Row 'site.identity' 'site/assets/icon-512.png'
Add-Row 'web.favicon-svg' 'site/assets/favicon.svg'
Add-Row 'web.favicon-svg' 'phone/src/main/assets/help/tourist-mark.svg'
Add-Row 'web.favicon-svg' 'site/help/tourist-mark.svg'
Add-Row 'help.head' 'phone/src/main/assets/help/tourist-mark.svg'
Add-Row 'help.head' 'site/help/tourist-mark.svg'
Add-Row 'hub.card' 'docs/play/icon-512.png'

$licence = 'MIT, the owner''s own work (LICENSE)'
$faceSource = 'a capture of the watch face itself (GOOGLE-PLAY rule 25, PRODUCT-IDENTITY rule 4): watchface/src/main/res/drawable/preview.png, cut by tools/store/render-store-assets.ps1'
Add-Row 'other.watchface-icon' 'docs/play/watchface/icon-512.png' $faceSource $licence
Add-Row 'other.watchface-feature-graphic' 'docs/play/watchface/feature-graphic-1024x500.png' $faceSource $licence
foreach ($d in 'mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi') { Add-Row 'other.watchface-launcher' "watchface/src/main/res/mipmap-$d/ic_watch_face_launcher.png" $faceSource $licence }
Add-Row 'other.watchface-preview' 'watchface/src/main/res/drawable/preview.png' 'an emulator capture of the store variant of the face, the picker preview and the source of every face icon (render-store-assets.ps1, re-capture recipe)' $licence
$shotSource = 'an emulator capture of the store variant, 2026-11-13, London geo fix, no account (docs/README.md)'
foreach ($dir in 'docs/play/screenshots/watchface', 'docs/play/screenshots/phone', 'docs/play/screenshots/wear', 'site/assets/shots') {
    $full = Join-Path $root $dir
    if (-not (Test-Path -LiteralPath $full)) { continue }
    $surface = switch ($dir) { 'docs/play/screenshots/watchface' { 'other.watchface-screenshot' } 'site/assets/shots' { 'other.site-screenshot' } default { 'other.play-screenshot' } }
    $source = if ($dir -eq 'site/assets/shots') { "$shotSource, copied from docs/play/screenshots by tools/site/build-site.ps1" } else { $shotSource }
    Get-ChildItem -LiteralPath $full -Recurse -File -Filter '*.png' | Sort-Object { Get-Rel $_.FullName } -Culture $inv |
        ForEach-Object { Add-Row $surface (Get-Rel $_.FullName) $source $licence }
}

function Get-PngSize([string]$Rel) {
    $b = [System.IO.File]::ReadAllBytes((Join-Path $root $Rel))
    $w = ([int]$b[16] -shl 24) -bor ([int]$b[17] -shl 16) -bor ([int]$b[18] -shl 8) -bor [int]$b[19]
    $h = ([int]$b[20] -shl 24) -bor ([int]$b[21] -shl 16) -bor ([int]$b[22] -shl 8) -bor [int]$b[23]
    @($w, $h)
}

$renditions = foreach ($row in $rows) {
    $format = [System.IO.Path]::GetExtension($row.Path).TrimStart('.').ToLowerInvariant()
    $entry = [ordered]@{ surface = $row.Surface; path = $row.Path; format = $format }
    if ($format -eq 'png') { $size = Get-PngSize $row.Path; $entry.width = $size[0]; $entry.height = $size[1] }
    $entry.sha256 = Get-Sha $row.Path
    if ($row.Source) { $entry.source = $row.Source; $entry.licence = $row.Licence }
    $entry
}
$manifest = [ordered]@{
    schemaVersion = 1
    product       = 'Tourist'
    family        = $null
    master        = [ordered]@{
        svg        = $masterRel
        small      = $smallMasterRel
        mono       = $smallMasterRel
        background = $background
        sha256     = (Get-Sha $masterRel)
    }
    generator     = $generatorCommand
    renditions    = @($renditions)
}
Register-Output $manifestRel
Write-Text $manifestRel (($manifest | ConvertTo-Json -Depth 6) + "`n")

$changed = @($outputs | Where-Object { $before[$_] -ne (Get-Sha $_) })
if ($Check) {
    if ($changed.Count -gt 0) {
        foreach ($c in $changed) { Write-Host "CHANGED  $c" }
        Write-Host "build-identity: FAIL ($($changed.Count) of $($outputs.Count) output(s) changed on a rerun)"
        exit 1
    }
    Write-Host "build-identity: PASS (rerun changed no byte of $($outputs.Count) output(s); $($rows.Count) manifest row(s))"
    exit 0
}
foreach ($c in $changed) { Write-Host "written  $c" }
Write-Host "build-identity: written ($($outputs.Count) output(s), $($changed.Count) changed; $($rows.Count) manifest row(s))"
exit 0
