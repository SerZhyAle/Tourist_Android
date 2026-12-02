# Guarded Play Developer API publisher of Tourist (TOURST-0101): dot-sourced by publish-play-release.ps1 and
# test-play-publisher.ps1, never run directly. GOOGLE-PLAY 0.4 rules 18, 19, 20, 22, 28 and 29 and the canon's
# store-publish Google Play section 7. Every stop is an exception whose message begins `STOP <code>:`.
#
# Seams for the self-test: $script:PlayTransport (a scriptblock replacing the HTTP client), $script:PlayNow (a fixed
# clock) and $script:PlayLockDir (the lock folder). Nothing here reads a key or opens a connection unless the caller
# runs a live mode.

Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot '_release.ps1')

$script:PlayApiRoot = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications'
$script:PlayUploadRoot = 'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications'
$script:PlayScope = 'https://www.googleapis.com/auth/androidpublisher'
$script:PlayGuard = 'changesInReviewBehavior=ERROR_IF_IN_REVIEW'
$script:PlayTransport = $null
$script:PlayNow = $null
$script:PlayLockDir = $null
$script:PlayNoteLanguages = @('en-US', 'ru-RU', 'uk')
$script:PlayArtifactApp = @{ 'phone-store' = $script:PhoneWatchId; 'wear-store' = $script:PhoneWatchId; 'watchface' = $script:WatchFaceId }
$script:PlayArtifactTracks = @{
    'phone-store' = @('internal', 'production'); 'wear-store' = @('wear:internal', 'wear:production')
    'watchface' = @('wear:internal', 'wear:production')
}

function Stop-Play([string] $Code, [string] $Message) { throw [System.InvalidOperationException]::new("STOP ${Code}: $Message") }

function Get-PlayNow { if ($script:PlayNow) { return [datetimeoffset]$script:PlayNow } return [datetimeoffset]::Now }

function Get-PlayField($Object, [string] $Name) {
    if ($null -eq $Object -or -not $Object.PSObject.Properties[$Name]) { return $null }
    return $Object.PSObject.Properties[$Name].Value
}

function Read-PlayJson([string] $Path, [string] $What) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { Stop-Play 'input-missing' "$What not found: $Path" }
    try { return Get-Content -LiteralPath $Path -Raw -Encoding utf8 | ConvertFrom-Json }
    catch { Stop-Play 'input-invalid' "$What is not valid JSON: $Path" }
}

function Get-PlaySha256([string] $Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

function Resolve-PlayInside([string] $Base, [string] $Relative, [string] $What) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or [IO.Path]::IsPathRooted($Relative)) { Stop-Play 'input-invalid' "$What must be a relative path inside the release folder" }
    $full = [IO.Path]::GetFullPath((Join-Path $Base $Relative))
    $prefix = [IO.Path]::GetFullPath($Base).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    if (-not $full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { Stop-Play 'input-invalid' "$What leaves the release folder" }
    return $full
}

# The key file stays outside every repository: not under this tree, and under no folder that holds a .git entry.
function Get-PlayKeyPath {
    $path = $env:SZA_PLAY_SERVICE_ACCOUNT_JSON
    if ([string]::IsNullOrWhiteSpace($path)) { Stop-Play 'key-missing' 'SZA_PLAY_SERVICE_ACCOUNT_JSON is not set' }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Stop-Play 'key-missing' 'SZA_PLAY_SERVICE_ACCOUNT_JSON names no file' }
    $full = (Resolve-Path -LiteralPath $path).Path
    $dir = Split-Path -Parent $full
    while ($dir) {
        if (Test-Path -LiteralPath (Join-Path $dir '.git')) { Stop-Play 'key-in-repository' "the key file lies inside a repository ($dir)" }
        $dir = Split-Path -Parent $dir
    }
    return $full
}

# --- the release binding ----------------------------------------------------------------------------------------

