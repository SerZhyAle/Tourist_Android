#requires -Version 7.0
<#
.SYNOPSIS
    Reads the Tourist mark from an SVG file and turns its path data into a System.Drawing path (PRODUCT-IDENTITY 0.6/0.8
    rule 33, TOURST-0097, TOURST-0112). Dot-sourced by tools/identity/build-identity.ps1 and
    tools/store/render-store-assets.ps1, so every raster rendition is cut from the same path data as the vector ones.

.DESCRIPTION
    Read-MarkSvg returns the path data of every <path d=".."> of the file, in order, together with each path's fill and
    fill-opacity (Shapes: Data, Fill, Opacity), and the offset of its fit: the sum of every translate() on the way to the
    paths (the catalog glyph writes the S3433 fit as "translate(12 14) translate(-12 -12)", the master as "translate(0 2)";
    both read as 0, 2). Only translate() is accepted: any other transform stops the reader, so a changed drawing cannot be
    mis-read silently.

    New-MarkGraphicsPath parses SVG path data (M L H V C S Z, absolute and relative, implicit repeats) into one
    GraphicsPath with the nonzero fill rule, the SVG default, mapping each grid point (x, y) to
    (x * Scale + OffsetX, y * Scale + OffsetY).
#>

function Read-MarkSvg {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Missing mark file: $Path" }
    $text = [System.IO.File]::ReadAllText($Path)
    [xml]$xml = $text
    $defaultFill = '#FFFFFF'
    foreach ($g in @($xml.SelectNodes('//*[local-name()="g"]'))) {
        $gf = $g.GetAttribute('fill')
        if ($gf -and $gf -ne 'currentColor') { $defaultFill = $gf }
    }
    $shapes = [System.Collections.Generic.List[object]]::new()
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    foreach ($p in @($xml.SelectNodes('//*[local-name()="path"]'))) {
        $d = $p.GetAttribute('d')
        if (-not $d) { continue }
        $fill = $p.GetAttribute('fill')
        if (-not $fill -or $fill -eq 'currentColor') { $fill = $defaultFill }
        $opStr = $p.GetAttribute('fill-opacity')
        $opacity = if ($opStr) { [double]::Parse($opStr, $inv) } else { 1.0 }
        $shapes.Add([pscustomobject]@{ Data = $d; Fill = $fill; Opacity = $opacity })
    }
    if ($shapes.Count -eq 0) { throw "No <path d=..> in $Path" }
    $paths = @($shapes | ForEach-Object { $_.Data })
    $script:__dx = 0.0; $script:__dy = 0.0
    foreach ($t in [regex]::Matches($text, 'transform="([^"]+)"')) {
        $rest = [regex]::Replace($t.Groups[1].Value, 'translate\(\s*(-?[\d.]+)[\s,]+(-?[\d.]+)\s*\)', {
                param($m)
                $script:__dx += [double]::Parse($m.Groups[1].Value, [System.Globalization.CultureInfo]::InvariantCulture)
                $script:__dy += [double]::Parse($m.Groups[2].Value, [System.Globalization.CultureInfo]::InvariantCulture)
                ''
            })
        if ($rest.Trim()) { throw "Unsupported transform '$($t.Groups[1].Value)' in $Path (only translate() is read)" }
    }
    [pscustomobject]@{ Paths = $paths; Shapes = $shapes.ToArray(); FitX = $script:__dx; FitY = $script:__dy }
}

function New-MarkGraphicsPath {
    param(
        [Parameter(Mandatory)][string[]]$PathData,
        [double]$Scale = 1.0,
        [double]$OffsetX = 0.0,
        [double]$OffsetY = 0.0
    )
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $gp.FillMode = [System.Drawing.Drawing2D.FillMode]::Winding
    $map = { param([double]$x, [double]$y) New-Object System.Drawing.PointF([single]($x * $Scale + $OffsetX), [single]($y * $Scale + $OffsetY)) }
    foreach ($d in $PathData) {
        $tokens = @([regex]::Matches($d, '[MmLlHhVvCcSsZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?') | ForEach-Object { $_.Value })
        $i = 0; $cmd = ''
        $cx = 0.0; $cy = 0.0; $sx = 0.0; $sy = 0.0
        $lastC2x = $null; $lastC2y = $null
        $num = { $v = [double]::Parse($tokens[$script:__i], $inv); $script:__i++; $v }
        while ($i -lt $tokens.Count) {
            if ($tokens[$i] -match '^[A-Za-z]$') { $cmd = $tokens[$i]; $i++ }
            elseif (-not $cmd) { throw "Path data starts with a number: $d" }
            $script:__i = $i
            $rel = $cmd -ceq $cmd.ToLowerInvariant()
            switch -CaseSensitive ($cmd.ToUpperInvariant()) {
                'M' {
                    $x = & $num; $y = & $num
                    if ($rel) { $x += $cx; $y += $cy }
                    $gp.StartFigure()
                    $cx = $x; $cy = $y; $sx = $x; $sy = $y
                    $cmd = if ($rel) { 'l' } else { 'L' }   # further pairs are implicit line-tos
                    $lastC2x = $null
                }
                'L' {
                    $x = & $num; $y = & $num
                    if ($rel) { $x += $cx; $y += $cy }
                    $gp.AddLine((& $map $cx $cy), (& $map $x $y)); $cx = $x; $cy = $y; $lastC2x = $null
                }
                'H' {
                    $x = & $num; if ($rel) { $x += $cx }
                    $gp.AddLine((& $map $cx $cy), (& $map $x $cy)); $cx = $x; $lastC2x = $null
                }
                'V' {
                    $y = & $num; if ($rel) { $y += $cy }
                    $gp.AddLine((& $map $cx $cy), (& $map $cx $y)); $cy = $y; $lastC2x = $null
                }
                'C' {
                    $x1 = & $num; $y1 = & $num; $x2 = & $num; $y2 = & $num; $x = & $num; $y = & $num
                    if ($rel) { $x1 += $cx; $y1 += $cy; $x2 += $cx; $y2 += $cy; $x += $cx; $y += $cy }
                    $gp.AddBezier((& $map $cx $cy), (& $map $x1 $y1), (& $map $x2 $y2), (& $map $x $y))
                    $lastC2x = $x2; $lastC2y = $y2; $cx = $x; $cy = $y
                }
                'S' {
                    $x2 = & $num; $y2 = & $num; $x = & $num; $y = & $num
                    if ($rel) { $x2 += $cx; $y2 += $cy; $x += $cx; $y += $cy }
                    if ($null -ne $lastC2x) { $x1 = 2 * $cx - $lastC2x; $y1 = 2 * $cy - $lastC2y } else { $x1 = $cx; $y1 = $cy }
                    $gp.AddBezier((& $map $cx $cy), (& $map $x1 $y1), (& $map $x2 $y2), (& $map $x $y))
                    $lastC2x = $x2; $lastC2y = $y2; $cx = $x; $cy = $y
                }
                'Z' {
                    $gp.CloseFigure(); $cx = $sx; $cy = $sy; $lastC2x = $null
                }
                default { throw "Unsupported path command '$cmd' in: $d" }
            }
            $i = $script:__i
        }
    }
    return , $gp
}
