#requires -Version 7.0
<#
.SYNOPSIS
    Exercise tools/release/_play-publisher.ps1 (TOURST-0101, GOOGLE-PLAY 0.4 rules 18, 19, 20, 22, 28, 29) against a fake
    Play transport: the release binding, the Console observation, the serialization lock, the token request, both commit
    modes with the review guard, the specific held fallback, review stops, invalidation, indeterminate responses, the
    access probe and the read-back. Opens no connection and reads no real key.
.NOTES
    Exit codes: 0 all cases pass, 1 a case fails, 2 the fixture could not run.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_play-publisher.ps1')

$dir = Join-Path ([IO.Path]::GetTempPath()) "tourist-play-publisher-$PID"
$script:cases = 0
$script:fx = 0
$script:Sim = $null
$savedKey = $env:SZA_PLAY_SERVICE_ACCOUNT_JSON
$now = [datetimeoffset]'2026-11-22T12:00:00+01:00'
$guard = 'changesInReviewBehavior=ERROR_IF_IN_REVIEW'
$phone = 'com.sza.tourist'; $face = 'com.sza.tourist.watchface'

function Assert-That([string] $Name, [bool] $Condition, [string] $Detail = '') {
    $script:cases++
    if (-not $Condition) { throw "$Name - FAILED $Detail" }
}
function Assert-Stop([string] $Name, [scriptblock] $Action, [string] $Code) {
    $script:cases++
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -like "STOP ${Code}:*") { return }
        throw "$Name - expected STOP $Code | actual $($_.Exception.Message)"
    }
    throw "$Name - expected STOP $Code | actual no stop"
}

function New-Reply([int] $Status, $Object = $null) {
    $body = if ($null -eq $Object) { '' } elseif ($Object -is [string]) { $Object } else { $Object | ConvertTo-Json -Depth 8 -Compress }
    return [pscustomobject]@{ Status = $Status; Body = $body }
}

function New-Sim {
    return @{ calls = [System.Collections.Generic.List[string]]::new(); commit = @(); commitIx = 0; tracks = @{}; lifecycle = @{}; bundles = @()
        codes = @{}; uploadHook = $null; trackPut = $null; trackGet = 200; deletes = 0; inserts = 0; tokenForm = $null }
}
function Get-Calls([string] $Pattern) { return ,@($script:Sim.calls | Where-Object { $_ -match $Pattern }) }

$script:PlayTransport = {
    param($Method, $Uri, $Body, $FilePath, $Token, $Form)
    $s = $script:Sim; $s.calls.Add("$Method $Uri")
    $package = if ($Uri -match 'applications/([^/]+)/') { $Matches[1] } else { '' }
    if ($Uri -eq 'https://oauth2.example/token') { $s.tokenForm = $Form; return New-Reply 200 @{ access_token = 'tok' } }
    if ($Method -eq 'POST' -and $Uri -match '/edits$') { $s.inserts++; return New-Reply 200 @{ id = 'E1' } }
    if ($Method -eq 'DELETE') { $s.deletes++; return New-Reply 204 }
    if ($Method -eq 'GET' -and $Uri -match '/edits/E1/bundles$') { return New-Reply 200 @{ bundles = $s.bundles } }
    if ($Method -eq 'POST' -and $Uri -match '/upload/.*bundles\?uploadType=media$') {
        if ($s.uploadHook) { & $s.uploadHook }
        $leaf = Split-Path $FilePath -Leaf
        return New-Reply 200 @{ versionCode = $s.codes[$leaf]; sha256 = (Get-FileHash -LiteralPath $FilePath -Algorithm SHA256).Hash.ToLowerInvariant() }
    }
    if ($Method -eq 'PUT' -and $Uri -match '/edits/E1/tracks/(.+)$') {
        if ($s.trackPut) { return $s.trackPut }
        $s.tracks["$package|$([uri]::UnescapeDataString($Matches[1]))"] = $Body
        return New-Reply 200 @{ track = [uri]::UnescapeDataString($Matches[1]) }
    }
    if ($Method -eq 'GET' -and $Uri -match '/edits/E1/tracks/(.+)$') {
        $key = "$package|$([uri]::UnescapeDataString($Matches[1]))"
        if ($s.trackGet -ne 200) { return New-Reply $s.trackGet 'denied' }
        if ($s.tracks.ContainsKey($key)) { return New-Reply 200 $s.tracks[$key] }
        return New-Reply 200 @{ track = 'x'; releases = @() }
    }
    if ($Method -eq 'POST' -and $Uri -match ':validate$') { return New-Reply 200 @{} }
    if ($Method -eq 'POST' -and $Uri -match ':commit\?') { $r = $s.commit[$s.commitIx]; $s.commitIx++; return $r }
    if ($Method -eq 'GET' -and $Uri -match '/tracks/([^/]+)/releases$') {
        $track = [uri]::UnescapeDataString($Matches[1])
        if ($s.lifecycle.ContainsKey("$package|$track")) { return $s.lifecycle["$package|$track"] }
        return New-Reply 200 @{ releases = @() }
    }
    return New-Reply 404 "unrouted $Method $Uri"
}