# Reads the owner's authorization record and every written input it names; returns the batch or stops.
# Authorization shape: version, releaseDir, ownerOrder, authorizedOn, notes, notesSha256,
# apps[] { package, expectedPendingChanges, artifacts[] { key, sha256, versionCode, track, status } }.
function Resolve-PlayRelease([string] $AuthorizationPath, [string] $HistoryPath) {
    $auth = Read-PlayJson $AuthorizationPath 'the authorization record'
    $authHash = Get-PlaySha256 $AuthorizationPath
    foreach ($f in 'version', 'releaseDir', 'ownerOrder', 'authorizedOn', 'notes', 'notesSha256') {
        if ([string]::IsNullOrWhiteSpace([string](Get-PlayField $auth $f))) { Stop-Play 'authorization-incomplete' "the authorization record has no '$f'" }
    }
    $version = [string]$auth.version
    if (-not (ConvertFrom-VersionName $version)) { Stop-Play 'authorization-incomplete' "'$version' is not a version name" }
    $releaseDir = [string]$auth.releaseDir
    if (-not [IO.Path]::IsPathRooted($releaseDir)) { $releaseDir = Join-Path $script:RepoRoot $releaseDir }
    $releaseDir = [IO.Path]::GetFullPath($releaseDir)

    $preflightPath = Join-Path $releaseDir 'preflight.json'
    $preflight = Read-PlayJson $preflightPath 'the pre-flight verdict'
    $verdict = Read-PlayJson (Join-Path $releaseDir 'release-verdict.json') 'the release verdict'
    $facts = Read-PlayJson (Join-Path $releaseDir 'play-facts.json') 'the Play facts'
    if ((Get-PlayField $preflight 'verdict') -ne 'PASS' -or (Get-PlayField $preflight 'version') -ne $version) { Stop-Play 'no-preflight-pass' "no written pre-flight PASS for $version" }
    if ((Get-PlayField $verdict 'verdict') -ne 'PASS' -or (Get-PlayField $verdict 'version') -ne $version -or
        (Get-PlayField $verdict 'shippable') -ne $true -or (Get-PlayField $verdict 'dryRun') -ne $false) { Stop-Play 'no-release-pass' "no written, shippable, non-dry-run release verdict PASS for $version" }
    if ((Get-PlayField $verdict 'preflightSha256') -ne (Get-PlaySha256 $preflightPath)) { Stop-Play 'no-release-pass' 'the release verdict does not name this pre-flight file' }
    if ((Get-PlayField $facts 'version') -ne $version) { Stop-Play 'facts-mismatch' 'play-facts.json names another version' }
    $playChecks = @(@(Get-PlayField $preflight 'checks') | Where-Object { [string](Get-PlayField $_ 'id') -like 'play-*' })
    foreach ($id in 'play-version', 'play-target-api', 'play-reach', 'play-fgs') {
        $row = @($playChecks | Where-Object { $_.id -eq $id })
        if ($row.Count -ne 1 -or $row[0].status -ne 'PASS') { Stop-Play 'play-check-not-pass' "pre-flight check $id is not PASS (a first-use or OPEN declaration stops the API path, GOOGLE-PLAY 8C)" }
    }

    if (-not $HistoryPath) { $HistoryPath = Join-Path $PSScriptRoot 'play-history.json' }
    $history = Read-PlayJson $HistoryPath 'play-history.json'
    $notesPath = Resolve-PlayInside $releaseDir ([string]$auth.notes) 'notes'
    if (-not (Test-Path -LiteralPath $notesPath -PathType Leaf) -or (Get-PlaySha256 $notesPath) -ne ([string]$auth.notesSha256).ToLowerInvariant()) { Stop-Play 'notes-mismatch' 'the notes file is missing or differs from the authorized hash' }
    $notesDoc = Read-PlayJson $notesPath 'the release notes'
    $names = @($notesDoc.PSObject.Properties.Name | Sort-Object)
    if (($names -join ',') -ne (($script:PlayNoteLanguages | Sort-Object) -join ',')) { Stop-Play 'notes-invalid' "notes need exactly $($script:PlayNoteLanguages -join ', ') (uk, never uk-UA)" }
    $notes = foreach ($lang in $script:PlayNoteLanguages) {
        $text = [string]$notesDoc.$lang
        if ([string]::IsNullOrWhiteSpace($text) -or $text.Length -gt 500) { Stop-Play 'notes-invalid' "the $lang note is empty or longer than 500 characters" }
        [pscustomobject]@{ language = $lang; text = $text }
    }

    $apps = foreach ($authApp in @($auth.apps)) {
        $package = [string](Get-PlayField $authApp 'package')
        if ($package -notin @($script:PhoneWatchId, $script:WatchFaceId)) { Stop-Play 'authorization-invalid' "unknown application id '$package'" }
        $historyApp = Get-PlayField (Get-PlayField $history 'apps') $package
        $used = @(@(Get-PlayField $historyApp 'usedVersionCodes') | Where-Object { $null -ne $_ } | ForEach-Object { [int64]$_ })
        if (-not $used.Count) { Stop-Play 'first-aab' "no accepted prior artifact is recorded for ${package}: stop before upload (GOOGLE-PLAY 8C)" }
        $artifacts = foreach ($a in @($authApp.artifacts)) {
            $key = [string](Get-PlayField $a 'key')
            if (-not $script:PlayArtifactApp.ContainsKey($key) -or $script:PlayArtifactApp[$key] -ne $package) { Stop-Play 'authorization-invalid' "artifact '$key' does not belong to $package" }
            $track = [string](Get-PlayField $a 'track'); $status = [string](Get-PlayField $a 'status')
            if ($track -notin $script:PlayArtifactTracks[$key]) { Stop-Play 'track-mismatch' "$key may go to $($script:PlayArtifactTracks[$key] -join ', '), not '$track'" }
            if ($status -notin @('draft', 'completed')) { Stop-Play 'authorization-invalid' "$key status must be draft or completed (a staged rollout needs its own decision)" }
            $record = @(@(Get-PlayField $preflight 'artifacts') | Where-Object { $_.key -eq $key -and $_.kind -eq 'aab' })
            if ($record.Count -ne 1) { Stop-Play 'artifact-missing' "the pre-flight records no signed AAB for $key" }
            $file = Resolve-PlayInside $releaseDir (Join-Path 'packages' ([string]$record[0].file)) "artifact $key"
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { Stop-Play 'artifact-missing' "$($record[0].file) is not in the release folder" }
            $hash = Get-PlaySha256 $file
            if ($hash -ne ([string]$record[0].sha256).ToLowerInvariant() -or $hash -ne ([string](Get-PlayField $a 'sha256')).ToLowerInvariant()) { Stop-Play 'artifact-mismatch' "$key bytes differ from the pre-flight record or the authorization" }
            $fact = Get-PlayField (Get-PlayField $facts 'packages') $key
            $code = [int64](Get-PlayField $a 'versionCode')
            if ((Get-PlayField $fact 'applicationId') -ne $package -or [int64](Get-PlayField $fact 'versionCode') -ne $code) { Stop-Play 'artifact-mismatch' "$key application id or versionCode differs from the Play facts" }
            if ($code -in $used -or $code -le ($used | Measure-Object -Maximum).Maximum) { Stop-Play 'version-code' "$key code $code is not above every code $package has used" }
            [pscustomobject]@{ key = $key; file = $file; sha256 = $hash; versionCode = $code; track = $track; status = $status }
        }
        $artifacts = @($artifacts)
        if (-not $artifacts.Count) { Stop-Play 'authorization-invalid' "$package lists no artifact" }
        if (@($artifacts.track | Select-Object -Unique).Count -ne $artifacts.Count -or @($artifacts.key | Select-Object -Unique).Count -ne $artifacts.Count) { Stop-Play 'authorization-invalid' "$package lists a track or artifact twice" }
        $pending = Get-PlayField $authApp 'expectedPendingChanges'
        [pscustomobject]@{ package = $package; artifacts = $artifacts; expectedPendingChanges = $(if ($null -eq $pending) { 0 } else { [int]$pending }) }
    }
    $apps = @($apps)
    if (-not $apps.Count -or @($apps.package | Select-Object -Unique).Count -ne $apps.Count) { Stop-Play 'authorization-invalid' 'the authorization lists no app, or one twice' }
    return [pscustomobject]@{ version = $version; releaseDir = $releaseDir; authorizationSha256 = $authHash; notes = @($notes); apps = $apps }
}

