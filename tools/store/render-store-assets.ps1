<#
.SYNOPSIS
    Renders the Google Play listing graphics, the GitHub social preview, the page icon of Tourist and every icon of the
    watch face.

.DESCRIPTION
    docs/play/icon-512.png                    512 x 512 listing icon (Play applies its own mask, so the square is full bleed)
    docs/play/feature-graphic-1024x500.png    1024 x 500 feature graphic
    docs/github/social-preview-1280x640.png   1280 x 640 repository social preview (uploaded in the repository settings
                                              by the owner)
    site/assets/icon-512.png                  the same listing icon, the Open Graph image of the privacy pages
    site/assets/social-1280x640.png           the same social preview, the Open Graph image of the deck pages
    docs/play/watchface/icon-512.png                       512 x 512 listing icon of the watch face
    docs/play/watchface/feature-graphic-1024x500.png       its 1024 x 500 feature graphic, the captured face beside the
                                                           product name
    watchface/src/main/res/mipmap-mdpi..xxxhdpi/ic_watch_face_launcher.png
                                                           its launcher icon, 48 to 192 px

    The geometry of the first four is the one of phone/src/main/res/drawable/ic_launcher_foreground.xml: the mark of
    assets/identity/master/tourist-mark.svg (the ICON-SET glyph feature.tourist, FastMediaSorter's ic_tourist inherited by
    order S0082 - the mountain with its inner cut and the sun), its path data read from the master and drawn through
    tools/identity/svg-path.ps1 (PRODUCT-IDENTITY 0.6 rule 33, TOURST-0097), all white, centred on the 108-unit canvas
    with the grid spanning 44 units (the master's fit included; the decorated look of ICON-RENDER 0.10 section 10 item E,
    the proportion of FastMediaSorter's ic_shortcut_* icons, S0096), over the plate colour launcher_background #2E7D32,
    the day tone of FastMediaSorter's color_program_accent_green that its Tourist sub-program wears. The listing
    icon shows the whole canvas instead of the 72-unit visible circle of a launcher, so the glyph is drawn 1.5 times
    larger. The pictures carry the product name only, so one file serves every listing language (Play falls back
    to the default language's graphics).

    The watch-face half is a capture of the face itself, never a drawing of it (GOOGLE-PLAY 0.1 rule 25, S0080: Play
    rejected FastMediaSorter's drawn icon on 2026-10-18, criterion WO-G4 - the icon must accurately represent the face,
    contain nothing the face does not draw and be a centred round face touching the edges). Its single source is
    watchface/src/main/res/drawable/preview.png, one capture of the real face; every target is the capture's inscribed
    circle with transparent corners, so the round face touches each target's edges. The launcher icon and the picker
    preview of the face change with the face, so they are re-captured and re-rendered together with the store pair.

    Re-capture recipe (round emulator, interactive mode, store build): a cold-booted round Wear OS emulator at 480 x
    480 (Wear_OS_XL_Round), the store variant of the face installed (no release keys exist yet, so a locally debug-signed
    copy under temp/ is installed), dumpsys battery unplug so the face's battery bar is white, the clock set to the
    face's PREVIEW_TIME with "cmd alarm set-time <epoch millis>", no user notifications pending, the face selected with
    "am broadcast -a com.google.android.wearable.app.DEBUG_SURFACE --es operation set-watchface --es watchFaceId
    com.sza.tourist.watchface", then "adb exec-out screencap -p". The capture is converted to 24-bit RGB and saved over
    watchface/src/main/res/drawable/preview.png (the picker preview is the capture itself), then this script is re-run.
    FastMediaSorter's recipe, read-only (its play/watchface/README.md); Tourist's pass of 2026-11-15 (S0080).

    Needs Windows (System.Drawing). Run through tools/identity/build-identity.ps1, the one generator of the mark, which
    writes the master first and lists every PNG here in assets/identity/identity-manifest.json; re-run it after changing
    the glyph or the face. The PNGs are render targets, never edited. Owner decision of 2026-11-13 (store graphics
    rendered by a script); the shape of StreamsPlayer's renderer.

.PARAMETER Root
    Repository root. Defaults to two levels above this script.
#>
[CmdletBinding()]
param(
    [string]$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$background = [System.Drawing.ColorTranslator]::FromHtml('#2E7D32')
# The face's own dial colour (watchface colors.xml dial_background, FastMediaSorter's palette, S0096) behind its captures.
$faceBackground = [System.Drawing.ColorTranslator]::FromHtml('#05070C')
$name = 'Tourist'
$playDir = Join-Path $Root 'docs\play'
$githubDir = Join-Path $Root 'docs\github'
$siteAssetsDir = Join-Path $Root 'site\assets'
New-Item -ItemType Directory -Force $playDir, $githubDir, $siteAssetsDir | Out-Null

# The mark is read from the master (PRODUCT-IDENTITY 0.6 rule 33, TOURST-0097): the path data and fit of
# assets/identity/master/tourist-mark.svg, which tools/identity/build-identity.ps1 writes from the vendored ICON-SET glyph
# feature.tourist. No copy of the drawing lives here.
. (Join-Path $Root 'tools\identity\svg-path.ps1')
$mark = Read-MarkSvg -Path (Join-Path $Root 'assets\identity\master\tourist-mark.svg')

# Draws the mark the way phone and wear ic_launcher_foreground.xml draw it: centred on the 108-unit canvas, the 24 grid
# spanning 44 units, the master's fit folded in, with the canvas centre (54, 54) at ($cx, $cy); $unit is the size in
# pixels of one canvas unit. Each path of the rich master is painted in its declared fill colour and opacity over a
# subtle ambient radial glow on the #2E7D32 plate (TOURST-0112).
function Draw-Glyph {
    param([System.Drawing.Graphics]$G, [double]$cx, [double]$cy, [double]$unit)
    $k = (44.0 / 24.0) * $unit
    $glowR = [single](14.5 * $k)
    $glowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glowPath.AddEllipse([single]($cx - $glowR), [single]($cy - $glowR), [single]($glowR * 2.0), [single]($glowR * 2.0))
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb(75, 102, 187, 106)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 46, 125, 50))
    $G.FillPath($pgb, $glowPath)
    $pgb.Dispose()
    $glowPath.Dispose()

    foreach ($shape in $mark.Shapes) {
        $path = New-MarkGraphicsPath -PathData @($shape.Data) -Scale $k -OffsetX ($cx + $k * ($mark.FitX - 12.0)) -OffsetY ($cy + $k * ($mark.FitY - 12.0))
        $baseCol = [System.Drawing.ColorTranslator]::FromHtml($shape.Fill)
        $alphaByte = [int][Math]::Round($shape.Opacity * 255.0)
        $col = [System.Drawing.Color]::FromArgb($alphaByte, $baseCol.R, $baseCol.G, $baseCol.B)
        $brush = New-Object System.Drawing.SolidBrush($col)
        try {
            $G.FillPath($brush, $path)
        }
        finally {
            $brush.Dispose()
            $path.Dispose()
        }
    }
}

function New-Canvas {
    param([int]$Width, [int]$Height, [System.Drawing.Color]$Background = $background)
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($Background)
    [pscustomobject]@{ Bitmap = $bmp; Graphics = $g }
}

# The glyph on the left, the name on the right, the name's size fitted to the box it has.
function Save-Banner {
    param([int]$Width, [int]$Height, [single]$GlyphX, [single]$Unit, [single]$TextX, [single]$MaxFont, [string]$Path)
    $c = New-Canvas -Width $Width -Height $Height
    Draw-Glyph -G $c.Graphics -cx $GlyphX -cy ($Height / 2) -unit $Unit
    $box = $Width - $TextX - ($Width * 0.04)
    $size = $MaxFont
    while ($true) {
        $font = New-Object System.Drawing.Font('Segoe UI Semibold', $size, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
        if ($c.Graphics.MeasureString($name, $font).Width -le $box -or $size -le 24) { break }
        $font.Dispose()
        $size -= 2
    }
    try {
        $format = New-Object System.Drawing.StringFormat
        $format.LineAlignment = [System.Drawing.StringAlignment]::Center
        $c.Graphics.DrawString($name, $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF($TextX, 0, $box, $Height)), $format)
    }
    finally { $font.Dispose() }
    $c.Graphics.Dispose()
    $c.Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $c.Bitmap.Dispose()
}

# Listing icon, and its copy for the pages.
$icon = New-Canvas -Width 512 -Height 512
Draw-Glyph -G $icon.Graphics -cx 256 -cy 256 -unit ((512 / 108) * 1.5)
$icon.Graphics.Dispose()
$iconPath = Join-Path $playDir 'icon-512.png'
$icon.Bitmap.Save($iconPath, [System.Drawing.Imaging.ImageFormat]::Png)
$icon.Bitmap.Dispose()
$siteIconPath = Join-Path $siteAssetsDir 'icon-512.png'
Copy-Item -LiteralPath $iconPath -Destination $siteIconPath -Force

$featurePath = Join-Path $playDir 'feature-graphic-1024x500.png'
Save-Banner -Width 1024 -Height 500 -GlyphX 220 -Unit 7.85 -TextX 420 -MaxFont 120 -Path $featurePath

$socialPath = Join-Path $githubDir 'social-preview-1280x640.png'
Save-Banner -Width 1280 -Height 640 -GlyphX 275 -Unit 10.06 -TextX 525 -MaxFont 150 -Path $socialPath
# The share image of the deck pages (web.og-image), the same file; tools/site/build-site.ps1 copies it there as well.
$siteSocialPath = Join-Path $siteAssetsDir 'social-1280x640.png'
Copy-Item -LiteralPath $socialPath -Destination $siteSocialPath -Force

# The watch-face half (GOOGLE-PLAY 0.1 rule 25, S0080): every icon of the face is one capture of the face itself,
# read from watchface/src/main/res/drawable/preview.png, never a drawing of it. Every target is the capture's inscribed
# circle with transparent corners, so the round face touches the target's edges; the device screens are square with
# black corners, so the masking circle is the screen's own round mask.
$faceCapturePath = Join-Path $Root 'watchface\src\main\res\drawable\preview.png'
$watchfacePlayDir = Join-Path $playDir 'watchface'
New-Item -ItemType Directory -Force $watchfacePlayDir | Out-Null

function New-FaceMaster {
    param([string]$Path)
    $src = [System.Drawing.Bitmap]::FromFile($Path)
    $w = $src.Width
    $h = $src.Height
    $inBits = $src.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $inBytes = New-Object 'byte[]' ($inBits.Stride * $h)
    [System.Runtime.InteropServices.Marshal]::Copy($inBits.Scan0, $inBytes, 0, $inBytes.Length)
    $src.UnlockBits($inBits)
    $src.Dispose()
    $master = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $outBits = $master.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $outBytes = New-Object 'byte[]' ($outBits.Stride * $h)
    $cx = $w / 2.0
    $cy = $h / 2.0
    $radius = [Math]::Min($cx, $cy)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $i = ($y * $inBits.Stride) + (4 * $x)
            $o = ($y * $outBits.Stride) + (4 * $x)
            $dx = ($x + 0.5) - $cx
            $dy = ($y + 0.5) - $cy
            # Circle membership with a one-pixel antialiased edge: full at the face's edge, none outside it.
            $coverage = [Math]::Max(0.0, [Math]::Min(1.0, ($radius - [Math]::Sqrt($dx * $dx + $dy * $dy)) + 0.5))
            $outBytes[$o] = $inBytes[$i]
            $outBytes[$o + 1] = $inBytes[$i + 1]
            $outBytes[$o + 2] = $inBytes[$i + 2]
            $outBytes[$o + 3] = [byte]($coverage * $inBytes[$i + 3])
        }
    }
    [System.Runtime.InteropServices.Marshal]::Copy($outBytes, 0, $outBits.Scan0, $outBytes.Length)
    $master.UnlockBits($outBits)
    return $master
}