function ConvertTo-Hash([string] $Text) { return [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-', '').ToLowerInvariant() }

# A throw-away release folder: verdicts, three AABs, notes, the authorization and a history. -Mutate edits the objects
# before they are written; -After edits the written files.
function New-Fixture([scriptblock] $Mutate = $null, [scriptblock] $After = $null) {
    $script:fx++
    $root = Join-Path $dir "rel$($script:fx)"
    $pkgDir = Join-Path $root 'packages'
    New-Item -ItemType Directory -Force $pkgDir | Out-Null
    $version = '2.61.1180.100'
    $spec = [ordered]@{ 'phone-store' = @{ app = $phone; code = 261180100; track = 'internal' }
        'wear-store' = @{ app = $phone; code = 261180106; track = 'wear:internal' }
        'watchface' = @{ app = $face; code = 261180100; track = 'wear:internal' } }
    $files = @{}; $hashes = @{}
    foreach ($key in $spec.Keys) {
        $files[$key] = "tourist-$key-$version.aab"
        [IO.File]::WriteAllBytes((Join-Path $pkgDir $files[$key]), [Text.Encoding]::UTF8.GetBytes("aab $key $($script:fx)"))
        $hashes[$key] = (Get-FileHash -LiteralPath (Join-Path $pkgDir $files[$key]) -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $f = @{}
    $f.preflight = [ordered]@{ verdict = 'PASS'; version = $version
        checks = @('play-version', 'play-target-api', 'play-reach', 'play-fgs' | ForEach-Object { [ordered]@{ id = $_; status = 'PASS'; detail = 'ok' } })
        artifacts = @($spec.Keys | ForEach-Object { [ordered]@{ key = $_; kind = 'aab'; file = $files[$_]; sha256 = $hashes[$_] } }) }
    $f.facts = [ordered]@{ version = $version; packages = [ordered]@{} }
    foreach ($key in $spec.Keys) { $f.facts.packages[$key] = [ordered]@{ applicationId = $spec[$key].app; versionCode = $spec[$key].code } }
    $f.notes = [ordered]@{ 'en-US' = 'English note'; 'ru-RU' = 'Russian note'; 'uk' = 'Ukrainian note' }
    $f.history = [ordered]@{ apps = [ordered]@{ $phone = [ordered]@{ usedVersionCodes = @(261117170, 261117176) }; $face = [ordered]@{ usedVersionCodes = @(261117170) } } }
    $art = { param($k, $status) [ordered]@{ key = $k; sha256 = $hashes[$k]; versionCode = $spec[$k].code; track = $spec[$k].track; status = $status } }
    $f.auth = [ordered]@{ version = $version; releaseDir = $root; ownerOrder = 'owner, 2026-11-22, release 2.61.1180.100'; authorizedOn = '2026-11-22'
        notes = 'notes.json'; notesSha256 = ''
        apps = @([ordered]@{ package = $phone; expectedPendingChanges = 0; artifacts = @((& $art 'phone-store' 'draft'), (& $art 'wear-store' 'draft')) },
            [ordered]@{ package = $face; expectedPendingChanges = 0; artifacts = @((& $art 'watchface' 'draft')) }) }
    $f.root = $root
    if ($Mutate) { & $Mutate $f }
    $json = { param($o, $name) $o | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $root $name) -Encoding utf8 }
    & $json $f.notes 'notes.json'
    if (-not $f.auth.notesSha256) { $f.auth.notesSha256 = (Get-FileHash -LiteralPath (Join-Path $root 'notes.json') -Algorithm SHA256).Hash.ToLowerInvariant() }
    & $json $f.preflight 'preflight.json'
    $f.verdict = [ordered]@{ verdict = 'PASS'; shippable = $true; dryRun = $false; version = $version
        preflightSha256 = (Get-FileHash -LiteralPath (Join-Path $root 'preflight.json') -Algorithm SHA256).Hash.ToLowerInvariant() }
    if ($f.ContainsKey('verdictMutate')) { & $f.verdictMutate $f.verdict }
    & $json $f.verdict 'release-verdict.json'
    & $json $f.facts 'play-facts.json'
    & $json $f.history 'history.json'
    & $json $f.auth 'play-authorization.json'
    if ($After) { & $After $f }
    $f.authPath = Join-Path $root 'play-authorization.json'; $f.historyPath = Join-Path $root 'history.json'
    $f.codes = @{}; foreach ($key in $spec.Keys) { $f.codes[$files[$key]] = $spec[$key].code }
    return $f
}

function Get-Plan($f) { return Resolve-PlayRelease $f.authPath $f.historyPath }

function New-Observation($f, [hashtable] $Over = @{}) {
    $apps = [ordered]@{}
    foreach ($p in $phone, $face) { $apps[$p] = [ordered]@{ observedAt = $now.AddMinutes(-2).ToString('o'); inReview = $false; pendingChanges = 0; consoleWritesQuiet = $true } }
    foreach ($p in $Over.Keys) { foreach ($k in $Over[$p].Keys) { if ($null -eq $Over[$p][$k]) { $apps[$p].Remove($k) } else { $apps[$p][$k] = $Over[$p][$k] } } }
    $path = Join-Path $f.root "observation-$($script:cases).json"
    [ordered]@{ apps = $apps } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding utf8
    return $path
}

function Start-Run($f, [string] $Package = $phone, [hashtable] $ObsOver = @{}) {
    $script:Sim = New-Sim
    $script:Sim.codes = $f.codes
    $script:Sim.commit = @(New-Reply 200 @{})
    $plan = Get-Plan $f
    return @{ plan = $plan; app = @($plan.apps | Where-Object package -eq $Package)[0]; obs = (New-Observation $f $ObsOver) }
}

try {
    New-Item -ItemType Directory -Force $dir | Out-Null
    $script:PlayNow = $now
    $script:PlayLockDir = Join-Path $dir 'locks'

    # --- the release binding (offline, no transport call) ---------------------------------------------------------
    $script:Sim = New-Sim
    $f = New-Fixture
    $plan = Get-Plan $f
    Assert-That 'plan: two apps, three artifacts' ($plan.apps.Count -eq 2 -and ($plan.apps | ForEach-Object { $_.artifacts.Count } | Measure-Object -Sum).Sum -eq 3)
    Assert-That 'plan: one batch holds both same-app artifacts' (@($plan.apps | Where-Object package -eq $phone)[0].artifacts.Count -eq 2)
    Assert-That 'plan: makes no request' ($script:Sim.calls.Count -eq 0)
    Assert-That 'plan: notes in console codes' ((($plan.notes.language) -join ',') -eq 'en-US,ru-RU,uk')
    Assert-Stop 'preflight not PASS' { Get-Plan (New-Fixture { param($x) $x.preflight.verdict = 'FAIL' }) } 'no-preflight-pass'
    Assert-Stop 'dry-run verdict' { Get-Plan (New-Fixture { param($x) $x.verdictMutate = { param($v) $v.dryRun = $true } }) } 'no-release-pass'
    Assert-Stop 'verdict not shippable' { Get-Plan (New-Fixture { param($x) $x.verdictMutate = { param($v) $v.shippable = $false } }) } 'no-release-pass'
    Assert-Stop 'verdict names another pre-flight' { Get-Plan (New-Fixture { param($x) $x.verdictMutate = { param($v) $v.preflightSha256 = ('0' * 64) } }) } 'no-release-pass'
    Assert-Stop 'first use is OPEN' { Get-Plan (New-Fixture { param($x) $x.preflight.checks[3].status = 'OPEN' }) } 'play-check-not-pass'
    Assert-Stop 'no prior artifact' { Get-Plan (New-Fixture { param($x) $x.history.apps[$phone].usedVersionCodes = @() }) } 'first-aab'
    Assert-Stop 'code already used' { Get-Plan (New-Fixture { param($x) $x.history.apps[$phone].usedVersionCodes = @(261180100) }) } 'version-code'
    Assert-Stop 'artifact bytes changed' { Get-Plan (New-Fixture -After { param($x) [IO.File]::WriteAllText((Join-Path $x.root 'packages\tourist-watchface-2.61.1180.100.aab'), 'other') }) } 'artifact-mismatch'
    Assert-Stop 'authorization hash differs' { Get-Plan (New-Fixture { param($x) $x.auth.apps[0].artifacts[0].sha256 = ('a' * 64) }) } 'artifact-mismatch'
    Assert-Stop 'facts version code differs' { Get-Plan (New-Fixture { param($x) $x.facts.packages['watchface'].versionCode = 1 }) } 'artifact-mismatch'
    Assert-Stop 'wrong track for the artifact' { Get-Plan (New-Fixture { param($x) $x.auth.apps[0].artifacts[1].track = 'internal' }) } 'track-mismatch'
    Assert-Stop 'artifact of the other app' { Get-Plan (New-Fixture { param($x) $x.auth.apps[1].artifacts[0].key = 'phone-store' }) } 'authorization-invalid'
    Assert-Stop 'staged rollout refused' { Get-Plan (New-Fixture { param($x) $x.auth.apps[0].artifacts[0].status = 'inProgress' }) } 'authorization-invalid'
    Assert-Stop 'uk-UA notes' { Get-Plan (New-Fixture { param($x) $x.notes = [ordered]@{ 'en-US' = 'a'; 'ru-RU' = 'b'; 'uk-UA' = 'c' } }) } 'notes-invalid'
    Assert-Stop 'note over 500' { Get-Plan (New-Fixture { param($x) $x.notes['uk'] = 'x' * 501 }) } 'notes-invalid'
    Assert-Stop 'notes hash differs' { Get-Plan (New-Fixture { param($x) $x.auth.notesSha256 = ('b' * 64) }) } 'notes-mismatch'
    Assert-Stop 'no owner order' { Get-Plan (New-Fixture { param($x) $x.auth.ownerOrder = '' }) } 'authorization-incomplete'

    # --- the key path ---------------------------------------------------------------------------------------------
    $rsa = [System.Security.Cryptography.RSA]::Create(2048)
    $keyFile = Join-Path $dir 'service-account.json'
    [ordered]@{ client_email = 'publisher@example.iam'; private_key = $rsa.ExportPkcs8PrivateKeyPem(); token_uri = 'https://oauth2.example/token' } | ConvertTo-Json | Set-Content -LiteralPath $keyFile -Encoding utf8
    $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = $null
    Assert-Stop 'key variable unset' { Get-PlayKeyPath } 'key-missing'
    $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = Join-Path $dir 'absent.json'
    Assert-Stop 'key file absent' { Get-PlayKeyPath } 'key-missing'
    $inRepo = Join-Path $script:RepoRoot 'temp\play-selftest-key.json'
    New-Item -ItemType Directory -Force (Split-Path $inRepo) | Out-Null
    Set-Content -LiteralPath $inRepo 'x'
    try { $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = $inRepo; Assert-Stop 'key inside the repository' { Get-PlayKeyPath } 'key-in-repository' }
    finally { Remove-Item -LiteralPath $inRepo -ErrorAction SilentlyContinue }
    $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = $keyFile
    Assert-That 'key outside every repository is accepted' ((Get-PlayKeyPath) -eq (Resolve-Path $keyFile).Path)

    # --- the token request ------------------------------------------------------------------------------------------
    $script:Sim = New-Sim
    $token = Get-PlayAccessToken $keyFile
    $parts = ([string]$script:Sim.tokenForm.assertion).Split('.')
    $b64 = { param($s) $p = $s.Replace('-', '+').Replace('_', '/'); [Convert]::FromBase64String($p.PadRight($p.Length + (4 - $p.Length % 4) % 4, '=')) }
    $claims = [Text.Encoding]::UTF8.GetString((& $b64 $parts[1])) | ConvertFrom-Json
    Assert-That 'token: returned' ($token -eq 'tok')
    Assert-That 'token: JWT signed RS256 and verifiable' ($parts.Count -eq 3 -and $rsa.VerifyData([Text.Encoding]::ASCII.GetBytes("$($parts[0]).$($parts[1])"), (& $b64 $parts[2]), [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1))
    Assert-That 'token: scope and issuer' ($claims.scope -eq $script:PlayScope -and $claims.iss -eq 'publisher@example.iam' -and $claims.aud -eq 'https://oauth2.example/token')
    Assert-That 'token: grant type' ($script:Sim.tokenForm.grant_type -eq 'urn:ietf:params:oauth:grant-type:jwt-bearer')

    # --- the Console observation (rules 20, 29) ---------------------------------------------------------------------
    $f = New-Fixture
    Test-PlayConsoleObservation (New-Observation $f) $phone 0
    $script:cases++
    Assert-Stop 'observation stale' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ observedAt = $now.AddMinutes(-20).ToString('o') } }) $phone 0 } 'observation-stale'
    Assert-Stop 'submission in review' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ inReview = $true } }) $phone 0 } 'review-active'
    Assert-Stop 'review state missing' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ inReview = $null } }) $phone 0 } 'review-unknown'
    Assert-Stop 'review state not a boolean' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ inReview = 'no' } }) $phone 0 } 'review-unknown'
    Assert-Stop 'no entry for the app' { Test-PlayConsoleObservation (New-Observation $f) 'com.other' 0 } 'review-unknown'
    Assert-Stop 'pending changes differ from the order' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ pendingChanges = 3 } }) $phone 0 } 'pending-mismatch'
    Assert-Stop 'pending changes uncounted' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ pendingChanges = $null } }) $phone 0 } 'pending-unknown'
    Assert-Stop 'Console writes not attested' { Test-PlayConsoleObservation (New-Observation $f @{ $phone = @{ consoleWritesQuiet = $false } }) $phone 0 } 'console-write'

    # --- publish: automatic commit, one edit, the guard (rules 28, 29) -------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    $commits = Get-Calls ':commit'
    Assert-That 'automatic: committed-automatic' ($rec.outcome -eq 'committed-automatic') $rec.outcome
    Assert-That 'automatic: one edit for the same-app batch' ((Get-Calls '^POST .*/applications/[^/]+/edits$').Count -eq 1)
    Assert-That 'automatic: both bundles uploaded in it' ((Get-Calls '/upload/').Count -eq 2)
    Assert-That 'automatic: both tracks set in it' ((Get-Calls '^PUT ').Count -eq 2 -and $script:Sim.tracks.ContainsKey("$phone|internal") -and $script:Sim.tracks.ContainsKey("$phone|wear:internal"))
    Assert-That 'automatic: exactly one commit' ($commits.Count -eq 1)
    Assert-That 'automatic: the guard is sent' ($commits[0] -like "*:commit?$guard")
    Assert-That 'automatic: no held parameter' ($commits[0] -notlike '*changesNotSentForReview*')
    Assert-That 'automatic: committed edit is not deleted' ($script:Sim.deletes -eq 0)
    Assert-That 'automatic: release carries the notes and the version name' (@($script:Sim.tracks["$phone|internal"].releases[0].releaseNotes).Count -eq 3 -and $script:Sim.tracks["$phone|internal"].releases[0].name -eq '2.61.1180.100')
    Assert-That 'automatic: the other app is untouched' ((Get-Calls "applications/$face/").Count -eq 0)
    Assert-That 'automatic: state written' ((Get-Content (Get-PlayStatePath $r.plan $phone) -Raw | ConvertFrom-Json).outcome -eq 'committed-automatic')
    Assert-That 'automatic: record holds no token or key' (-not ((Get-Content (Join-Path $r.plan.releaseDir 'play\*.record.json') -Raw) -match 'tok"|private_key|BEGIN'))
    Assert-Stop 'second publish of a committed app' { Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs } 'already-committed'
    Assert-That 'no second commit' ((Get-Calls ':commit').Count -eq 1)

    # --- publish: the face is its own batch -----------------------------------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f $face
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'face: own edit and commit' ($rec.outcome -eq 'committed-automatic' -and (Get-Calls ':commit').Count -eq 1 -and (Get-Calls "applications/$phone/").Count -eq 0)

    # --- publish: the held fallback, only on the specific refusal (rule 18) ---------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 'Changes cannot be sent for review automatically. Set changesNotSentForReview to true.'), (New-Reply 200 @{}))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    $commits = Get-Calls ':commit'
    Assert-That 'held: committed-held' ($rec.outcome -eq 'committed-held') $rec.outcome
    Assert-That 'held: automatic then held, no more' ($commits.Count -eq 2 -and $commits[0] -notlike '*changesNotSentForReview*')
    Assert-That 'held: the held request carries the same guard' ($commits[1] -like '*changesNotSentForReview=true*' -and $commits[1] -like "*$guard*")
    Assert-That 'held: the record names the qualifying refusal and the mode that landed' ($rec.commitRequests[0].kind -eq 'held-mode-required' -and $rec.commitRequests[1].mode -eq 'held')

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 'Invalid release: something else is wrong'), (New-Reply 200 @{}))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'other 400: no fallback, one commit, edit deleted' ($rec.outcome -eq 'stopped-refused' -and (Get-Calls ':commit').Count -eq 1 -and $script:Sim.deletes -eq 1) $rec.outcome
    Assert-That 'other 400: no state, a rerun stays possible' (-not (Test-Path (Get-PlayStatePath $r.plan $phone)))

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 'Changes cannot be sent for review automatically.'), (New-Reply 400 'Changes cannot be sent for review automatically.'))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'refusal without the parameter name: no fallback' ($rec.outcome -eq 'stopped-refused' -and (Get-Calls ':commit').Count -eq 1)

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 'Changes cannot be sent for review automatically; use changesNotSentForReview'), (New-Reply 400 'denied, CHANGES_ALREADY_IN_REVIEW'))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'held refused too: stop, two requests, never a third' ($rec.outcome -eq 'stopped-already-in-review' -and (Get-Calls ':commit').Count -eq 2)

    # --- publish: review, invalidation, indeterminate -----------------------------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 '{"error":{"message":"CHANGES_ALREADY_IN_REVIEW"}}'))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'already in review: stop, no fallback, edit deleted' ($rec.outcome -eq 'stopped-already-in-review' -and (Get-Calls ':commit').Count -eq 1 -and $script:Sim.deletes -eq 1) $rec.outcome
    Assert-That 'already in review: no state file' (-not (Test-Path (Get-PlayStatePath $r.plan $phone)))

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.lifecycle["$phone|wear:production"] = New-Reply 200 @{ releases = @(@{ name = 'old'; status = 'completed'; releaseLifecycleState = 'RELEASE_LIFECYCLE_STATE_IN_REVIEW'; versionCodes = @('1') }) }
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'lifecycle in review on another track: no commit, edit deleted' ($rec.outcome -eq 'stopped-review-active' -and (Get-Calls ':commit').Count -eq 0 -and $script:Sim.deletes -eq 1) $rec.outcome

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.lifecycle["$phone|production"] = New-Reply 404 'no such endpoint'
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'lifecycle unavailable adds no stop and clears none' ($rec.outcome -eq 'committed-automatic' -and @($rec.lifecycleBeforeCommit | Where-Object { -not $_.available }).Count -ge 1)

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.trackPut = New-Reply 400 'This Edit has been deleted.'
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'edit deleted mid-batch: invalidation, never a content defect, no commit' ($rec.outcome -eq 'stopped-edit-deleted' -and (Get-Calls ':commit').Count -eq 0) $rec.outcome

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.commit = @((New-Reply 400 'This Edit has been deleted.'))
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'edit deleted at commit: invalidation stop, one request' ($rec.outcome -eq 'stopped-edit-invalidated' -and (Get-Calls ':commit').Count -eq 1) $rec.outcome

    foreach ($lost in (New-Reply 0 'transport: TaskCanceledException'), (New-Reply 503 'unavailable')) {
        $f = New-Fixture; $r = Start-Run $f
        $script:Sim.commit = @($lost, (New-Reply 200 @{}))
        $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
        Assert-That "indeterminate (HTTP $($lost.Status)): one commit request, no fallback, no retry" ($rec.outcome -eq 'indeterminate' -and (Get-Calls ':commit').Count -eq 1) $rec.outcome
        Assert-That "indeterminate (HTTP $($lost.Status)): edit kept, read-back by GET recorded, state written" ($script:Sim.deletes -eq 0 -and @($rec.reconcile).Count -eq 2 -and (Get-Content (Get-PlayStatePath $r.plan $phone) -Raw | ConvertFrom-Json).outcome -eq 'indeterminate')
        Assert-Stop "indeterminate (HTTP $($lost.Status)): never published again" { Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs } 'already-committed'
    }

    # --- publish: bundle identity, observation at the commit, serialization ---------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.bundles = @(@{ versionCode = 261180100; sha256 = ('c' * 64) })
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'stored code with other bytes: stop before any commit' ($rec.outcome -eq 'stopped-artifact-identity' -and (Get-Calls ':commit').Count -eq 0) $rec.outcome

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.bundles = @(@{ versionCode = 261180100; sha256 = $r.app.artifacts[0].sha256 })
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    Assert-That 'stored code with the same bytes: not uploaded again' ($rec.outcome -eq 'committed-automatic' -and (Get-Calls '/upload/').Count -eq 1)

    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.uploadHook = { $script:PlayNow = $script:PlayNow.AddMinutes(20) }
    $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    $script:PlayNow = $now
    Assert-That 'observation expires during the upload: no commit, edit deleted' ($rec.outcome -eq 'stopped-observation-stale' -and (Get-Calls ':commit').Count -eq 0 -and $script:Sim.deletes -eq 1) $rec.outcome

    $f = New-Fixture; $r = Start-Run $f
    $held = Enter-PlayAppLock $phone
    try { Assert-Stop 'same app already held' { Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs } 'serialization' } finally { $held.Dispose() }
    Assert-That 'same app held: no request was made' ($script:Sim.calls.Count -eq 0)
    $other = Enter-PlayAppLock $face
    try { $rec = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs; Assert-That 'another app does not wait on the first' ($rec.outcome -eq 'committed-automatic') } finally { $other.Dispose() }
    $again = Enter-PlayAppLock $phone; $again.Dispose()
    Assert-That 'lock released after the run' $true

    # --- access probe: nothing committed -------------------------------------------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $res = Invoke-PlayAccess $r.plan 'tok'
    Assert-That 'access: both apps pass, edits deleted, nothing committed' (@($res | Where-Object readAndEditAccess).Count -eq 2 -and $script:Sim.inserts -eq 2 -and $script:Sim.deletes -eq 2 -and (Get-Calls ':commit').Count -eq 0 -and (Get-Calls '/upload/').Count -eq 0)
    Assert-That 'access: upload and commit rights stay Unverified' ($res[0].uploadAndCommitRights -like 'Unverified*')
    $f = New-Fixture; $r = Start-Run $f
    $script:Sim.trackGet = 403
    $res = Invoke-PlayAccess $r.plan 'tok'
    Assert-That 'access: a refused track read fails the app and still deletes the edit' (@($res | Where-Object readAndEditAccess).Count -eq 0 -and $script:Sim.deletes -eq 2)

    # --- read-back: configured track kept apart from lifecycle ---------------------------------------------------------------------
    $f = New-Fixture; $r = Start-Run $f
    $null = Invoke-PlayPublishApp $r.plan $r.app 'tok' $r.obs
    $script:Sim.deletes = 0; $script:Sim.calls.Clear()
    $script:Sim.lifecycle["$phone|internal"] = New-Reply 200 @{ releases = @(@{ name = 'x'; status = 'draft'; releaseLifecycleState = 'RELEASE_LIFECYCLE_STATE_IN_REVIEW'; versionCodes = @('261180100') }) }
    $script:Sim.lifecycle["$phone|wear:internal"] = New-Reply 404 'unavailable'
    $rb = @(Invoke-PlayReadBack @{ apps = @($r.app); notes = $r.plan.notes } 'tok')[0]
    Assert-That 'read-back: configured tracks pass' (@($rb.configuredTracks | Where-Object configured -eq 'PASS').Count -eq 2) ($rb.configuredTracks | ConvertTo-Json -Depth 4)
    Assert-That 'read-back: the lifecycle is its own evidence, with track and time' ($rb.releaseLifecycle[0].track -eq 'internal' -and $rb.releaseLifecycle[0].observedAt -and $rb.releaseLifecycle[0].releases[0].lifecycle -like '*IN_REVIEW')
    Assert-That 'read-back: an unavailable lifecycle does not fail the configured track' (-not $rb.releaseLifecycle[1].available -and $rb.configuredTracks[1].configured -eq 'PASS')
    Assert-That 'read-back: review, claims and public serving are named as not established' (($rb.notEstablishedHere -join ' ') -match 'Publishing overview' -and ($rb.notEstablishedHere -join ' ') -match 'public serving')
    Assert-That 'read-back: transient edit deleted, no commit' ($script:Sim.deletes -eq 1 -and (Get-Calls ':commit').Count -eq 0)
    $script:Sim.tracks["$phone|internal"] = @{ track = 'internal'; releases = @(@{ versionCodes = @('261180100'); status = 'completed'; releaseNotes = @(@{ language = 'en-US'; text = 'English note' }) }) }
    $rb = @(Invoke-PlayReadBack @{ apps = @($r.app); notes = $r.plan.notes } 'tok')[0]
    Assert-That 'read-back: wrong status and missing note languages fail' ($rb.configuredTracks[0].configured -eq 'FAIL' -and ($rb.configuredTracks[0].problems -join ' ') -match 'status completed' -and ($rb.configuredTracks[0].problems -join ' ') -match 'note languages')

    # --- the command line: guards return before any network use ----------------------------------------------------------------------
    $cli = Join-Path $PSScriptRoot 'publish-play-release.ps1'
    $f = New-Fixture
    $out = & $cli -Authorization $f.authPath -History $f.historyPath 2>&1 | Out-String
    Assert-That 'cli plan: exit 0 and PASS line' ($LASTEXITCODE -eq 0 -and $out -match 'PLAY PLAN: PASS') $out
    $null = & $cli -Mode Publish -Authorization $f.authPath -History $f.historyPath 2>&1
    Assert-That 'cli publish without -Execute: exit 2' ($LASTEXITCODE -eq 2)
    $null = & $cli -Mode Publish -Execute -Authorization $f.authPath -History $f.historyPath -AuthorizationSha256 ('0' * 64) 2>&1
    Assert-That 'cli publish with a wrong authorization hash: exit 2' ($LASTEXITCODE -eq 2)
    $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = $null
    $hash = (Get-FileHash -LiteralPath $f.authPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $null = & $cli -Mode Access -Execute -Authorization $f.authPath -History $f.historyPath -AuthorizationSha256 $hash 2>&1
    Assert-That 'cli access without a key variable: STOP, exit 1' ($LASTEXITCODE -eq 1)
    $null = & $cli -Mode Publish -Execute -Authorization $f.authPath -History $f.historyPath -AuthorizationSha256 $hash 2>&1
    Assert-That 'cli publish without a Console observation: exit 2' ($LASTEXITCODE -eq 2)

    Write-Output "play-publisher-selftest: PASS ($($script:cases) cases: binding, key, token, observation, both commit modes with the guard, review stops, invalidation, indeterminate, lock, access, read-back)"
    $exitCode = 0
} catch {
    Write-Error "play-publisher-selftest: FAIL - $($_.Exception.Message) $((($_.ScriptStackTrace -split "`n") | Select-Object -First 2) -join ' <- ')" -ErrorAction Continue
    $exitCode = if ($_.Exception.Message -like '*FAILED*' -or $_.Exception.Message -like '*expected*') { 1 } else { 2 }
} finally {
    $env:SZA_PLAY_SERVICE_ACCOUNT_JSON = $savedKey
    Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
}
exit $exitCode