# --- the serialization lock -------------------------------------------------------------------------------------

# One publisher, reader or probe per application id at a time (rule 19). The OS holds the lock for the life of the
# process, so a crashed run cannot leave a stale one; a Console write is the owner's side of the same rule and is
# attested in the Console observation.
function Enter-PlayAppLock([string] $Package) {
    $dir = if ($script:PlayLockDir) {
        $script:PlayLockDir
    } elseif ($env:LOCALAPPDATA) {
        Join-Path $env:LOCALAPPDATA 'sza\play-publishing'
    } else {
        Join-Path $HOME '.local/state/sza/play-publishing'
    }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $lockPath = Join-Path $dir "$Package.lock"
    try { $stream = [IO.File]::Open($lockPath, 'OpenOrCreate', 'ReadWrite', 'None') }
    catch [System.IO.IOException] { Stop-Play 'serialization' "another publisher, reader or probe holds the work session of $Package ($lockPath)" }
    $bytes = [Text.Encoding]::UTF8.GetBytes("pid $PID at $((Get-PlayNow).ToString('o'))")
    $stream.SetLength(0); $stream.Write($bytes, 0, $bytes.Length); $stream.Flush()
    return $stream
}

# --- the console observation ------------------------------------------------------------------------------------

# Publishing overview is not visible to the API (rule 20), so the owner records what the page shows. Anything but
# a fresh, explicit "not in review, nothing pending beyond the order, no Console write running" is a stop.
function Test-PlayConsoleObservation([string] $Path, [string] $Package, [int] $ExpectedPending, [int] $MaxAgeMinutes = 15) {
    $doc = Read-PlayJson $Path 'the Console observation'
    $o = Get-PlayField (Get-PlayField $doc 'apps') $Package
    if ($null -eq $o) { Stop-Play 'review-unknown' "the Console observation has no entry for $Package" }
    if ((Get-PlayField $o 'inReview') -isnot [bool]) { Stop-Play 'review-unknown' "the review state of $Package is not stated as true or false" }
    $at = [datetimeoffset]::MinValue
    if (-not [datetimeoffset]::TryParse([string](Get-PlayField $o 'observedAt'), [ref]$at)) { Stop-Play 'review-unknown' "the observation of $Package carries no time" }
    $age = (Get-PlayNow) - $at
    if ($age.TotalMinutes -gt $MaxAgeMinutes -or $age.TotalMinutes -lt -2) { Stop-Play 'observation-stale' "the observation of $Package is $([math]::Round($age.TotalMinutes, 1)) minutes old (limit $MaxAgeMinutes)" }
    if ($o.inReview) { Stop-Play 'review-active' "a submission of $Package is in review: nothing is committed (rule 29)" }
    if ((Get-PlayField $o 'consoleWritesQuiet') -ne $true) { Stop-Play 'console-write' "no attestation that Console writes of $Package are stopped" }
    $pending = Get-PlayField $o 'pendingChanges'
    if ($pending -isnot [int] -and $pending -isnot [long]) { Stop-Play 'pending-unknown' "the pending Console changes of $Package are not counted" }
    if ([int]$pending -ne $ExpectedPending) { Stop-Play 'pending-mismatch' "$Package holds $pending unsent Console changes, the order expects ${ExpectedPending}: an automatic commit would send them" }
}

