<#
.SYNOPSIS
    Pre-release sweep, device half: proves a candidate package updates a real prior install and keeps its data.

.DESCRIPTION
    On an emulator only, with no existing install of the candidate package:
      1. both packages carry one application id and one signing certificate, the candidate's versionCode is higher
      2. the prior package is installed fresh and launched, so the app writes its own data
      3. the app's data files are hashed (adb root, a userdebug image; SKIP on an image that refuses root)
         with versionCode and install times
      4. the candidate is installed over it with adb install -r
      5. versionCode is the candidate's, firstInstallTime is unchanged, every prior data file has the same hash
      6. the candidate is launched: its process lives and the crash buffer stays empty

    -NoLaunch skips the launches, for a package without a launcher activity (the watch face).
    Writes update-proof-<candidate>.json beside the candidate's pre-flight verdict (or into -Out).

.EXAMPLE
    pwsh -NoProfile -File tools/release/update-proof.ps1 -Serial emulator-5602 `
        -Prior temp/release/2.61.0282.031/packages/tourist-phone-store-2.61.0282.031.apk `
        -Candidate temp/release/2.61.0282.052/packages/tourist-phone-store-2.61.0282.052.apk

.NOTES
    Exit codes: 0 PASS, 1 FAIL, 2 could not run (no device, not an emulator, unreadable package).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Serial,
    [Parameter(Mandatory)][string] $Prior,
    [Parameter(Mandatory)][string] $Candidate,
    [string] $Out,
    [switch] $NoLaunch,
    [int] $SettleSeconds = 8
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')

$adb = Get-Adb
$steps = [System.Collections.Generic.List[object]]::new()
function Add-Step([string] $Id, [bool] $Ok, [string] $Detail, [switch] $Skip) {
    $status = if ($Skip) { 'SKIP' } elseif ($Ok) { 'PASS' } else { 'FAIL' }
    $steps.Add([pscustomobject]@{ id = $Id; status = $status; detail = $Detail })
    Write-Output ("  {0,-5} {1,-12} {2}" -f $status, $Id, $Detail)
}
function Invoke-Adb { & $adb -s $Serial @args 2>&1 }

function Read-PackageState([string] $Package) {
    $dump = Invoke-Adb shell dumpsys package $Package
    $state = [ordered]@{ versionCode = $null; firstInstallTime = $null; lastUpdateTime = $null }
    foreach ($line in $dump) {
        if (-not $state.versionCode -and $line -match 'versionCode=(\d+)') { $state.versionCode = [int64]$Matches[1] }
        if (-not $state.firstInstallTime -and $line -match 'firstInstallTime=(.+)$') { $state.firstInstallTime = $Matches[1].Trim() }
        if (-not $state.lastUpdateTime -and $line -match 'lastUpdateTime=(.+)$') { $state.lastUpdateTime = $Matches[1].Trim() }
    }
    return [pscustomobject]$state
}

function Read-DataFiles([string] $Package) {
    $listing = Invoke-Adb shell "cd /data/data/$Package 2>/dev/null && find . -type f ! -path './cache/*' ! -path './code_cache/*' -exec sha256sum {} \;"
    if ($LASTEXITCODE -ne 0) { return $null }
    $fingerprints = @($listing | ForEach-Object { "$_".Trim() } | Where-Object { $_ } | Sort-Object)
    if (@($fingerprints | Where-Object { $_ -notmatch '^[0-9a-fA-F]{64}\s+\./' }).Count) { return $null }
    return $fingerprints
}

function Test-Launch([string] $Package) {
    $oldCrashes = @(Invoke-Adb logcat -d -b crash | Where-Object { $_ -match [regex]::Escape($Package) }).Count
    Invoke-Adb shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
    Start-Sleep -Seconds $SettleSeconds
    $procId = ("$(Invoke-Adb shell pidof $Package)").Trim()
    $crashCount = @(Invoke-Adb logcat -d -b crash | Where-Object { $_ -match [regex]::Escape($Package) }).Count
    $newCrashes = if ($crashCount -lt $oldCrashes) { -1 } else { $crashCount - $oldCrashes }
    return [pscustomobject]@{ pid = $procId; alive = [bool]($procId -match '^\d+'); crashes = $newCrashes }
}

