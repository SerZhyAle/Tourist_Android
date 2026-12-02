#!/usr/bin/env pwsh
#requires -Version 7.0
<#
.SYNOPSIS
    Tourist project scripts launcher: a short command for each script of this repository.
.DESCRIPTION
    Same shape as the launcher of FastMediaSorter: `.\a.ps1 <command> [options]` runs the script behind the command,
    forwards every option after the command to it verbatim and returns its exit code unchanged. Run `.\a.ps1` with no
    command, or `.\a.ps1 help`, for the list. The list is printed from the table below, so it cannot go stale.

    Build and deliver (a debug build is a release-tier target, see Tiers):
      d    phone app, store variant, debug        -> tools/builders/build-debug.ps1, then copied to c:\GD\WORK\Tourist
      nd   phone app, noLegal variant, debug
      wd   watch app, store variant, debug
      wnd  watch app, noLegal variant, debug
      wfd  watch face, debug
      da   all five debug APKs in one Gradle call
      pa   copy what is already built to the Drive folder (tools/release/publish-apk.ps1: -BuildType debug|release,
           -Module, -Variant, -Release <version>, -Path, -Destination, -WhatIf)
    Install an already built debug APK, no launch (several devices attached = refusal; name one with -DeviceId):
      id / ind   phone store / noLegal       iw / iwn   watch app store / noLegal       iwf   watch face
    Fast checks (5 s or less, run between releases; tools/fast-check.ps1):
      f          any area: `.\a.ps1 f -Area docs`        fscripts needs -Path <script.ps1>
      fui  fstrings  fhelp  fdocs  fsite  fpromo  fscripts  fdrift  fparity
    Release (release tier):
      pf   pre-flight: the full build, every gate and the verdict (tools/release/preflight.ps1)
      up   update proof on an emulator         fin   the final verdict
    Tickets, help and site:
      h    harness forwarder: `.\a.ps1 h spec_catalog/validate`        v   spec_catalog/validate
      rq   the release queue (spec_catalog/release-queue -List)
      hb   build the help pages (tools/help/build-help.ps1)            sb   render the site (tools/site/build-site.ps1)
.PARAMETER Command
    The command from the table.
.EXAMPLE
    .\a.ps1 d
    .\a.ps1 da
    .\a.ps1 pa -BuildType debug -WhatIf
    .\a.ps1 fdrift
    .\a.ps1 id -DeviceId emulator-5554
.NOTES
    Tiers (CLAUDE.md section 7): between releases an agent runs only checks of 5 seconds or less. A release-tier command
    (a build, the pre-flight, the update proof) is refused in an agent shell (CLAUDECODE=1) unless the owner named the run
    and TOURIST_TIER=Release is in the environment; the owner's own shell is never refused. Resolved most specific first:
    TOURIST_TIER=Fast|Release, then CLAUDECODE=1 means Fast, otherwise Release.

    Exit codes: the target script's own exit code is returned unchanged. The launcher adds only these:
    1  unknown command, or a target script that does not exist;
    2  an option on the command line contradicts the command's preset (`.\a.ps1 nd -Variant store`);
    6  a release-tier command was asked for in an agent shell outside a release run. Nothing ran. Fast check:
       .\a.ps1 f -Area <area>; a run the owner named: TOURIST_TIER=Release.
#>

param(
    [string]$Command = ''
)

# Everything after <Command> is forwarded to the target. The automatic $args is read on purpose: unlike a declared
# ValueFromRemainingArguments parameter it keeps `-Flag` tokens that no parameter of this script names.
$Rest = $args

$ErrorActionPreference = 'Stop'
$ProjectRoot = $PSScriptRoot

