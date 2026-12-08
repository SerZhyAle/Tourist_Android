#requires -Version 7.0
<#
.SYNOPSIS
    Writes tools/site/release-manifest.json from a published GitHub release (PAGE-STYLE 3.10, TOURST-0153).
.DESCRIPTION
    Queries GitHub Releases through `gh release view` for SerZhyAle/Tourist_Android (latest published release by
    default, or -Tag), refuses drafts, prereleases or releases missing any of the four expected assets (phone/wear APKs
    and their .sha256 sidecars), probes Google Play liveness unless overridden, and writes tools/site/release-manifest.json
    in UTF-8 without BOM and LF line endings.
.NOTES
    Exit codes: 0 written, 1 refused release or validation error, 2 could not run (gh/network unavailable).
#>
[CmdletBinding()]
param(
    [string]$Tag,
    [string]$Repo = 'SerZhyAle/Tourist_Android',
    [string]$Root = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
    [switch]$SkipPlayProbe,
    [switch]$PlayLive,
    [switch]$WatchfacePlayLive,
    [switch]$BuildSite
)
$ErrorActionPreference = 'Stop'
$utf8 = [System.Text.UTF8Encoding]::new($false)
$manifestPath = Join-Path $PSScriptRoot 'release-manifest.json'

function Stop-Fail([string]$Message, [int]$Code) {
    Write-Error "set-release-manifest: $Message" -ErrorAction Continue
    exit $Code
}

$ghCmd = Get-Command gh -ErrorAction SilentlyContinue
if (-not $ghCmd) { Stop-Fail 'gh CLI not found on PATH' 2 }

$ghArgs = @('release', 'view')
if ($Tag) { $ghArgs += $Tag }
$ghArgs += @('--repo', $Repo, '--json', 'tagName,name,publishedAt,isDraft,isPrerelease,url,assets')

try {
    $raw = & gh @ghArgs 2>&1
    $ghExit = $LASTEXITCODE
}
catch {
    Stop-Fail "gh release view failed: $($_.Exception.Message)" 2
}
if ($ghExit -ne 0) {
    Stop-Fail "gh release view exited $ghExit`: $($raw -join ' ')" 2
}

try {
    $rel = ($raw -join "`n") | ConvertFrom-Json
}
catch {
    Stop-Fail "could not parse gh release JSON: $($_.Exception.Message)" 2
}

if ($rel.isDraft -eq $true) { Stop-Fail "release $($rel.tagName) is a draft" 1 }
if ($rel.isPrerelease -eq $true) { Stop-Fail "release $($rel.tagName) is a prerelease" 1 }

$tagName = [string]$rel.tagName
if ($tagName -notmatch '^v(\d\.\d{2}\.\d{4}\.\d{3})$') {
    Stop-Fail "tag '$tagName' does not match ^v\d\.\d{2}\.\d{4}\.\d{3}$" 1
}
$version = $Matches[1]

try {
    if ($rel.publishedAt -is [DateTimeOffset]) {
        $pubUtc = $rel.publishedAt.ToUniversalTime()
    }
    elseif ($rel.publishedAt -is [DateTime]) {
        $pubUtc = [DateTimeOffset]::new($rel.publishedAt.ToUniversalTime())
    }
    else {
        $pubUtc = [DateTimeOffset]::Parse([string]$rel.publishedAt, [Globalization.CultureInfo]::InvariantCulture).ToUniversalTime()
    }
    $date = $pubUtc.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    $publishedAt = $pubUtc.ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture)
}
catch {
    Stop-Fail "invalid publishedAt '$($rel.publishedAt)'" 1
}

$assetMap = @{}
foreach ($a in @($rel.assets)) {
    if ($a.name) { $assetMap[[string]$a.name] = $a }
}

