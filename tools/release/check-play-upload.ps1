#requires -Version 7.0
<#
.SYNOPSIS
    GOOGLE-PLAY 0.1 section 4 rung 2: the pre-upload checks a Play-bound bundle must pass before it is offered.

.DESCRIPTION
    Judges the facts of a release candidate's Play-bound packages (written by tools/release/preflight.ps1 as
    play-facts.json, read from the universal APK of each bundle) against tools/release/play-history.json:

      play-version     rule 6: every versionCode is greater than every code its console app has used, phone and watch
                       bundles together, and no two packages of one app share a code
      play-target-api  rule 8: every package targets at least the floor of its form factor, and the floors were read
                       from Play's target-API page no more than -FloorMaxAgeDays before -Today (OPEN otherwise)
      play-reach       rule 9: against the release before, no required feature it did not carry, no higher minSdk, no
                       dropped ABI; with no release before, the candidate defines the baseline (PASS, listed)
      play-fgs         rule 22: no foreground-service type or FOREGROUND_SERVICE_* permission the release before did not
                       carry; a type absent from App content (declaredFgsTypes) is a FAIL until it is declared there

    Reads JSON only and runs no tool, so it is fast and testable (tools/release/test-play-upload.ps1). Countries
    (rule 9's fourth property) are a console setting, recorded in docs/play/PLAY_RELEASE_RECORD.md, not judged here.

.EXAMPLE
    pwsh -NoProfile -File tools/release/check-play-upload.ps1 -Facts temp/release/<version>/play-facts.json

.NOTES
    Exit codes: 0 every check PASS, 1 a check FAIL, 2 the check could not run, 4 no FAIL but a check OPEN.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Facts,
    [string] $History,
    [string] $OutFile,
    [int] $FloorMaxAgeDays = 30,
    [datetime] $Today = (Get-Date).Date
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')

$rows = [System.Collections.Generic.List[object]]::new()
function Add-Row([string] $Id, [string] $Status, [string] $Detail) {
    $rows.Add([pscustomobject]@{ id = $Id; status = $Status; detail = $Detail })
    Write-Output ("  {0,-5} {1,-15} {2}" -f $Status, $Id, $Detail)
}

# A property of a JSON object, or $null when the object or the property is absent (strict mode refuses a missing one).
function Get-Prop($Object, [string] $Name) {
    if ($null -eq $Object -or -not $Name) { return $null }
    $prop = $Object.PSObject.Properties[$Name]
    if ($prop) { return $prop.Value } else { return $null }
}

try {
    if (-not $History) { $History = Join-Path $PSScriptRoot 'play-history.json' }
    $candidate = Get-Content -LiteralPath $Facts -Raw -Encoding utf8 | ConvertFrom-Json
    $hist = Get-Content -LiteralPath $History -Raw -Encoding utf8 | ConvertFrom-Json
    $packages = @($candidate.packages.PSObject.Properties | ForEach-Object {
        $_.Value | Add-Member -NotePropertyName key -NotePropertyValue $_.Name -PassThru -Force })
    if ($packages.Count -eq 0) { throw 'The facts name no package.' }

    # --- rule 6 ---------------------------------------------------------------------------------
    $problems = @()
    foreach ($group in $packages | Group-Object applicationId) {
        $app = Get-Prop $hist.apps $group.Name
        if (-not $app) { $problems += "$($group.Name) has no entry in $(Split-Path $History -Leaf)"; continue }
        $used = @($app.usedVersionCodes | ForEach-Object { [int64]$_ })
        $highest = if ($used.Count) { ($used | Measure-Object -Maximum).Maximum } else { 0 }
        foreach ($p in $group.Group) {
            if ([int64]$p.versionCode -in $used) { $problems += "$($p.key) code $($p.versionCode) was used before" }
            elseif ([int64]$p.versionCode -le $highest) { $problems += "$($p.key) code $($p.versionCode) is not above $highest" }
        }
        $dupes = @($group.Group | Group-Object versionCode | Where-Object Count -gt 1 | ForEach-Object Name)
        if ($dupes.Count) { $problems += "$($group.Name) packages share code $($dupes -join ', ')" }
    }
    $codes = ($packages | ForEach-Object { "$($_.key) $($_.versionCode)" }) -join ', '
    Add-Row 'play-version' $(if ($problems.Count) { 'FAIL' } else { 'PASS' }) $(if ($problems.Count) { $problems -join '; ' } else { "above every used code: $codes" })

    # --- rule 8 ---------------------------------------------------------------------------------
    $floors = $hist.targetApiFloors
    $problems = @()
    foreach ($p in $packages) {
        $floor = Get-Prop $floors $p.formFactor
        if (-not $floor) { $problems += "$($p.key): no floor for form factor '$($p.formFactor)'"; continue }
        if ([int]$p.targetSdk -lt [int]$floor) { $problems += "$($p.key) targets $($p.targetSdk), floor $floor" }
    }
    $readOn = [datetime]::ParseExact([string]$floors.readOn, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture)
    $age = ($Today - $readOn).Days
    $targets = ($packages | ForEach-Object { "$($_.key) $($_.targetSdk)" }) -join ', '
    if ($problems.Count) { Add-Row 'play-target-api' 'FAIL' ($problems -join '; ') }
    elseif ($age -gt $FloorMaxAgeDays -or $age -lt 0) {
        Add-Row 'play-target-api' 'OPEN' "floors read $($floors.readOn) ($age days ago, budget $FloorMaxAgeDays): re-read $($floors.source) and update targetApiFloors"
    } else { Add-Row 'play-target-api' 'PASS' "$targets; floors phone $($floors.phone), wear $($floors.wear), read $($floors.readOn)" }

    # --- rule 9 ---------------------------------------------------------------------------------
    $problems = @()
    $defined = @()
    foreach ($group in $packages | Group-Object applicationId) {
        $last = Get-Prop (Get-Prop $hist.apps $group.Name) 'lastRelease'
        $cand = [ordered]@{}
        foreach ($p in $group.Group) {
            $cand[$p.key] = [ordered]@{ minSdk = $p.minSdk; nativeCode = @($p.nativeCode); requiredFeatures = @($p.requiredFeatures) }
        }
        if (-not $last) { $defined += ($group.Group | ForEach-Object { "$($_.key) min $($_.minSdk) requires [$(@($_.requiredFeatures) -join ', ')]" }); continue }
        $problems += @(Get-ReachShrinks $last.packages $cand | ForEach-Object { "$_ (against $($last.version))" })
    }
    if ($problems.Count) { Add-Row 'play-reach' 'FAIL' ($problems -join '; ') }
    elseif ($defined.Count) { Add-Row 'play-reach' 'PASS' "no release before: this candidate defines the baseline ($($defined -join '; '))" }
    else { Add-Row 'play-reach' 'PASS' 'no new required feature, no higher minSdk, no dropped ABI against the release before' }

    # --- rule 22 --------------------------------------------------------------------------------
    # The App content form lists only the types of a bundle Play already holds: for an app that has never had a bundle on a
    # track (lastRelease null) an undeclared type cannot be declared before the upload, so it is OPEN with the order that
    # works - upload into a draft release, declare, then commit - instead of a FAIL nothing could clear. The owner's choice
    # of 2026-11-17 (S0027), a dated exception of GOOGLE-PLAY 0.1 rule 22 in the catalog registry until the clarification
    # StreamsPlayer Android proposed that day is decided. An update (lastRelease set) keeps the FAIL.
    $problems = @()
    $opens = @()
    $seen = @()
    foreach ($group in $packages | Group-Object applicationId) {
        $app = Get-Prop $hist.apps $group.Name
        $declared = @(Get-Prop $app 'declaredFgsTypes')
        foreach ($p in $group.Group) {
            $types = @($p.fgsTypes | Where-Object { $_ })
            $perms = @($p.fgsPermissions | Where-Object { $_ })
            $before = Get-Prop (Get-Prop (Get-Prop $app 'lastRelease') 'packages') $p.key
            if ($before) {
                foreach ($t in $types) { if ($t -notin @($before.fgsTypes)) { $problems += "$($p.key) gains foreground-service type $t" } }
                foreach ($x in $perms) { if ($x -notin @($before.fgsPermissions)) { $problems += "$($p.key) gains $x" } }
            }
            foreach ($t in $types) {
                if ($t -in $declared) { continue }
                if ($null -eq (Get-Prop $app 'lastRelease')) {
                    $opens += "$($p.key) type $t - first bundle of $($group.Name): upload it into a draft release, declare $t in App content > Foreground service permissions, then commit the release (read $(Get-Prop $app 'declaredFgsReadOn'))"
                } else {
                    $problems += "$($p.key) type $t is not declared in App content (read $(Get-Prop $app 'declaredFgsReadOn'))"
                }
            }
            if ($types.Count) { $seen += "$($p.key): $($types -join ', ')" }
        }
    }
    $problems = @($problems | Select-Object -Unique)
    $opens = @($opens | Select-Object -Unique)
    $fgsStatus = if ($problems.Count) { 'FAIL' } elseif ($opens.Count) { 'OPEN' } else { 'PASS' }
    $fgsDetail = if ($problems.Count) { $problems -join '; ' } elseif ($opens.Count) { $opens -join '; ' }
        elseif ($seen.Count) { "declared and unchanged: $($seen -join '; ')" } else { 'no foreground-service type in any Play-bound package' }
    Add-Row 'play-fgs' $fgsStatus $fgsDetail

    if ($OutFile) {
        [ordered]@{ version = $candidate.version; judgedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'); rows = $rows } |
            ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $OutFile -Encoding utf8
    }
    $failed = @($rows | Where-Object status -eq 'FAIL').Count
    $open = @($rows | Where-Object status -eq 'OPEN').Count
    if ($failed) { Write-Output "PLAY-UPLOAD FAIL: $failed of $($rows.Count) check(s) failed for $($candidate.version)"; exit 1 }
    if ($open) { Write-Output "PLAY-UPLOAD OPEN: $open of $($rows.Count) check(s) open for $($candidate.version)"; exit 4 }
    Write-Output "PLAY-UPLOAD PASS: $($rows.Count) check(s) for $($candidate.version)"
    exit 0
} catch {
    Write-Error "check-play-upload could not run: $($_.Exception.Message)" -ErrorAction Continue
    exit 2
}
