#requires -Version 7.0
<#
.SYNOPSIS
    The guarded Play Developer API publisher of Tourist (TOURST-0101): GOOGLE-PLAY 0.4 rules 18, 19, 20, 22, 28 and 29.

.DESCRIPTION
    Consumes one authorized release: the owner's authorization record, the exact release's written pre-flight and release
    verdicts, the signed AABs and the localized release notes, and the service account key named by
    SZA_PLAY_SERVICE_ACCOUNT_JSON (outside every repository; its content is never logged or written).

      Plan      (default) offline: judges every input and prints the batch. Opens no connection, reads no key content.
      Access    -Execute  confirms read and edit access of each app without committing: edits.insert, each track read,
                          edits.validate on the empty edit, edits.delete. Upload and commit rights stay Unverified until
                          the authorized upload.
      Publish   -Execute  per app: one edit for the whole same-app batch (bundles, tracks, notes), one successful commit,
                          changesInReviewBehavior=ERROR_IF_IN_REVIEW on the automatic and the held commit, never a retry.
      ReadBack  -Execute  after the edit ended: configured tracks (an edit read) and the release lifecycle (a GET), kept
                          apart; names review, claims and public serving as not established here.

    A live mode needs -AuthorizationSha256 equal to the authorization file's hash, so a changed or stale record cannot be
    run. Publish also needs -ConsoleObservation: what Publishing overview shows per app (not in review, unsent changes
    equal to the order, no Console write running), at most 15 minutes old, read again immediately before each commit.
    Work is serialized per application id by an operating-system lock; a Console write is the owner's side of the same rule.

    Never run by an agent session: the live modes upload and commit to Google Play and need the owner's separate
    authorization of the exact release (the `release` skill's one-way step). The Console writes (App content, Send for
    review, Publish) stay the owner's; this script performs none.

.EXAMPLE
    pwsh -NoProfile -File tools/release/publish-play-release.ps1 -Authorization temp/release/2.61.1180.100/play-authorization.json
    pwsh -NoProfile -File tools/release/publish-play-release.ps1 -Mode Publish -Execute -Authorization <file> -AuthorizationSha256 <hash> -ConsoleObservation <file>

.NOTES
    Exit codes: 0 done (Plan judged, access confirmed, every app committed once, read-back matches), 1 a stop, a refusal
    or a read-back mismatch, 2 the run could not start, 3 an indeterminate commit: reconcile by independent read-back
    before any other release action, and never run Publish for that app again.
#>
[CmdletBinding()]
param(
    [ValidateSet('Plan', 'Access', 'Publish', 'ReadBack')] [string] $Mode = 'Plan',
    [Parameter(Mandatory)] [string] $Authorization,
    [string] $AuthorizationSha256,
    [string] $ConsoleObservation,
    [string] $History,
    [switch] $Execute
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_play-publisher.ps1')

function Write-Stop([string] $Message, [int] $Code) { Write-Error $Message -ErrorAction Continue; exit $Code }

try {
    $plan = Resolve-PlayRelease $Authorization $History
    Write-Output "PLAY PLAN for $($plan.version) (authorization sha256 $($plan.authorizationSha256))"
    foreach ($app in $plan.apps) {
        Write-Output "  $($app.package): one edit, one commit, $($app.artifacts.Count) artifact(s), $($app.expectedPendingChanges) expected pending Console change(s)"
        foreach ($a in $app.artifacts) { Write-Output "    $($a.key) -> $($a.track) [$($a.status)] versionCode $($a.versionCode) sha256 $($a.sha256.Substring(0, 12))" }
    }
    if ($Mode -eq 'Plan') { Write-Output 'PLAY PLAN: PASS (offline; nothing sent)'; exit 0 }

    if (-not $Execute) { Write-Stop "Mode $Mode sends requests to Google Play: add -Execute only on the owner's authorization of this exact release." 2 }
    if ($AuthorizationSha256 -ne $plan.authorizationSha256) { Write-Stop 'STOP authorization-hash: -AuthorizationSha256 does not equal the hash of the authorization file.' 2 }
    if ($Mode -eq 'Publish' -and -not $ConsoleObservation) { Write-Stop 'STOP review-unknown: Publish needs -ConsoleObservation (Publishing overview, per app).' 2 }
    $keyPath = Get-PlayKeyPath
    $token = Get-PlayAccessToken $keyPath

    switch ($Mode) {
        'Access' {
            $results = Invoke-PlayAccess $plan $token
            foreach ($r in $results) { Write-Output "  $($r.package): read and edit access $(if ($r.readAndEditAccess) { 'PASS' } else { 'FAIL' }); upload and commit rights: $($r.uploadAndCommitRights)" }
            $bad = @($results | Where-Object { -not $_.readAndEditAccess })
            if ($bad.Count) { Write-Stop "PLAY ACCESS: FAIL for $($bad.package -join ', ')" 1 }
            Write-Output 'PLAY ACCESS: PASS (nothing committed)'; exit 0
        }
        'Publish' {
            $code = 0
            foreach ($app in $plan.apps) {
                $record = Invoke-PlayPublishApp $plan $app $token $ConsoleObservation
                Write-Output "  $($app.package): $($record.outcome)$(if ($record.commitRequests) { ' (' + (($record.commitRequests | ForEach-Object { "$($_.mode) HTTP $($_.status) $($_.kind)" }) -join '; ') + ')' })"
                if ($record.outcome -eq 'indeterminate') { $code = 3; break }
                if ($record.outcome -notlike 'committed-*') { $code = 1; break }
            }
            if ($code -eq 0) { Write-Output 'PLAY PUBLISH: PASS (one commit per app; run ReadBack, then prove review and public serving independently)' }
            elseif ($code -eq 3) { Write-Stop 'PLAY PUBLISH: INDETERMINATE commit. Reconcile by independent read-back; never retry.' 3 }
            else { Write-Stop 'PLAY PUBLISH: STOP, see the record in the release folder (play/).' 1 }
            exit $code
        }
        'ReadBack' {
            $results = Invoke-PlayReadBack $plan $token
            foreach ($r in $results) {
                foreach ($t in $r.configuredTracks) { Write-Output "  $($r.package) $($t.track) versionCode $($t.versionCode): configured $($t.configured) $($t.problems -join '; ')" }
                foreach ($l in $r.releaseLifecycle) { Write-Output "  $($r.package) $($l.track) lifecycle (GET at $($l.observedAt), HTTP $($l.httpStatus)): $(($l.releases | ForEach-Object { "$($_.status)/$($_.lifecycle)" }) -join ', ')" }
                Write-Output "  $($r.package) not established here: $($r.notEstablishedHere -join ' | ')"
            }
            $bad = @($results.configuredTracks | Where-Object configured -ne 'PASS')
            if ($bad.Count) { Write-Stop 'PLAY READBACK: FAIL (a configured track differs from the order)' 1 }
            Write-Output 'PLAY READBACK: PASS (configured tracks only)'; exit 0
        }
    }
} catch {
    $m = $_.Exception.Message
    Write-Stop $m $(if ($m -like 'STOP *') { 1 } else { 2 })
}