# Command table. Path is relative to the repository root. Args is a hashtable of named parameters (a switch is
# $true) or an array of plain tokens for a target without a param block (the harness forwarder). Tier = 'release'
# marks a target that takes longer than 5 seconds. Help is the one line of the list.
$scripts = [ordered]@{
    # --- build and deliver ---
    'd'       = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{}; Tier = 'release'; Help = 'Debug build, phone app, store variant, then copy to the Drive folder' }
    'nd'      = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{ Variant = 'noLegal' }; Tier = 'release'; Help = 'Debug build, phone app, noLegal variant' }
    'wd'      = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{ Module = 'wear' }; Tier = 'release'; Help = 'Debug build, watch app, store variant' }
    'wnd'     = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{ Module = 'wear'; Variant = 'noLegal' }; Tier = 'release'; Help = 'Debug build, watch app, noLegal variant' }
    'wfd'     = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{ Module = 'watchface' }; Tier = 'release'; Help = 'Debug build, watch face' }
    'da'      = @{ Group = 'Build and deliver'; Path = 'tools\builders\build-debug.ps1'; Args = @{ All = $true }; Tier = 'release'; Help = 'All five debug APKs in one Gradle call' }
    'pa'      = @{ Group = 'Build and deliver'; Path = 'tools\release\publish-apk.ps1'; Args = @{}; Help = 'Copy the built APKs to the Drive folder (-BuildType, -Module, -Variant, -Release, -Path, -WhatIf)' }
    # --- install, no launch ---
    'id'      = @{ Group = 'Install a built debug APK'; Path = 'tools\builders\install-debug.ps1'; Args = @{}; Help = 'Phone app, store variant (-DeviceId <serial> when several devices)' }
    'ind'     = @{ Group = 'Install a built debug APK'; Path = 'tools\builders\install-debug.ps1'; Args = @{ Variant = 'noLegal' }; Help = 'Phone app, noLegal variant' }
    'iw'      = @{ Group = 'Install a built debug APK'; Path = 'tools\builders\install-debug.ps1'; Args = @{ Module = 'wear' }; Help = 'Watch app, store variant' }
    'iwn'     = @{ Group = 'Install a built debug APK'; Path = 'tools\builders\install-debug.ps1'; Args = @{ Module = 'wear'; Variant = 'noLegal' }; Help = 'Watch app, noLegal variant' }
    'iwf'     = @{ Group = 'Install a built debug APK'; Path = 'tools\builders\install-debug.ps1'; Args = @{ Module = 'watchface' }; Help = 'Watch face' }
    # --- fast checks, tools/fast-check.ps1 ---
    'f'       = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{}; Help = 'Any area: -Area ui|strings|help|docs|site|promo|scripts|drift|parity' }
    'fui'     = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'ui' }; Help = 'String tables, then the unified-UI gate' }
    'fstrings' = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'strings' }; Help = 'String tables after any values*/*.xml edit' }
    'fhelp'   = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'help' }; Help = 'Help gate without freshness' }
    'fdocs'   = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'docs' }; Help = 'Documentation corpus' }
    'fsite'   = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'site' }; Help = 'Site pages, deck, generator staleness (run sb after a deck edit)' }
    'fpromo'  = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'promo' }; Help = 'Promotion gate' }
    'fscripts' = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'scripts' }; Help = 'Parse PowerShell scripts: -Path <script.ps1>' }
    'fdrift'  = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'drift' }; Help = 'FastMediaSorter drift, at the start of a session and before a ported-file ticket closes' }
    'fparity' = @{ Group = 'Fast checks (5 s or less)'; Path = 'tools\fast-check.ps1'; Args = @{ Area = 'parity' }; Help = 'FastMediaSorter feature parity' }
    # --- release ---
    'pf'      = @{ Group = 'Release'; Path = 'tools\release\preflight.ps1'; Args = @{}; Tier = 'release'; Help = 'Pre-flight: full build, every gate, the written verdict' }
    'up'      = @{ Group = 'Release'; Path = 'tools\release\update-proof.ps1'; Args = @{}; Tier = 'release'; Help = 'Update proof on an emulator (-Serial -Prior -Candidate)' }
    'fin'     = @{ Group = 'Release'; Path = 'tools\release\finalize-release.ps1'; Args = @{}; Tier = 'release'; Help = 'Final verdict from the pre-flight and the manual review' }
    # --- tickets, help, site ---
    'h'       = @{ Group = 'Tickets, help and site'; Path = 'tools\harness.ps1'; Args = @(); Help = 'Harness forwarder: h spec_catalog/validate' }
    'v'       = @{ Group = 'Tickets, help and site'; Path = 'tools\harness.ps1'; Args = @('spec_catalog/validate'); Help = 'Validate the ticket journal' }
    'rq'      = @{ Group = 'Tickets, help and site'; Path = 'tools\harness.ps1'; Args = @('spec_catalog/release-queue', '-List'); Help = 'The release queue' }
    'hb'      = @{ Group = 'Tickets, help and site'; Path = 'tools\help\build-help.ps1'; Args = @{}; Help = 'Build the help pages from the prose and strings' }
    'sb'      = @{ Group = 'Tickets, help and site'; Path = 'tools\site\build-site.ps1'; Args = @{}; Help = 'Render the site from the copy deck' }
}

