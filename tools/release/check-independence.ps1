#requires -Version 7.0
<#
.SYNOPSIS
    Release gate 6 of the family gate (S0053), the static half of independence: the release build and the unit suites
    read no FastMediaSorter file. Only the drift and parity scripts do, read-only.

.DESCRIPTION
    Handoff section 9 items 4 and 5: the product installs, updates, builds and releases without FastMediaSorter. This
    scan proves the build half statically on a source tree (the judged commit of the pre-flight, or the working tree):

      build surface   settings.gradle.kts, build.gradle.kts, gradle.properties, gradle/, build-logic/ (never its bin/ or
                      build/), .github/, and every file under phone/src, wear/src and watchface/src (main and test
                      sets), plus each module's build.gradle.kts: none may carry
                        - the name of the FastMediaSorter tree (FastMediaSorter_mob) or the override of the drift
                          scripts (TOURIST_FMS_ROOT);
                        - the package com.sza.fastmediasorter (a code dependency on the other product);
                        - an absolute path into another product's tree (P:\ANDROID\<anything but Tourist_*>);
                        - an includeBuild that leaves the repository.
                      A comment that names the product ("the same defect as FastMediaSorter") is not a read.
      tooling         the PowerShell, Python and shell scripts under tools/ other than the declared readers may not
                      name the FastMediaSorter tree or call Get-SourceRoot.

    The declared readers are the scripts of tools/port-ledger and tools/parity (the drift and parity checks), the
    family-look comparison tools/ui/compare-family-look.ps1 (a documentation measurement, not run by the release), and
    this ticket's own gate scripts, which name the tokens they search for. Each reads FastMediaSorter without writing
    to it and none runs inside the Gradle build.

    The limit of a static scan: it proves that no file of the build names the other tree, not that no Gradle plugin
    does; the device half of the proof (installed with FastMediaSorter absent, then beside it) is in
    tools/release/README.md.

    Exit codes: 0 PASS; 1 FAIL (a read found); 2 could not run (no build surface at the root).

.PARAMETER Root
    The tree to scan; default: the repository this script belongs to.
.PARAMETER Json
    Print one JSON object instead of the text report.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string] $Root,
    [switch] $Json
)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$Root = (Resolve-Path -LiteralPath $Root).Path

$buildTokens = @(
    @{ name = 'the FastMediaSorter tree'; pattern = 'FastMediaSorter_mob' },
    @{ name = 'TOURIST_FMS_ROOT'; pattern = 'TOURIST_FMS_ROOT' },
    @{ name = 'the package com.sza.fastmediasorter'; pattern = 'com\.sza\.fastmediasorter' },
    @{ name = 'a path into another product''s tree'; pattern = '(?i)[A-Z]:[\\/]+ANDROID[\\/]+(?!Tourist_)' },
    @{ name = 'an includeBuild that leaves the repository'; pattern = 'includeBuild\s*\(\s*["''](\.\.|[A-Za-z]:|/)' })
$toolTokens = @(
    @{ name = 'the FastMediaSorter tree'; pattern = 'FastMediaSorter_mob' },
    @{ name = 'TOURIST_FMS_ROOT'; pattern = 'TOURIST_FMS_ROOT' },
    @{ name = 'Get-SourceRoot'; pattern = 'Get-SourceRoot' })
$readerPrefixes = @('tools/port-ledger/', 'tools/parity/')
$readerFiles = @('tools/ui/compare-family-look.ps1', 'tools/release/check-independence.ps1', 'tools/release/test-family-gate.ps1',
    'tools/release/check-family-gate.ps1')
$textExtensions = @('.kt', '.kts', '.java', '.xml', '.json', '.properties', '.gradle', '.toml', '.pro', '.txt', '.md', '.yml', '.yaml', '.cfg')
$scriptExtensions = @('.ps1', '.psm1', '.py', '.sh', '.cmd', '.bat')

function Get-Rel([string] $Path) { ($Path.Substring($Root.Length).TrimStart('\', '/')) -replace '\\', '/' }
function Get-Files([string] $Relative, [string[]] $Extensions) {
    $path = Join-Path $Root $Relative
    # Emits the files one by one; callers wrap the call in @() (a returned array would travel as one pipeline object).
    if (Test-Path -LiteralPath $path -PathType Leaf) { Get-Item -LiteralPath $path; return }
    if (-not (Test-Path -LiteralPath $path -PathType Container)) { return }
    Get-ChildItem -LiteralPath $path -Recurse -File -Force | Where-Object {
        $rel = Get-Rel $_.FullName
        $Extensions -contains $_.Extension.ToLowerInvariant() -and $rel -notmatch '(^|/)(build|bin|\.gradle|\.git|\.idea)/'
    }
}

$surfaceRoots = @('settings.gradle.kts', 'build.gradle.kts', 'gradle.properties', 'gradle', 'build-logic', '.github',
    'phone/build.gradle.kts', 'wear/build.gradle.kts', 'watchface/build.gradle.kts', 'phone/src', 'wear/src', 'watchface/src')
$surfaceFiles = [System.Collections.Generic.List[object]]::new()
foreach ($r in $surfaceRoots) { foreach ($f in (Get-Files $r ($textExtensions + @('.gradle')))) { $surfaceFiles.Add($f) } }
$surfaceFiles = @($surfaceFiles | Sort-Object FullName -Unique)
if (-not ($surfaceFiles | Where-Object { (Get-Rel $_.FullName) -eq 'settings.gradle.kts' })) {
    Write-Host 'independence-static: COULD NOT RUN (no settings.gradle.kts at the root)'
    exit 2
}

$toolFiles = @(Get-Files 'tools' $scriptExtensions | Where-Object {
        $rel = Get-Rel $_.FullName
        $isReader = $readerFiles -contains $rel -or @($readerPrefixes | Where-Object { $rel.StartsWith($_) }).Count -gt 0
        -not $isReader
    })

$findings = [System.Collections.Generic.List[object]]::new()
function Scan([object[]] $Files, [object[]] $Tokens, [string] $Kind) {
    foreach ($file in $Files) {
        $n = 0
        foreach ($line in [IO.File]::ReadLines($file.FullName, [Text.Encoding]::UTF8)) {
            $n++
            foreach ($token in $Tokens) {
                if ($line -match $token.pattern) {
                    $text = $line.Trim(); if ($text.Length -gt 120) { $text = $text.Substring(0, 120) }
                    $findings.Add([pscustomobject]@{ kind = $Kind; file = (Get-Rel $file.FullName); line = $n; token = $token.name; text = $text })
                }
            }
        }
    }
}
Scan $surfaceFiles $buildTokens 'build surface'
Scan $toolFiles $toolTokens 'tooling'

$failed = $findings.Count -gt 0
if ($Json) {
    [ordered]@{ verdict = $(if ($failed) { 'FAIL' } else { 'PASS' }); buildSurfaceFiles = $surfaceFiles.Count; toolFiles = $toolFiles.Count
        findings = @($findings); exit = [int]$failed } | ConvertTo-Json -Depth 4
    exit ([int]$failed)
}
foreach ($f in $findings) { Write-Host ("READS    {0}:{1} [{2}] {3} - {4}" -f $f.file, $f.line, $f.kind, $f.token, $f.text) }
Write-Host ("independence-static: {0} ({1} build-surface file(s) and {2} script(s) scanned; readers declared: tools/port-ledger, tools/parity, tools/ui/compare-family-look.ps1; {3} read(s) found)" -f $(if ($failed) { 'FAIL' } else { 'PASS' }), $surfaceFiles.Count, $toolFiles.Count, $findings.Count)
exit ([int]$failed)