function Resolve-ApkAsset([string]$Mod) {
    $apkName = "Tourist-$Mod-$version.apk"
    $shaName = "$apkName.sha256"
    if (-not $assetMap.ContainsKey($apkName)) { Stop-Fail "missing release asset $apkName" 1 }
    if (-not $assetMap.ContainsKey($shaName)) { Stop-Fail "missing release asset $shaName" 1 }

    $apk = $assetMap[$apkName]
    $shaAsset = $assetMap[$shaName]
    $size = [int64]$apk.size
    if ($size -le 0) { Stop-Fail "invalid size $size for $apkName" 1 }

    $sha256 = $null
    $digest = [string]$apk.digest
    if ($digest -match '^sha256:([0-9a-f]{64})$') {
        $sha256 = $Matches[1]
    }
    else {
        try {
            $resp = Invoke-WebRequest -Uri ([string]$shaAsset.url) -UseBasicParsing -TimeoutSec 20
            $content = [string]$resp.Content
            if ($content -match '\b([0-9a-fA-F]{64})\b') {
                $sha256 = $Matches[1].ToLowerInvariant()
            }
        }
        catch {
            Stop-Fail "could not read checksum asset $shaName`: $($_.Exception.Message)" 2
        }
    }
    if (-not $sha256 -or $sha256 -notmatch '^[0-9a-f]{64}$') {
        Stop-Fail "missing or invalid sha256 for $apkName" 1
    }

    return [ordered]@{
        name      = $apkName
        url       = [string]$apk.url
        size      = $size
        sha256    = $sha256
        sha256Url = [string]$shaAsset.url
    }
}

$phoneAsset = Resolve-ApkAsset 'phone'
$wearAsset = Resolve-ApkAsset 'wear'

$existing = $null
if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
    try { $existing = [IO.File]::ReadAllText($manifestPath, $utf8) | ConvertFrom-Json } catch { $existing = $null }
}
$firstPublishedDate = $date
if ($existing -and $existing.PSObject.Properties['firstPublishedDate'] -and $existing.firstPublishedDate) {
    $firstPublishedDate = [string]$existing.firstPublishedDate
}

$playUrl = 'https://play.google.com/store/apps/details?id=com.sza.tourist'
$watchfaceUrl = 'https://play.google.com/store/apps/details?id=com.sza.tourist.watchface'

function Test-UrlLive([string]$Url) {
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        $code = (& curl.exe -s -o NUL -m 8 -w '%{http_code}' $Url 2>$null)
        return ("$code".Trim() -eq '200')
    }
    try {
        $r = Invoke-WebRequest -Uri $Url -Method Head -UseBasicParsing -TimeoutSec 8
        return ($r.StatusCode -eq 200)
    }
    catch { return $false }
}

$isPlayLive = $false
$isWatchfaceLive = $false
if ($PlayLive) {
    $isPlayLive = $true
}
elseif ($SkipPlayProbe) {
    if ($existing -and $existing.channels -and $existing.channels.play) {
        $isPlayLive = [bool]$existing.channels.play.live
    }
}
else {
    $isPlayLive = Test-UrlLive $playUrl
}

if ($WatchfacePlayLive) {
    $isWatchfaceLive = $true
}
elseif ($SkipPlayProbe) {
    if ($existing -and $existing.channels -and $existing.channels.play) {
        $isWatchfaceLive = [bool]$existing.channels.play.watchfaceLive
    }
}
else {
    $isWatchfaceLive = Test-UrlLive $watchfaceUrl
}

$manifest = [ordered]@{
    schemaVersion      = '1.0'
    repo               = $Repo
    version            = $version
    tag                = $tagName
    publishedAt        = $publishedAt
    date               = $date
    firstPublishedDate = $firstPublishedDate
    releaseUrl         = [string]$rel.url
    latestUrl          = "https://github.com/$Repo/releases/latest"
    assets             = [ordered]@{
        phone = $phoneAsset
        wear  = $wearAsset
    }
    channels           = [ordered]@{
        github = [ordered]@{
            live      = $true
            latestUrl = "https://github.com/$Repo/releases/latest"
        }
        play   = [ordered]@{
            live          = $isPlayLive
            url           = $playUrl
            watchfaceLive = $isWatchfaceLive
            watchfaceUrl  = $watchfaceUrl
        }
    }
}

$json = ($manifest | ConvertTo-Json -Depth 6).Replace("`r`n", "`n") + "`n"
[IO.File]::WriteAllText($manifestPath, $json, $utf8)
Write-Host "set-release-manifest: WROTE tools/site/release-manifest.json (v$version, date $date, playLive=$isPlayLive)"

if ($BuildSite) {
    $buildScript = Join-Path $PSScriptRoot 'build-site.ps1'
    & pwsh -NoProfile -File $buildScript -Root $Root
    exit $LASTEXITCODE
}

exit 0