# --- the HTTP seam ----------------------------------------------------------------------------------------------

function Send-PlayHttp($Method, $Uri, $Body, $FilePath, $Token, $Form) {
    $client = [System.Net.Http.HttpClient]::new()
    $client.Timeout = [TimeSpan]::FromMinutes(20)
    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), $Uri)
    $stream = $null
    try {
        if ($Token) { $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token) }
        if ($FilePath) {
            $stream = [IO.File]::OpenRead($FilePath)
            $request.Content = [System.Net.Http.StreamContent]::new($stream)
            $request.Content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::new('application/octet-stream')
        } elseif ($Form) {
            $pairs = [System.Collections.Generic.List[System.Collections.Generic.KeyValuePair[string, string]]]::new()
            foreach ($k in $Form.Keys) { $pairs.Add([System.Collections.Generic.KeyValuePair[string, string]]::new([string]$k, [string]$Form[$k])) }
            $request.Content = [System.Net.Http.FormUrlEncodedContent]::new($pairs)
        } elseif ($null -ne $Body) {
            $request.Content = [System.Net.Http.StringContent]::new(($Body | ConvertTo-Json -Depth 8 -Compress), [Text.Encoding]::UTF8, 'application/json')
        } elseif ($Method -eq 'POST') {
            $request.Content = [System.Net.Http.StringContent]::new('', [Text.Encoding]::UTF8, 'application/json')
        }
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        return [pscustomobject]@{ Status = [int]$response.StatusCode; Body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() }
    } catch { return [pscustomobject]@{ Status = 0; Body = "transport: $($_.Exception.GetType().Name)" } }
    finally { if ($stream) { $stream.Dispose() }; $request.Dispose(); $client.Dispose() }
}

function Invoke-PlayApi([string] $Method, [string] $Uri, $Body = $null, [string] $FilePath = '', [string] $Token = '', $Form = $null) {
    try {
        $r = if ($script:PlayTransport) { & $script:PlayTransport $Method $Uri $Body $FilePath $Token $Form } else { Send-PlayHttp $Method $Uri $Body $FilePath $Token $Form }
    } catch { $r = [pscustomobject]@{ Status = 0; Body = "transport: $($_.Exception.GetType().Name)" } }
    $text = [string](Get-PlayField $r 'Body')
    $json = $null
    if ($text.TrimStart().StartsWith('{')) { try { $json = $text | ConvertFrom-Json } catch { $json = $null } }
    return [pscustomobject]@{ Status = [int](Get-PlayField $r 'Status'); Text = $text; Json = $json }
}