function Show-Commands {
    Write-Host 'Available commands:' -ForegroundColor Yellow
    $group = $null
    foreach ($entry in $scripts.GetEnumerator()) {
        if ($entry.Value.Group -ne $group) {
            $group = $entry.Value.Group
            Write-Host "  $group" -ForegroundColor DarkYellow
        }
        $mark = if ($entry.Value.Tier -eq 'release') { '*' } else { ' ' }
        Write-Host ('   {0}{1,-9} {2}' -f $mark, $entry.Key, $entry.Value.Help) -ForegroundColor Cyan
    }
    Write-Host ''
    Write-Host '  * release tier: refused in an agent shell unless TOURIST_TIER=Release (exit 6).' -ForegroundColor DarkGray
    Write-Host 'Usage: .\a.ps1 <command> [options]      Example: .\a.ps1 d' -ForegroundColor Gray
}

if ([string]::IsNullOrWhiteSpace($Command) -or $Command -in @('help', '?', '-h', '--help')) {
    Show-Commands
    exit 0
}
if (-not $scripts.Contains($Command)) {
    Write-Host "Unknown command: $Command" -ForegroundColor Red
    Write-Host ''
    Show-Commands
    exit 1
}

# Between releases an agent runs only checks of 5 seconds or less (CLAUDE.md section 7). A release-tier command is
# refused in an agent shell unless the run says it is a release run or one the owner named. The owner's own shell
# resolves to Release and is never refused; a command with no Tier always runs.
function Resolve-ActiveTier {
    if ($env:TOURIST_TIER -ieq 'Fast') { return 'Fast' }
    if ($env:TOURIST_TIER -ieq 'Release') { return 'Release' }
    if ($env:CLAUDECODE -eq '1') { return 'Fast' }
    return 'Release'
}

$entry = $scripts[$Command]
if ($entry.Tier -eq 'release' -and (Resolve-ActiveTier) -eq 'Fast') {
    Write-Host "a.ps1: '$Command' is a release-tier command (longer than 5 s) and does not run between releases." -ForegroundColor Yellow
    Write-Host "  Fast check for what you changed:  .\a.ps1 f -Area ui|strings|help|docs|site|drift|parity" -ForegroundColor Yellow
    Write-Host "  A release run, or one the owner named:  `$env:TOURIST_TIER = 'Release'; .\a.ps1 $Command .." -ForegroundColor Yellow
    Write-Host '  Report it as: not built, not tested until the release.' -ForegroundColor Yellow
    exit 6
}

$scriptPath = Join-Path $ProjectRoot $entry.Path
if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
    Write-Host "Script not found: $scriptPath" -ForegroundColor Red
    exit 1
}