function Save-FaceIcon {
    param([System.Drawing.Bitmap]$Master, [int]$Size, [string]$Path)
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($Master, 0, 0, $Size, $Size)
    $g.Dispose()
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

$faceMaster = New-FaceMaster -Path $faceCapturePath

# The face's store pair in docs/play/watchface: the icon (the inscribed circle alone) and the feature graphic
# (the captured face 400 px wide, the product name fitted beside it - the same name-only rule as the main pair,
# one file for every listing language).
$watchfaceIconPath = Join-Path $watchfacePlayDir 'icon-512.png'
Save-FaceIcon -Master $faceMaster -Size 512 -Path $watchfaceIconPath

$watchfaceFeaturePath = Join-Path $watchfacePlayDir 'feature-graphic-1024x500.png'
$banner = New-Canvas -Width 1024 -Height 500 -Background $faceBackground
$banner.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$banner.Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$banner.Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$banner.Graphics.DrawImage($faceMaster, 20, 50, 400, 400)
$textX = 455.0
$box = 1024 - $textX - (1024 * 0.04)
$size = 120.0
while ($true) {
    $font = New-Object System.Drawing.Font('Segoe UI Semibold', $size, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    if ($banner.Graphics.MeasureString($name, $font).Width -le $box -or $size -le 24) { break }
    $font.Dispose()
    $size -= 2
}
try {
    $format = New-Object System.Drawing.StringFormat
    $format.LineAlignment = [System.Drawing.StringAlignment]::Center
    $banner.Graphics.DrawString($name, $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF($textX, 0, $box, 500)), $format)
}
finally { $font.Dispose() }
$banner.Graphics.Dispose()
$banner.Bitmap.Save($watchfaceFeaturePath, [System.Drawing.Imaging.ImageFormat]::Png)
$banner.Bitmap.Dispose()

# The face's launcher icon, one file per density, the same area of the module the manifest names.
$mipmapSizes = [ordered]@{ 'mipmap-mdpi' = 48; 'mipmap-hdpi' = 72; 'mipmap-xhdpi' = 96; 'mipmap-xxhdpi' = 144; 'mipmap-xxxhdpi' = 192 }
$launcherPaths = @()
foreach ($entry in $mipmapSizes.GetEnumerator()) {
    $dir = Join-Path $Root ("watchface\src\main\res\" + $entry.Key)
    New-Item -ItemType Directory -Force $dir | Out-Null
    $p = Join-Path $dir 'ic_watch_face_launcher.png'
    Save-FaceIcon -Master $faceMaster -Size $entry.Value -Path $p
    $launcherPaths += $p
}
$faceMaster.Dispose()

foreach ($path in @($iconPath, $featurePath, $socialPath, $siteIconPath, $siteSocialPath, $watchfaceIconPath, $watchfaceFeaturePath) + $launcherPaths) {
    $img = [System.Drawing.Image]::FromFile($path)
    Write-Host ("{0}: {1} x {2}, {3} bytes" -f $path.Substring($Root.Length + 1), $img.Width, $img.Height, (Get-Item $path).Length)
    $img.Dispose()
}