function ConvertTo-Base64Url([byte[]] $Bytes) { return [Convert]::ToBase64String($Bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_') }

function Get-PlayAccessToken([string] $KeyPath) {
    $key = Get-Content -LiteralPath $KeyPath -Raw -Encoding utf8 | ConvertFrom-Json
    $email = [string](Get-PlayField $key 'client_email'); $pem = [string](Get-PlayField $key 'private_key')
    if (-not $email -or -not $pem) { Stop-Play 'key-invalid' 'the key file lacks client_email or private_key' }
    $audience = [string](Get-PlayField $key 'token_uri'); if (-not $audience) { $audience = 'https://oauth2.googleapis.com/token' }
    $iat = (Get-PlayNow).ToUnixTimeSeconds()
    $header = ConvertTo-Base64Url ([Text.Encoding]::UTF8.GetBytes('{"alg":"RS256","typ":"JWT"}'))
    $claims = ConvertTo-Base64Url ([Text.Encoding]::UTF8.GetBytes((@{ iss = $email; scope = $script:PlayScope; aud = $audience; iat = $iat; exp = $iat + 3300 } | ConvertTo-Json -Compress)))
    $rsa = [System.Security.Cryptography.RSA]::Create()
    try {
        try { $rsa.ImportFromPem($pem) } catch { Stop-Play 'key-invalid' 'the private key could not be read' }
        $signature = ConvertTo-Base64Url ($rsa.SignData([Text.Encoding]::ASCII.GetBytes("$header.$claims"), [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1))
    } finally { $rsa.Dispose() }
    $r = Invoke-PlayApi 'POST' $audience -Form ([ordered]@{ grant_type = 'urn:ietf:params:oauth:grant-type:jwt-bearer'; assertion = "$header.$claims.$signature" })
    $token = [string](Get-PlayField $r.Json 'access_token')
    if ($r.Status -ne 200 -or -not $token) { Stop-Play 'auth-failed' "the token request answered HTTP $($r.Status)" }
    return $token
}

# --- API operations ---------------------------------------------------------------------------------------------

function Get-PlayTrackUri([string] $Package, [string] $Track) { return "$($script:PlayApiRoot)/$Package/tracks/$([uri]::EscapeDataString($Track))/releases" }

function New-PlayEdit([string] $Package, [string] $Token) {
    $r = Invoke-PlayApi 'POST' "$($script:PlayApiRoot)/$Package/edits" @{} -Token $Token
    $id = [string](Get-PlayField $r.Json 'id')
    if ($r.Status -ne 200 -or -not $id) { Stop-Play 'edit-refused' "edits.insert for $Package answered HTTP $($r.Status)" }
    return $id
}

function Remove-PlayEdit([string] $Package, [string] $EditId, [string] $Token) {
    return (Invoke-PlayApi 'DELETE' "$($script:PlayApiRoot)/$Package/edits/$EditId" -Token $Token).Status
}

# The release lifecycle of one track: a GET that opens no edit. It can add a stop and never clears one (rule 20).
function Get-PlayLifecycle([string] $Package, [string] $Track, [string] $Token) {
    $r = Invoke-PlayApi 'GET' (Get-PlayTrackUri $Package $Track) -Token $Token
    $releases = @(@(Get-PlayField $r.Json 'releases') | Where-Object { $null -ne $_ })
    return [pscustomobject]@{
        track = $Track; observedAt = (Get-PlayNow).ToString('o'); available = ($r.Status -eq 200); httpStatus = $r.Status
        releases = @($releases | ForEach-Object { [pscustomobject]@{ name = Get-PlayField $_ 'name'; status = Get-PlayField $_ 'status'
            lifecycle = Get-PlayField $_ 'releaseLifecycleState'; versionCodes = @(Get-PlayField $_ 'versionCodes') } })
    }
}

# The stop code of a failed call: the refusal kind when it says something, else the caller's default.
function Get-PlayStopCode($Response, [string] $Default) {
    $k = Get-PlayRefusal $Response
    if ($k -in 'ok', 'refused') { return $Default }
    return $k
}

function Get-PlayRefusal($Response) {
    $s = $Response.Status; $t = [string]$Response.Text
    if ($s -ge 200 -and $s -lt 300) { return 'ok' }
    if ($s -eq 0 -or $s -ge 500 -or $s -eq 408) { return 'indeterminate' }
    if ($t -match 'CHANGES_ALREADY_IN_REVIEW') { return 'already-in-review' }
    if ($t -match '(?i)edit has been deleted') { return 'edit-deleted' }
    if ($s -eq 400 -and $t -match 'changesNotSentForReview') { return 'held-mode-required' }
    return 'refused'
}

# One edit, committed once (rule 28). The guard rides on both modes (rule 29); the held mode is tried only after the
# refusal that names its parameter (rule 18); no commit is ever repeated. The caller's last gate runs before this call.
function Invoke-PlayCommit([string] $Package, [string] $EditId, [string] $Token) {
    $base = "$($script:PlayApiRoot)/$Package/edits/${EditId}:commit"
    $requests = [System.Collections.Generic.List[object]]::new()
    $outcome = $null
    $modes = @(@{ mode = 'automatic'; uri = "${base}?$($script:PlayGuard)" })
    $i = 0
    while ($i -lt $modes.Count) {
        $m = $modes[$i]; $i++
        $r = Invoke-PlayApi 'POST' $m.uri -Token $Token
        $kind = Get-PlayRefusal $r
        $requests.Add([pscustomobject]@{ mode = $m.mode; uri = $m.uri; status = $r.Status; kind = $kind })
        if ($kind -eq 'ok') { $outcome = "committed-$($m.mode)"; break }
        if ($kind -eq 'held-mode-required' -and $m.mode -eq 'automatic') { $modes += @{ mode = 'held'; uri = "${base}?changesNotSentForReview=true&$($script:PlayGuard)" }; continue }
        $outcome = switch ($kind) {
            'indeterminate' { 'indeterminate' }
            'already-in-review' { 'stopped-already-in-review' }
            'edit-deleted' { 'stopped-edit-invalidated' }
            default { 'stopped-refused' }
        }
        break
    }
    return [pscustomobject]@{ outcome = $outcome; requests = @($requests) }
}

function Write-PlayRecord([string] $Dir, [string] $Name, $Record) {
    New-Item -ItemType Directory -Force $Dir | Out-Null
    $path = Join-Path $Dir $Name
    $Record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $path -Encoding utf8
    return $path
}

function Get-PlayStatePath($Plan, [string] $Package) { return Join-Path (Join-Path $Plan.releaseDir 'play') "$Package.state.json" }

# --- the three live modes ---------------------------------------------------------------------------------------

# Read access and edit rights without committing anything: insert, read each track of the app, validate, delete.
# Upload and commit rights are proven only by the authorized upload itself (Unverified until then).
function Invoke-PlayAccess($Plan, [string] $Token) {
    $results = foreach ($app in $Plan.apps) {
        $lock = Enter-PlayAppLock $app.package
        $edit = $null; $steps = [System.Collections.Generic.List[object]]::new(); $ok = $true
        try {
            $edit = New-PlayEdit $app.package $Token
            $steps.Add([pscustomobject]@{ step = 'edits.insert'; ok = $true })
            foreach ($a in $app.artifacts) {
                $r = Invoke-PlayApi 'GET' "$($script:PlayApiRoot)/$($app.package)/edits/$edit/tracks/$([uri]::EscapeDataString($a.track))" -Token $Token
                $readable = $r.Status -in 200, 404
                if (-not $readable) { $ok = $false }
                $steps.Add([pscustomobject]@{ step = "edits.tracks.get $($a.track)"; ok = $readable; httpStatus = $r.Status })
            }
            $v = Invoke-PlayApi 'POST' "$($script:PlayApiRoot)/$($app.package)/edits/${edit}:validate" -Token $Token
            $steps.Add([pscustomobject]@{ step = 'edits.validate (empty edit, informative only)'; ok = ($v.Status -eq 200); httpStatus = $v.Status })
        } catch {
            if ($_.Exception.Message -notlike 'STOP *') { throw }
            $ok = $false; $steps.Add([pscustomobject]@{ step = 'stopped'; ok = $false; detail = $_.Exception.Message })
        } finally {
            if ($edit) { $deleted = Remove-PlayEdit $app.package $edit $Token; $steps.Add([pscustomobject]@{ step = 'edits.delete'; ok = ($deleted -in 200, 204); httpStatus = $deleted }); if ($deleted -notin 200, 204) { $ok = $false } }
            $lock.Dispose()
        }
        [pscustomobject]@{ package = $app.package; readAndEditAccess = $ok; uploadAndCommitRights = 'Unverified until the authorized upload'; steps = @($steps) }
    }
    return @($results)
}

# The guarded publication of one app's batch. Returns the record; a stop or an indeterminate commit ends the run.
function Invoke-PlayPublishApp($Plan, $App, [string] $Token, [string] $ObservationPath) {
    $statePath = Get-PlayStatePath $Plan $App.package
    if (Test-Path -LiteralPath $statePath) {
        $prior = Read-PlayJson $statePath 'the release state'
        if ((Get-PlayField $prior 'version') -eq $Plan.version) { Stop-Play 'already-committed' "$($App.package) already ended in '$($prior.outcome)' for $($Plan.version): never a second commit; read back instead" }
    }
    Test-PlayConsoleObservation $ObservationPath $App.package $App.expectedPendingChanges
    $lock = Enter-PlayAppLock $App.package
    $edit = $null; $committed = $false
    $record = [ordered]@{ package = $App.package; version = $Plan.version; authorizationSha256 = $Plan.authorizationSha256; startedAt = (Get-PlayNow).ToString('o')
        artifacts = @($App.artifacts | ForEach-Object { [pscustomobject]@{ key = $_.key; track = $_.track; versionCode = $_.versionCode; sha256 = $_.sha256 } })
        editId = $null; guard = $script:PlayGuard; outcome = $null; commitRequests = @(); lifecycleBeforeCommit = @(); reconcile = @() }
    try {
        $edit = New-PlayEdit $App.package $Token
        $record.editId = $edit
        $stored = Invoke-PlayApi 'GET' "$($script:PlayApiRoot)/$($App.package)/edits/$edit/bundles" -Token $Token
        $present = @(@(Get-PlayField $stored.Json 'bundles') | Where-Object { $null -ne $_ })
        foreach ($a in $App.artifacts) {
            $same = @($present | Where-Object { [int64](Get-PlayField $_ 'versionCode') -eq $a.versionCode })
            if ($same.Count) {
                if ([string](Get-PlayField $same[0] 'sha256') -ne $a.sha256) { Stop-Play 'artifact-identity' "versionCode $($a.versionCode) is already stored with other bytes" }
                continue
            }
            $up = Invoke-PlayApi 'POST' "$($script:PlayUploadRoot)/$($App.package)/edits/$edit/bundles?uploadType=media" -FilePath $a.file -Token $Token
            if ($up.Status -ne 200 -or [int64](Get-PlayField $up.Json 'versionCode') -ne $a.versionCode) { Stop-Play (Get-PlayStopCode $up 'upload-failed') "bundle upload of $($a.key) answered HTTP $($up.Status) (versionCode expected $($a.versionCode))" }
        }
        foreach ($a in $App.artifacts) {
            $body = @{ track = $a.track; releases = @(@{ name = $Plan.version; versionCodes = @([string]$a.versionCode); status = $a.status
                releaseNotes = @($Plan.notes | ForEach-Object { @{ language = $_.language; text = $_.text } }) }) }
            $t = Invoke-PlayApi 'PUT' "$($script:PlayApiRoot)/$($App.package)/edits/$edit/tracks/$([uri]::EscapeDataString($a.track))" $body -Token $Token
            if ($t.Status -ne 200) { Stop-Play (Get-PlayStopCode $t 'track-update-failed') "edits.tracks.update $($a.track) answered HTTP $($t.Status)" }
        }
        $v = Invoke-PlayApi 'POST' "$($script:PlayApiRoot)/$($App.package)/edits/${edit}:validate" -Token $Token
        if ($v.Status -ne 200) { Stop-Play (Get-PlayStopCode $v 'validate-failed') "edits.validate answered HTTP $($v.Status)" }

        # Immediately before the commit: a fresh observation, and no track of the app reported in review.
        Test-PlayConsoleObservation $ObservationPath $App.package $App.expectedPendingChanges
        $tracks = @($script:PlayArtifactApp.Keys | Where-Object { $script:PlayArtifactApp[$_] -eq $App.package } | ForEach-Object { $script:PlayArtifactTracks[$_] } | Select-Object -Unique)
        $life = @($tracks | ForEach-Object { Get-PlayLifecycle $App.package $_ $Token })
        $record.lifecycleBeforeCommit = $life
        $inReview = @($life | ForEach-Object { $_.releases } | Where-Object { $_.lifecycle -eq 'RELEASE_LIFECYCLE_STATE_IN_REVIEW' })
        if ($inReview.Count) { Stop-Play 'review-active' "the release lifecycle reports $($inReview.Count) release(s) of $($App.package) in review" }

        $commit = Invoke-PlayCommit $App.package $edit $Token
        $record.commitRequests = $commit.requests
        $record.outcome = $commit.outcome
        if ($commit.outcome -like 'committed-*') { $committed = $true }
        elseif ($commit.outcome -eq 'indeterminate') {
            $committed = $true   # the edit may or may not exist now; it is never deleted or retried
            $record.reconcile = @($App.artifacts | ForEach-Object { Get-PlayLifecycle $App.package $_.track $Token })
        }
    } catch {
        if ($_.Exception.Message -notlike 'STOP *') { $record.outcome = 'could-not-run'; $record.error = $_.Exception.Message; throw }
        if (-not $record.outcome) { $record.outcome = ($_.Exception.Message -replace '^STOP ([^:]+):.*$', 'stopped-$1') }
        $record.stop = $_.Exception.Message
    } finally {
        if ($edit -and -not $committed) { $record.editDeleteStatus = Remove-PlayEdit $App.package $edit $Token }
        $lock.Dispose()
    }
    $record.finishedAt = (Get-PlayNow).ToString('o')
    $dir = Join-Path $Plan.releaseDir 'play'
    $stamp = (Get-PlayNow).ToString('yyyyMMddTHHmmss')
    $null = Write-PlayRecord $dir "$($App.package)-$stamp.record.json" $record
    if ($record.outcome -like 'committed-*' -or $record.outcome -eq 'indeterminate') {
        $null = Write-PlayRecord $dir "$($App.package).state.json" ([ordered]@{ version = $Plan.version; package = $App.package; outcome = $record.outcome; at = $record.finishedAt })
    }
    return [pscustomobject]$record
}

# After the publishing edit has ended: configured tracks (an edit read) and the release lifecycle (a GET), kept
# apart. Review, claims, declarations and public serving are named as not established here (rule 20).
function Invoke-PlayReadBack($Plan, [string] $Token) {
    $results = foreach ($app in $Plan.apps) {
        $lock = Enter-PlayAppLock $app.package
        $edit = $null; $tracks = [System.Collections.Generic.List[object]]::new()
        try {
            $edit = New-PlayEdit $app.package $Token
            foreach ($a in $app.artifacts) {
                $r = Invoke-PlayApi 'GET' "$($script:PlayApiRoot)/$($app.package)/edits/$edit/tracks/$([uri]::EscapeDataString($a.track))" -Token $Token
                $release = @(@(Get-PlayField $r.Json 'releases') | Where-Object { $null -ne $_ -and ([string]$a.versionCode) -in @(Get-PlayField $_ 'versionCodes') })
                $problems = @()
                if ($r.Status -ne 200) { $problems += "HTTP $($r.Status)" }
                elseif ($release.Count -ne 1) { $problems += "no single release carries versionCode $($a.versionCode)" }
                else {
                    if ((Get-PlayField $release[0] 'status') -ne $a.status) { $problems += "status $(Get-PlayField $release[0] 'status') (ordered $($a.status))" }
                    $langs = @(@(Get-PlayField $release[0] 'releaseNotes') | ForEach-Object { Get-PlayField $_ 'language' } | Sort-Object)
                    if (($langs -join ',') -ne (($script:PlayNoteLanguages | Sort-Object) -join ',')) { $problems += "note languages $($langs -join ',')" }
                    foreach ($n in @(Get-PlayField $release[0] 'releaseNotes')) {
                        $want = @($Plan.notes | Where-Object language -eq (Get-PlayField $n 'language'))
                        if ($want.Count -ne 1 -or $want[0].text -ne (Get-PlayField $n 'text')) { $problems += "note text differs for $(Get-PlayField $n 'language')" }
                    }
                }
                $tracks.Add([pscustomobject]@{ track = $a.track; versionCode = $a.versionCode; configured = $(if ($problems.Count) { 'FAIL' } else { 'PASS' }); problems = $problems })
            }
        } finally {
            if ($edit) { $null = Remove-PlayEdit $app.package $edit $Token }
            $lock.Dispose()
        }
        [pscustomobject]@{
            package = $app.package; configuredTracks = @($tracks)
            releaseLifecycle = @($app.artifacts | ForEach-Object { Get-PlayLifecycle $app.package $_.track $Token })
            notEstablishedHere = @('app-wide review and verdict: Console Publishing overview', 'claims and declarations: Console Policy status and App content', 'public serving: store page and served artifact (read-play-public.ps1)')
        }
    }
    return @($results)
}
