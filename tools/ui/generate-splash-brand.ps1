#requires -Version 7.0
<#
.SYNOPSIS
    Generate the splash brand drawable for every locale that declares `splash_slogan`.

.DESCRIPTION
    TOURST-0099 (by analogy with FastMediaSorter S1706). The API-31 splash centre content is a
    vector drawable, so the slogan is baked into contours and a separate drawable is produced per
    locale. This script is the only writer of `ic_splash_app_brand.xml` and its `drawable-<locale>`
    variants. The mark's path data is read from the master `assets/identity/master/tourist-mark.svg`
    (PRODUCT-IDENTITY rule 33, TOURST-0097); `tools/identity/build-identity.ps1` runs this script and lists
    the drawables as the `app.splash` renditions.

.PARAMETER Check
    Compare only. Report what would change and exit 1 instead of writing.

.PARAMETER FontPath
    Optional path to the wordmark TrueType font. Defaults to the repo-local
    assets/identity/font/Manrope-ExtraBold.ttf, or Windows Segoe UI Bold as a fallback.

.OUTPUTS
    Exit 0 - drawables generated, or already in sync under -Check.
    Exit 1 - a slogan does not fit the mask circle, or -Check found a divergence.
    Exit 2 - could not verify: python with fontTools missing, resource root, font or master absent.
#>
[CmdletBinding()]
param(
    [switch]$Check,
    [string]$FontPath
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$resRoot = Join-Path $repoRoot 'phone/src/main/res'
$generator = Join-Path $PSScriptRoot 'splash_brand_gen.py'

if (-not $FontPath) {
    $candidatesFont = @(
        (Join-Path $repoRoot 'assets/identity/font/Manrope-ExtraBold.ttf'),
        (Join-Path $env:WINDIR 'Fonts\segoeuib.ttf')
    )
    $FontPath = $candidatesFont | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}

if (-not (Test-Path -LiteralPath $resRoot)) {
    Write-Error "generate-splash-brand: resource root not found: $resRoot" -ErrorAction Continue
    exit 2
}
if (-not $FontPath -or -not (Test-Path -LiteralPath $FontPath)) {
    Write-Error "generate-splash-brand: wordmark font not found" -ErrorAction Continue
    exit 2
}

$pythonCandidates = [System.Collections.Generic.List[string]]::new()
$venvPy = Join-Path $repoRoot '.venv/Scripts/python.exe'
if (Test-Path -LiteralPath $venvPy) { $pythonCandidates.Add($venvPy) }
foreach ($cmdName in @('python', 'py')) {
    foreach ($cmd in @(Get-Command $cmdName -CommandType Application -All -ErrorAction SilentlyContinue)) {
        $src = $cmd.Source
        if ($src -and ($src -notmatch '\\WindowsApps\\') -and (Test-Path -LiteralPath $src) -and -not $pythonCandidates.Contains($src)) {
            $pythonCandidates.Add($src)
        }
    }
}

$pythonExe = $null
foreach ($candidate in $pythonCandidates) {
    & $candidate -c 'import fontTools' 2>$null
    if ($LASTEXITCODE -eq 0) { $pythonExe = $candidate; break }
}
if (-not $pythonExe) {
    Write-Error ('generate-splash-brand: no python with fontTools found (tried: {0})' -f ($pythonCandidates -join ', ')) -ErrorAction Continue
    exit 2
}

$markPath = Join-Path $repoRoot 'assets/identity/master/tourist-mark.svg'
if (-not (Test-Path -LiteralPath $markPath)) {
    Write-Error "generate-splash-brand: the master $markPath is missing; run tools/identity/build-identity.ps1" -ErrorAction Continue
    exit 2
}

$genArgs = @($generator, '--res-root', $resRoot, '--font', $FontPath, '--mark', $markPath)
if ($Check) { $genArgs += '--check' }

& $pythonExe @genArgs
if ($LASTEXITCODE -ne 0) {
    Write-Error 'generate-splash-brand: failed (see output above)' -ErrorAction Continue
    exit 1
}
exit 0
