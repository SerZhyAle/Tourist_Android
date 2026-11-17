#requires -Version 7.0
<#
.SYNOPSIS
    Build debug APKs of the phone app, the watch app and the watch face, then copy them to the Drive folder.

.DESCRIPTION
    One Gradle call (--no-daemon: sessions share this machine and a stopped shared daemon kills a build) for the
    modules and variants named, then tools/release/publish-apk.ps1 for exactly those APKs. A failed build delivers
    nothing and returns Gradle's exit code.

    A debug build is a release-tier check (CLAUDE.md section 7: longer than 5 seconds): run it from the owner's
    shell, or from an agent shell only when the owner named the run (TOURIST_TIER=Release), through a.ps1.

    The watch face has no variants. -All is all three modules and both variants: five APKs.

.PARAMETER Module
    phone (default), wear and/or watchface; a list may be written 'phone,wear'.

.PARAMETER Variant
    store (default) and/or noLegal. Ignored by watchface.

.PARAMETER All
    Every module, both variants.

.PARAMETER NoDeliver
    Build only; copy nothing to the Drive folder.

.PARAMETER Destination
    Passed to publish-apk.ps1 (default there: $env:TOURIST_APK_DEST, then c:\GD\WORK\Tourist).

.PARAMETER DryRun
    Print the Gradle tasks and the delivery, run neither.

.EXAMPLE
    .\a.ps1 d          # phone, store, debug
    .\a.ps1 da         # all five debug APKs
    pwsh -NoProfile -File tools/builders/build-debug.ps1 -Module phone,wear -Variant noLegal

.NOTES
    Exit codes: 0 built and delivered (or delivery skipped because the Drive folder is absent); 1 bad argument or
    delivery failed; otherwise Gradle's own exit code.
#>
[CmdletBinding()]
param(
    [string[]] $Module = @('phone'),
    [string[]] $Variant = @('store'),
    [switch] $All,
    [switch] $NoDeliver,
    [string] $Destination,
    [switch] $DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

# `pwsh -File` (and the a.ps1 launcher) hands a list over as one string: split it, canonical spelling out.
function Expand-NameList([string[]] $Value, [string[]] $Allowed, [string] $What) {
    $out = @()
    foreach ($name in @($Value | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ })) {
        $canonical = $Allowed | Where-Object { $_ -ieq $name } | Select-Object -First 1
        if (-not $canonical) {
            Write-Error "build-debug: unknown $What '$name' (one of: $($Allowed -join ', '))" -ErrorAction Continue
            exit 1
        }
        $out += $canonical
    }
    return $out
}

if ($All) {
    $Module = @('phone', 'wear', 'watchface')
    $Variant = @('store', 'noLegal')
}
$Module = @(Expand-NameList $Module @('phone', 'wear', 'watchface') 'module')
$Variant = @(Expand-NameList $Variant @('store', 'noLegal') 'variant')
if ($Module.Count -eq 0) { Write-Error 'build-debug: no module named.' -ErrorAction Continue; exit 1 }
if ($Variant.Count -eq 0) { Write-Error 'build-debug: no variant named.' -ErrorAction Continue; exit 1 }

$tasks = @()
foreach ($m in $Module) {
    if ($m -eq 'watchface') { $tasks += ':watchface:assembleDebug'; continue }
    foreach ($v in $Variant) { $tasks += ":${m}:assemble$($v.Substring(0, 1).ToUpperInvariant() + $v.Substring(1))Debug" }
}

Write-Host "build-debug: gradlew --no-daemon $($tasks -join ' ')" -ForegroundColor Cyan
$deliver = @{ BuildType = 'debug'; Module = $Module; Variant = $Variant }
if ($Destination) { $deliver.Destination = $Destination }
if ($DryRun) {
    Write-Host ("build-debug: dry run, nothing built; delivery would be: publish-apk " +
        "-BuildType debug -Module $($Module -join ',') -Variant $($Variant -join ',')" +
        $(if ($NoDeliver) { ' (skipped: -NoDeliver)' } else { '' }))
    exit 0
}

$timer = [Diagnostics.Stopwatch]::StartNew()
Push-Location $root
try { & .\gradlew.bat --no-daemon --console=plain @tasks; $gradleExit = $LASTEXITCODE }
finally { Pop-Location }
Write-Host ("build-debug: Gradle exit $gradleExit after {0:N0} s" -f $timer.Elapsed.TotalSeconds)
if ($gradleExit -ne 0) { exit $gradleExit }

if ($NoDeliver) { exit 0 }
# The call operator, not `pwsh -File`: -File would bind the lists as one string.
& (Join-Path $root 'tools\release\publish-apk.ps1') @deliver
exit $LASTEXITCODE