# An option that repeats a parameter the command already presets is dropped when it says the same and refused when it
# contradicts it, naming the commands that preset the other value: `.\a.ps1 nd -Variant store` would otherwise build
# the noLegal variant while the command line says store.
function Resolve-PresetRepeats {
    param([hashtable]$Preset, $Extra)

    $kept = New-Object System.Collections.Generic.List[object]
    $tokens = @($Extra)
    for ($i = 0; $i -lt $tokens.Count; $i++) {
        $token = $tokens[$i]
        $key = $null
        $inline = $null
        if ($token -is [string] -and $token -match '^-([A-Za-z][A-Za-z0-9]*)(?::(.*))?$') {
            $key = @($Preset.Keys | Where-Object { $_ -ieq $Matches[1] }) | Select-Object -First 1
            if ($Matches.ContainsKey(2)) { $inline = $Matches[2] }
        }
        if (-not $key) { $kept.Add($token); continue }
        # `-Flag:$false` arrives as two elements: '-Flag:' (or a bare '-Flag' through `pwsh -File`), then a [bool].
        $boolFollows = (($i + 1) -lt $tokens.Count) -and ($tokens[$i + 1] -is [bool])
        if (($inline -eq '' -or ($null -eq $inline -and $boolFollows)) -and ($i + 1) -lt $tokens.Count) {
            $i++
            $inline = $tokens[$i]
        }
        $presetValue = $Preset[$key]
        if ($presetValue -is [bool]) {
            $asked = if ($null -eq $inline) { $true } elseif ($inline -is [bool]) { $inline } else { "$inline" -in @('$true', 'true') }
            $same = ($asked -eq $presetValue)
        }
        else {
            if ($null -eq $inline -and ($i + 1) -lt $tokens.Count) { $i++; $inline = $tokens[$i] }
            $asked = "$inline"
            $same = ($asked -ieq "$presetValue")
        }
        if ($same) {
            Write-Host "Note: -$key $asked is already this command's preset - dropped the repeat." -ForegroundColor DarkGray
            continue
        }
        $matching = @($scripts.GetEnumerator() | Where-Object {
                $other = $_.Value.Args
                $otherValue = if ($other -is [hashtable] -and $other.ContainsKey($key)) { $other[$key] } elseif ($asked -is [bool]) { $false } else { $null }
                $_.Value.Path -eq $entry.Path -and $null -ne $otherValue -and "$otherValue" -ieq "$asked"
            } | ForEach-Object { $_.Key } | Sort-Object)
        $hint = if ($matching.Count -gt 0) { "use .\a.ps1 $($matching -join ' / ') instead" } else { "call $($entry.Path) directly with -$key $asked" }
        Write-Host "a.ps1: '$Command' presets -$key $presetValue, and -$key $asked contradicts it - $hint." -ForegroundColor Red
        exit 2
    }
    return , $kept.ToArray()
}

$preset = $entry.Args
if ($preset -is [hashtable] -and $preset.Count -gt 0 -and @($Rest).Count -gt 0) {
    $Rest = Resolve-PresetRepeats -Preset $preset -Extra $Rest
}

# The target always runs as a child `pwsh -File`, so its own parser binds every flag by name: a hashtable splat binds
# by name only in-process, and an array splat would hand `-Flag` to the first positional parameter as a value. A
# preset becomes tokens here (a switch carries no value); the extra options follow it.
$childArgs = @()
if ($preset -is [hashtable]) {
    foreach ($key in $preset.Keys) {
        $value = $preset[$key]
        if ($value -is [bool]) { if ($value) { $childArgs += "-$key" } }
        else { $childArgs += "-$key"; $childArgs += "$value" }
    }
}
else {
    $childArgs += @($preset | ForEach-Object { "$_" })
}
foreach ($token in @($Rest)) {
    # `-Flag:$false` reaches `pwsh -File` as a bare flag and would bind it set. A switch given $false is the switch
    # absent, so the flag is dropped; $true keeps the bare flag.
    if ($token -is [bool] -and $childArgs.Count -gt 0 -and $childArgs[-1] -match '^-[A-Za-z_][\w-]*:?$') {
        if (-not $token) { $childArgs = @($childArgs | Select-Object -SkipLast 1) }
        continue
    }
    $childArgs += "$token"
}

Write-Host "Executing: $($entry.Path) $($childArgs -join ' ')" -ForegroundColor Green
Write-Host ''
& pwsh -NoProfile -File $scriptPath @childArgs
exit $LASTEXITCODE