$rooted = $false
$wasRoot = $false
$before = $null
$after = $null
$filesBefore = $null
function Complete-Proof {
    $verdict = if ($steps | Where-Object status -eq 'FAIL') { 'FAIL' } else { 'PASS' }
    $result = [ordered]@{
        verdict = $verdict; package = $pkg; serial = $Serial
        device = ("$(Invoke-Adb shell getprop ro.product.model) API $(Invoke-Adb shell getprop ro.build.version.sdk)").Trim()
        prior = [ordered]@{ file = (Split-Path $Prior -Leaf); versionName = $p.versionName; versionCode = $p.versionCode; sha256 = $priorHash }
        candidate = [ordered]@{ file = (Split-Path $Candidate -Leaf); versionName = $c.versionName; versionCode = $c.versionCode; sha256 = $candidateHash }
        before = $before; after = $after; dataFiles = $filesBefore
        provedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'); steps = $steps
    }
    $result | ConvertTo-Json -Depth 6 | Set-Content $proofFile -Encoding utf8
    Write-Output ''
    Write-Output "UPDATE PROOF: $verdict for $pkg $($p.versionName) -> $($c.versionName) on $Serial -> $proofFile"
    exit $(if ($verdict -eq 'PASS') { 0 } else { 1 })
}

try {
    if ($Serial -notmatch '^emulator-\d+$') { throw "$Serial is not an emulator; this proof runs on emulators only." }
    if (("$(Invoke-Adb get-state)").Trim() -ne 'device') { throw "$Serial is not attached." }
    $Prior = (Resolve-Path $Prior).Path
    $Candidate = (Resolve-Path $Candidate).Path
    if (-not $Out) { $Out = Split-Path (Split-Path $Candidate -Parent) -Parent }
    if (-not (Test-Path -LiteralPath $Out -PathType Container)) { throw "Output directory does not exist: $Out" }
    $proofFile = Join-Path $Out ("update-proof-{0}.json" -f [System.IO.Path]::GetFileNameWithoutExtension($Candidate))
    if (Test-Path -LiteralPath $proofFile) { throw "Proof already exists at $proofFile; use another output directory." }
    $priorHash = (Get-FileHash -LiteralPath $Prior -Algorithm SHA256).Hash.ToLowerInvariant()
    $candidateHash = (Get-FileHash -LiteralPath $Candidate -Algorithm SHA256).Hash.ToLowerInvariant()

    $p = Read-ApkBadging $Prior
    $c = Read-ApkBadging $Candidate
    $ps = Read-Signer $Prior
    $cs = Read-Signer $Candidate
    $pkg = $c.package
    if ($pkg -notmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$') { throw 'The candidate has an invalid application id.' }
    Add-Step 'identity' ($p.package -eq $c.package -and $ps -and $cs -and $ps.sha256 -eq $cs.sha256) `
        "$($p.package) -> $($c.package), certificate $(if ($ps -and $cs -and $ps.sha256 -eq $cs.sha256) { 'shared' } else { 'DIFFERS or missing' })"
    Add-Step 'order' ($c.versionCode -gt $p.versionCode) "$($p.versionName) ($($p.versionCode)) -> $($c.versionName) ($($c.versionCode))"

    $installed = @(Invoke-Adb shell pm list packages --user 0 $pkg)
    $packageQueryExit = $LASTEXITCODE
    $alreadyInstalled = @($installed | Where-Object { "$_".Trim() -eq "package:$pkg" }).Count -gt 0
    Add-Step 'device-clear' ($packageQueryExit -eq 0 -and -not $alreadyInstalled) `
        $(if ($packageQueryExit -ne 0) { 'could not inspect installed packages' } elseif ($alreadyInstalled) { "$pkg is already installed; use a separate clean emulator" } else { "$pkg is not installed" })
    if ($steps | Where-Object status -eq 'FAIL') { Complete-Proof }

    $install = Invoke-Adb install $Prior
    Add-Step 'prior' ($LASTEXITCODE -eq 0 -and ($install -match 'Success')) "fresh install of $(Split-Path $Prior -Leaf): $(($install | Select-Object -Last 1))"
    if ($steps | Where-Object status -eq 'FAIL') { Complete-Proof }

    if (-not $NoLaunch) {
        $run = Test-Launch $pkg
        Add-Step 'prior-run' ($run.alive -and $run.crashes -eq 0) "pid $($run.pid), crash lines $($run.crashes)"
        Invoke-Adb shell am force-stop $pkg | Out-Null
    }

    $wasRoot = ("$(Invoke-Adb shell id -u)").Trim() -eq '0'
    if ($wasRoot) { $rooted = $true }
    else {
        $rootOut = Invoke-Adb root
        $rooted = ($LASTEXITCODE -eq 0 -and -not ($rootOut -match 'cannot run as root'))
        Invoke-Adb wait-for-device | Out-Null
    }
    $before = Read-PackageState $pkg
    $filesBefore = if ($rooted) { Read-DataFiles $pkg } else { $null }

    $update = Invoke-Adb install -r $Candidate
    Add-Step 'update' ($LASTEXITCODE -eq 0 -and ($update -match 'Success')) "install -r $(Split-Path $Candidate -Leaf): $(($update | Select-Object -Last 1))"

    $after = Read-PackageState $pkg
    Add-Step 'version' ($after.versionCode -eq $c.versionCode) "device reports $($after.versionCode), candidate $($c.versionCode)"
    Add-Step 'same-install' ($before.firstInstallTime -and $after.firstInstallTime -eq $before.firstInstallTime) `
        "firstInstallTime $($before.firstInstallTime) kept, lastUpdateTime $($before.lastUpdateTime) -> $($after.lastUpdateTime)"

    if ($rooted) {
        $filesAfter = Read-DataFiles $pkg
        $lost = @($filesBefore | Where-Object { $_ -notin $filesAfter })
        if (-not $filesBefore -and $NoLaunch) {
            Add-Step 'data' $false 'no prior data files to compare for this package' -Skip
        } else {
            Add-Step 'data' ($null -ne $filesBefore -and $null -ne $filesAfter -and $lost.Count -eq 0) "$(@($filesBefore).Count) data file hashes before, $(@($filesAfter).Count) after$(if ($lost.Count) { ", missing or changed: $($lost -join ', ')" })"
        }
    } else {
        Add-Step 'data' $false 'adb root refused on this image: data files not listed; same-install shows an update, not a reinstall' -Skip
    }

    if (-not $NoLaunch) {
        $run = Test-Launch $pkg
        Add-Step 'candidate-run' ($run.alive -and $run.crashes -eq 0) "pid $($run.pid), crash lines $($run.crashes)"
    }

    $priorUnchanged = (Get-FileHash -LiteralPath $Prior -Algorithm SHA256).Hash.ToLowerInvariant() -eq $priorHash
    $candidateUnchanged = (Get-FileHash -LiteralPath $Candidate -Algorithm SHA256).Hash.ToLowerInvariant() -eq $candidateHash
    Add-Step 'artifacts' ($priorUnchanged -and $candidateUnchanged) 'prior and candidate APK hashes are unchanged during the proof'

    Complete-Proof
} catch {
    Write-Error "update-proof could not run: $($_.Exception.Message)" -ErrorAction Continue
    exit 2
} finally {
    if ($rooted -and -not $wasRoot) { & $adb -s $Serial unroot 2>&1 | Out-Null }
}
