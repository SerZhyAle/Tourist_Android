# Shared helpers of the release pipeline scripts (dot-sourced, never run directly).

Set-StrictMode -Version Latest

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

# The phone app and the watch app share com.sza.tourist; the watch face has an id of its own.
$script:PhoneWatchId = 'com.sza.tourist'
$script:WatchFaceId = 'com.sza.tourist.watchface'

# The checked-in sentinel of PACKAGE-VERSIONING rule 7 (build-logic VersionStamp.SENTINEL_INSTANT).
$script:SentinelInstant = '2610230000'

function Get-SdkRoot {
    if ($env:ANDROID_HOME -and (Test-Path $env:ANDROID_HOME)) { return $env:ANDROID_HOME }
    $local = Join-Path $script:RepoRoot 'local.properties'
    if (Test-Path $local) {
        $line = Get-Content $local | Where-Object { $_ -match '^sdk\.dir=' } | Select-Object -First 1
        if ($line) { return ($line -replace '^sdk\.dir=', '' -replace '\\:', ':' -replace '\\\\', '\') }
    }
    $default = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
    if (Test-Path $default) { return $default }
    throw 'Android SDK not found: set ANDROID_HOME or sdk.dir in local.properties.'
}

function Get-BuildTool([string] $Name) {
    $dir = Get-ChildItem (Join-Path (Get-SdkRoot) 'build-tools') -Directory |
        Sort-Object { [version]($_.Name -replace '[^0-9.].*$', '') } -Descending | Select-Object -First 1
    if (-not $dir) { throw 'No Android build-tools installed.' }
    foreach ($candidate in @("$Name.exe", "$Name.bat", $Name)) {
        $path = Join-Path $dir.FullName $candidate
        if (Test-Path $path) { return $path }
    }
    throw "build-tools $($dir.Name) has no $Name."
}

function Get-JdkTool([string] $Name) {
    if ($env:JAVA_HOME) {
        $path = Join-Path $env:JAVA_HOME "bin\$Name.exe"
        if (Test-Path $path) { return $path }
    }
    $onPath = Get-Command $Name -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    throw "$Name not found: set JAVA_HOME to a JDK."
}

function Get-Adb { return (Join-Path (Get-SdkRoot) 'platform-tools\adb.exe') }

# versionName and versionCode as PACKAGE-VERSIONING renders them; mirrors build-logic VersionStamp.
function ConvertTo-VersionName([string] $Instant) {
    return '{0}.{1}{2}.{3}{4}{5}.{6}{7}' -f $Instant[0], $Instant[1], $Instant[2], $Instant[3],
        $Instant.Substring(4, 2), $Instant[6], $Instant[7], $Instant.Substring(8, 2)
}

function ConvertFrom-VersionName([string] $Name) {
    if ($Name -notmatch '^(\d)\.(\d{2})\.(\d{4})\.(\d{3})$') { return $null }
    return $Matches[1] + $Matches[2] + $Matches[3] + $Matches[4]
}

function Get-ExpectedVersionCode([string] $Family, [string] $Instant) {
    $minute = [int]$Instant.Substring(8, 2)
    $partition = switch ($Family) {
        'phone' { [math]::Floor($minute / 10) }
        'watchface' { [math]::Floor($minute / 10) }
        'wear' { 6 + [math]::Floor($minute / 15) }
        default { throw "Unknown package family '$Family'." }
    }
    return [int64]$Instant.Substring(0, 8) * 10 + $partition
}

# Compare each installable package with the last shipped reach, including universal-to-ABI-limited moves.
function Get-ReachShrinks($BaselinePackages, [System.Collections.IDictionary] $CandidatePackages) {
    $shrinks = @()
    foreach ($prop in $BaselinePackages.PSObject.Properties) {
        $key = $prop.Name
        $baseline = $prop.Value
        if (-not $CandidatePackages.Contains($key)) { $shrinks += "$key is gone"; continue }
        $candidate = $CandidatePackages[$key]
        if ($candidate.minSdk -gt $baseline.minSdk) { $shrinks += "$key minSdk $($baseline.minSdk) -> $($candidate.minSdk)" }
        $baseAbis = @($baseline.nativeCode | Where-Object { $_ })
        $candidateAbis = @($candidate.nativeCode | Where-Object { $_ })
        if ($candidateAbis.Count -and -not $baseAbis.Count) { $shrinks += "$key ABIs any -> $($candidateAbis -join ',')" }
        foreach ($abi in $baseAbis) {
            if ($candidateAbis.Count -and $abi -notin $candidateAbis) { $shrinks += "$key drops ABI $abi" }
        }
        foreach ($feature in @($candidate.requiredFeatures | Where-Object { $_ })) {
            if ($feature -notin @($baseline.requiredFeatures)) { $shrinks += "$key now requires $feature" }
        }
    }
    return $shrinks
}

# What a built APK declares, read with aapt2 from the package itself (never from the sources).
function Read-ApkBadging([string] $Apk) {
    $lines = & (Get-BuildTool 'aapt2') dump badging $Apk 2>$null
    if ($LASTEXITCODE -ne 0) { throw "aapt2 could not read $Apk." }
    $info = [ordered]@{ package = $null; versionCode = $null; versionName = $null; minSdk = $null
        targetSdk = $null; nativeCode = @(); requiredFeatures = @(); optionalFeatures = @(); permissions = @() }
    foreach ($line in $lines) {
        if ($line -match "^package: name='([^']+)' versionCode='([^']+)' versionName='([^']*)'") {
            $info.package = $Matches[1]; $info.versionCode = [int64]$Matches[2]; $info.versionName = $Matches[3]
        } elseif ($line -match "^(?:minSdkVersion|sdkVersion):'(\d+)'") {
            $info.minSdk = [int]$Matches[1]
        } elseif ($line -match "^targetSdkVersion:'(\d+)'") {
            $info.targetSdk = [int]$Matches[1]
        } elseif ($line -match '^native-code: (.*)$') {
            $info.nativeCode = @([regex]::Matches($Matches[1], "'([^']+)'") | ForEach-Object { $_.Groups[1].Value })
        } elseif ($line -match "^uses-feature(-not-required)?: name='([^']+)'") {
            if ($Matches[1]) { $info.optionalFeatures += $Matches[2] } else { $info.requiredFeatures += $Matches[2] }
        } elseif ($line -match "^uses-permission: name='([^']+)'") {
            $info.permissions += $Matches[1]
        }
    }
    $info.requiredFeatures = @($info.requiredFeatures | Sort-Object -Unique)
    $info.optionalFeatures = @($info.optionalFeatures | Sort-Object -Unique)
    $info.permissions = @($info.permissions | Sort-Object -Unique)
    return [pscustomobject]$info
}

# Read the base manifest from an AAB using the standalone bundletool supplied by the operator.
function Read-BundleBadging([string] $Bundle, [string] $Bundletool) {
    $manifestText = & (Get-JdkTool 'java') -jar $Bundletool dump manifest "--bundle=$Bundle" 2>&1
    if ($LASTEXITCODE -ne 0) { throw "bundletool could not read $Bundle." }
    [xml]$document = $manifestText -join "`n"
    $manifest = $document.DocumentElement
    if (-not $manifest -or $manifest.LocalName -ne 'manifest') { throw "No base manifest in $Bundle." }
    $android = 'http://schemas.android.com/apk/res/android'
    $sdk = $manifest.SelectSingleNode('uses-sdk')
    $code = 0L; $minimum = 0; $target = 0
    if (-not $sdk -or -not [int64]::TryParse($manifest.GetAttribute('versionCode', $android), [ref]$code) -or
        -not [int]::TryParse($sdk.GetAttribute('minSdkVersion', $android), [ref]$minimum) -or
        -not [int]::TryParse($sdk.GetAttribute('targetSdkVersion', $android), [ref]$target)) {
        throw "The base manifest in $Bundle has missing or invalid version or SDK values."
    }
    $info = [ordered]@{
        package = $manifest.GetAttribute('package'); versionCode = $code
        versionName = $manifest.GetAttribute('versionName', $android); minSdk = $minimum; targetSdk = $target
        nativeCode = @(); requiredFeatures = @(); optionalFeatures = @(); permissions = @()
    }
    foreach ($node in $manifest.SelectNodes('uses-feature')) {
        $feature = $node.GetAttribute('name', $android)
        if (-not $feature) {
            $gles = $node.GetAttribute('glEsVersion', $android)
            if ($gles) { $feature = "android:glEsVersion=$gles" }
        }
        if (-not $feature) { continue }
        if ($node.GetAttribute('required', $android) -eq 'false') { $info.optionalFeatures += $feature }
        else { $info.requiredFeatures += $feature }
    }
    foreach ($node in $manifest.SelectNodes('uses-permission|uses-permission-sdk-23')) {
        $permission = $node.GetAttribute('name', $android)
        if ($permission) { $info.permissions += $permission }
    }
    $info.nativeCode = @(Get-ZipEntryNames $Bundle | ForEach-Object {
        if ($_ -match '^base/lib/([^/]+)/.+\.so$') { $Matches[1] }
    } | Sort-Object -Unique)
    $info.requiredFeatures = @($info.requiredFeatures | Sort-Object -Unique)
    $info.optionalFeatures = @($info.optionalFeatures | Sort-Object -Unique)
    $info.permissions = @($info.permissions | Sort-Object -Unique)
    return [pscustomobject]$info
}

# SHA-256 of the signing certificate and its subject; $null when the package carries no signature.
function Read-Signer([string] $Package) {
    if ($Package -like '*.apk') {
        $out = & (Get-BuildTool 'apksigner') verify --print-certs $Package 2>&1
        if ($LASTEXITCODE -ne 0) { return $null }
        $digests = @($out | Where-Object { $_ -match 'certificate SHA-256 digest: ([0-9a-f]+)' })
        $subjects = @($out | Where-Object { $_ -match 'certificate DN: (.+)$' })
        if ($digests.Count -ne 1 -or $subjects.Count -ne 1) { return $null }
        $null = $digests[0] -match 'certificate SHA-256 digest: ([0-9a-f]+)'; $sha = $Matches[1]
        $null = $subjects[0] -match 'certificate DN: (.+)$'; $dn = $Matches[1]
        return [pscustomobject]@{ sha256 = $sha; subject = $dn }
    }
    # keytool reports a certificate even when the archive's signed entries were altered. Verify the
    # JAR signatures first; self-signed release certificates are expected, unsigned entries are not.
    $verified = & (Get-JdkTool 'jarsigner') -verify $Package 2>&1
    if ($LASTEXITCODE -ne 0 -or -not ($verified -match '^jar verified\.$') -or
        ($verified -match '(?i)unsigned entries')) { return $null }
    $out = & (Get-JdkTool 'keytool') -printcert -jarfile $Package 2>&1
    $digests = @($out | Where-Object { $_ -match '^\s*SHA256: ([0-9A-F:]+)' })
    $owners = @($out | Where-Object { $_ -match '^\s*Owner: (.+)$' })
    if ($LASTEXITCODE -ne 0 -or $digests.Count -ne 1 -or $owners.Count -ne 1) { return $null }
    $null = $digests[0] -match 'SHA256: ([0-9A-F:]+)'; $hex = ($Matches[1] -replace ':', '').ToLowerInvariant()
    $null = $owners[0] -match 'Owner: (.+)$'
    return [pscustomobject]@{ sha256 = $hex; subject = $Matches[1] }
}

# Foreground-service type flags of android.content.pm.ServiceInfo, as aapt2 prints the compiled attribute.
$script:FgsTypeFlags = [ordered]@{
    dataSync = 0x1; mediaPlayback = 0x2; phoneCall = 0x4; location = 0x8; connectedDevice = 0x10
    mediaProjection = 0x20; camera = 0x40; microphone = 0x80; health = 0x100; remoteMessaging = 0x200
    systemExempted = 0x400; shortService = 0x800; fileManagement = 0x1000; mediaProcessing = 0x2000
    specialUse = 0x40000000
}

function ConvertFrom-FgsTypeMask([int64] $Mask) {
    return @($script:FgsTypeFlags.Keys | Where-Object { ($Mask -band $script:FgsTypeFlags[$_]) -ne 0 } | Sort-Object)
}

# The foregroundServiceType names declared by the services of a merged manifest, from `aapt2 dump xmltree` lines
# (GOOGLE-PLAY rule 22). The attribute prints as `=2`, `=0x2` or `=(type 0x11)0x2`.
function Get-FgsTypesFromXmlTree([string[]] $Lines) {
    $types = @()
    foreach ($line in $Lines) {
        if ($line -notmatch 'android:foregroundServiceType\([^)]*\)=(?:\(type 0x[0-9a-f]+\))?(0x[0-9a-fA-F]+|\d+)') { continue }
        $raw = $Matches[1]
        $mask = if ($raw -like '0x*') { [Convert]::ToInt64($raw.Substring(2), 16) } else { [int64]$raw }
        $types += ConvertFrom-FgsTypeMask $mask
    }
    return @($types | Sort-Object -Unique)
}

# A universal APK built from a bundle, the artifact Play's device filter is read from (GOOGLE-PLAY rule 9):
# bundletool build-apks --mode=universal, then the single universal.apk is extracted next to the .apks set.
function New-UniversalApk([string] $Bundle, [string] $Bundletool, [string] $OutDir) {
    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $set = Join-Path $OutDir (([IO.Path]::GetFileNameWithoutExtension($Bundle)) + '.apks')
    $null = & (Get-JdkTool 'java') -jar $Bundletool build-apks "--bundle=$Bundle" "--output=$set" --mode=universal --overwrite 2>&1
    if ($LASTEXITCODE -ne 0) { throw "bundletool build-apks could not build a universal APK from $Bundle." }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($set)
    try {
        $entry = $zip.Entries | Where-Object FullName -eq 'universal.apk' | Select-Object -First 1
        if (-not $entry) { throw "The APK set of $Bundle carries no universal.apk." }
        $apk = Join-Path $OutDir (([IO.Path]::GetFileNameWithoutExtension($Bundle)) + '-universal.apk')
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $apk, $true)
        return $apk
    } finally { $zip.Dispose() }
}

function Read-ApkFgsTypes([string] $Apk) {
    $lines = & (Get-BuildTool 'aapt2') dump xmltree --file AndroidManifest.xml $Apk 2>$null
    if ($LASTEXITCODE -ne 0) { throw "aapt2 could not read the manifest of $Apk." }
    return @(Get-FgsTypesFromXmlTree $lines)
}

function Get-ZipEntryNames([string] $Path) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Path)
    try { return @($zip.Entries | ForEach-Object FullName) } finally { $zip.Dispose() }
}
