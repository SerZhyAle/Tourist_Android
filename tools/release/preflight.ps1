<#
.SYNOPSIS
    Pre-release sweep, build half: builds every package of a release candidate from a clean source and
    writes a PASS/FAIL verdict that names the version it judged.

.DESCRIPTION
    Judges a commit (default HEAD), extracted with git archive into a unique scratch directory:
    the tree carries other tickets' work in progress. -WorkingTree judges a snapshot of the tree instead,
    for a dry run only; such a verdict is never shippable.

    Checks, in order (each PASS, WARN, OPEN or FAIL):
      source      the judged commit, or the snapshot (OPEN: a snapshot is never shippable)
      drift       tools/port-ledger/check-drift.ps1 of the judged source: nothing uncarried
      values      tools/port-ledger/check-values.ps1 of the judged source (S0071): every value-table key a ported file uses
                  is in step with FastMediaSorter or decided, and anchored
      family-*    the family gate (S0053, tools/release/check-family-gate.ps1), one row per gate and then one PASS or FAIL
                  line naming the version: family-drift, family-new-source, family-parity (no open gap without an owner
                  exception), family-contracts (pointer versions equal the registry's or an exception covers them),
                  family-help-docs (every mapped help page current in every shipped locale), family-independence (the
                  build and the unit suites read no FastMediaSorter file), and family-gate, the verdict line
      help        tools/help/check-help.ps1, freshness included
      ui-source   tools/ui/check-unified-ui.ps1
      strings     tools/strings/check-string-tables.ps1: no double-encoded text in any string table
      docs        tools/docs/check-docs.ps1 -Check all
      site        tools/site/check-site.ps1: the hosted pages (deck groups, addresses, sitemap, kit hash, generator
                  staleness; it also runs build-site.ps1 -Check). 1.3 s measured 2026-11-14, the fast tier's -Area site
      promotion   tools/promotion/assert-promotion.ps1 (S0012): no forbidden term, over-claim or foreign contact in a published
                  source, the listings inside their limits and in agreement with docs/POSITIONING.md, no analytics SDK
      docs-selftest, ledger-selftest, strings-selftest, release-selftest, update-selftest, finalizer-selftest,
      family-selftest, parity-selftest, promotion-selftest
                  tools/docs/test-docs.ps1, tools/port-ledger/test-port-ledger.ps1 and
                  tools/strings/test-string-tables.ps1, the release-script self-tests, tools/release/test-family-gate.ps1,
                  tools/parity/test-parity.ps1 and tools/promotion/test-promotion-gate.ps1
      plan       the release plan validates (WARN only: plan drift is fixed, never a blocker)
      leaks       no key, keystore or keystore.properties among the files a release carries
      keys        a release key file is found (OPEN when it holds rehearsal keys)
      build-logic the build-logic unit tests, gradlew -p build-logic :convention:test
      build      every module's unit tests and every release package, pinned to one instant
      packages    all eight packages exist: phone and wear (store APK + AAB, noLegal APK), watch face (APK + AAB)
      ids         application ids are the frozen anchors
      signatures  every package signed, no debug key; noLegal packages share the app signing key, Play-bound
                  packages share the upload key, and the two keys differ
      version     one versionName for all, not the sentinel, each versionCode in its family's band
      families    the PACKAGE-VERSIONING rows are registered in the catalog (OPEN until they are)
      reach       per package: minSdk, ABIs, required features against tools/release/reach-baseline.json;
                  with no baseline the candidate defines it (reach-candidate.json in the output)
      play-*      GOOGLE-PLAY 0.4 sections 4 and 8C, tools/release/check-play-upload.ps1 on the universal APK of each bundle
                  against tools/release/play-history.json: play-version (rule 6), play-target-api (rule 8), play-reach
                  (rule 9), play-fgs (rule 22); OPEN without bundletool; play-selftest is its self-test
      notices     a package that bundles native binaries carries THIRD-PARTY-NOTICES.txt
      contracts   every contract pointer of docs/contracts has a verified registry row (OPEN otherwise)
      privacy     page presence and a manual comparison with permissions and Play data safety
      channels    GitHub sideload and Play are declared in .sza-canon.json

    The verdict is FAIL when any check fails, otherwise PASS. A build-only verdict is never shippable: the
    device and manual checks in tools/release/README.md are required separately.

    Output: temp/release/<versionName>/ - preflight.json, preflight.md, drift.log, one log per gate,
    build-logic.log, build.log, packages/, reach-candidate.json, play-facts.json, play-upload.json, play-upload.log,
    permissions.md.

.EXAMPLE
    pwsh -NoProfile -File tools/release/preflight.ps1
    pwsh -NoProfile -File tools/release/preflight.ps1 -Ref main -Keys P:\ANDROID\Tourist_credentials\keystore.properties

.NOTES
    Exit codes: 0 verdict PASS, 1 verdict FAIL, 2 the sweep could not run.
#>
[CmdletBinding()]
param(
    [string] $Ref = 'HEAD',
    [switch] $WorkingTree,
    [string] $Keys,
    [string] $OutRoot,
    [string] $Baseline,
    [string] $Version,
    [string] $Bundletool
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')

if (-not $OutRoot) { $OutRoot = Join-Path $script:RepoRoot 'temp\release' }
elseif (-not [IO.Path]::IsPathRooted($OutRoot)) { $OutRoot = Join-Path (Get-Location).Path $OutRoot }
$OutRoot = [IO.Path]::GetFullPath($OutRoot)
$baselineSpecified = $PSBoundParameters.ContainsKey('Baseline')

$checks = [System.Collections.Generic.List[object]]::new()
function Add-Check([string] $Id, [string] $Status, [string] $Detail) {
    $checks.Add([pscustomobject]@{ id = $Id; status = $Status; detail = $Detail })
    Write-Output ("  {0,-5} {1,-11} {2}" -f $Status, $Id, $Detail)
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$work = Join-Path $script:RepoRoot "temp\rc\$stamp-$PID"
$src = Join-Path $work 'src'
if (-not $Baseline) { $Baseline = Join-Path $src 'tools\release\reach-baseline.json' }
$marker = Join-Path $work '.preflight-scratch'
$out = Join-Path $OutRoot "pending-$stamp-$PID"
$script:SourceLabel = 'source unavailable'
$candidateVersion = 'unavailable'
$script:Artifacts = @()

function Write-Verdict([string] $Version) {
    $failed = @($checks | Where-Object status -eq 'FAIL')
    $open = @($checks | Where-Object status -eq 'OPEN')
    $verdict = if ($failed.Count) { 'FAIL' } else { 'PASS' }
    $result = [ordered]@{
        verdict = $verdict
        buildReady = ($verdict -eq 'PASS' -and $open.Count -eq 0)
        shippable = $false
        version = $Version
        source = $script:SourceLabel
        judgedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
        checks = $checks
        artifacts = $script:Artifacts
    }
    $result | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $out 'preflight.json') -Encoding utf8
    $md = @("# Pre-flight verdict: $verdict", '',
        "- Version judged: ``$Version``", "- Source: $($script:SourceLabel)",
        "- Build ready: $($result.buildReady)$(if ($open.Count) { " ($($open.Count) open: $(($open | ForEach-Object id) -join ', '))" })",
        '- Shippable: False (this verdict covers the build half only; the device and manual checks are separate)',
        "- Judged at: $($result.judgedAt)", '', '| Check | Status | Detail |', '| --- | --- | --- |')
    $md += $checks | ForEach-Object { "| $($_.id) | $($_.status) | $($_.detail -replace '\|', '/') |" }
    Set-Content (Join-Path $out 'preflight.md') $md -Encoding utf8
    Write-Host ''
    Write-Host "VERDICT: $verdict for $Version (shippable: $($result.shippable)) -> $out"
    return $verdict
}

try {
    # One instant is pinned for all three family-specific Gradle invocations and the written verdict.
    $tagVersion = if ($Ref -match '^v(\d\.\d{2}\.\d{4}\.\d{3})$') { $Matches[1] } else { $null }
    if ($Version -and $tagVersion -and $Version -ne $tagVersion) { throw 'The supplied version does not match the tag.' }
    if (-not $Version) { $Version = $tagVersion }
    $instant = if ($Version) { ConvertFrom-VersionName $Version } else { Get-Date -Format 'yyMMddHHmm' }
    $parsedInstant = [datetime]::MinValue
    if (-not $instant -or -not [datetime]::TryParseExact($instant, 'yyMMddHHmm', [cultureinfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::None, [ref]$parsedInstant)) { throw 'The version does not encode a real build instant.' }
    $candidateVersion = ConvertTo-VersionName $instant
    if ($instant -eq $script:SentinelInstant) { throw 'The checked-in sentinel is not a release version.' }

    # --- source ---------------------------------------------------------------------------------
    if (Test-Path -LiteralPath $work) { throw "Scratch directory already exists: $work" }
    New-Item -ItemType Directory -Force $src, $out | Out-Null
    Set-Content $marker 'Scratch of tools/release/preflight.ps1; unique to this run.'

    Push-Location $script:RepoRoot
    try {
        $commit = (git rev-parse --verify "$Ref^{commit}" 2>$null)
        if ($LASTEXITCODE -ne 0 -or -not $commit) { throw "Ref '$Ref' is not a commit." }
        if ($WorkingTree) {
            $carried = @(git -c core.quotepath=false ls-files -co --exclude-standard | Sort-Object -Unique)
            $script:SourceLabel = "working-tree snapshot on $($commit.Substring(0, 12))"
        } else {
            $carried = @(git ls-tree -r --name-only $commit)
            $script:SourceLabel = "commit $commit"
        }
    } finally { Pop-Location }

    if ($WorkingTree) {
        foreach ($relative in $carried) {
            if ($relative.StartsWith('"')) { throw 'A quoted Git path cannot be copied safely into the snapshot.' }
            $sourceFile = Join-Path $script:RepoRoot $relative
            if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) { continue }
            $destination = Join-Path $src $relative
            $null = New-Item -ItemType Directory -Force -Path (Split-Path $destination -Parent)
            Copy-Item -LiteralPath $sourceFile -Destination $destination
        }
        Add-Check 'source' 'OPEN' "$($script:SourceLabel): a snapshot is a dry run, never a release candidate"
    } else {
        $tar = Join-Path $work 'src.tar'
        git -C $script:RepoRoot archive --format=tar -o $tar $commit
        if ($LASTEXITCODE -ne 0) { throw 'git archive failed.' }
        tar -xf $tar -C $src
        if ($LASTEXITCODE -ne 0) { throw 'tar could not extract the archive.' }
        Remove-Item $tar
        Add-Check 'source' 'PASS' $script:SourceLabel
    }

    # Local-only gate inputs (TOURST-0111, REPO-LAYOUT 0.12 rule 8): untracked since 2026-11-28, so neither a commit nor a
    # snapshot carries them, yet the family gate, the contract and docs checks and the stamp reads below need them. They are
    # copied from this working copy into the judged scratch tree only where the judged source lacks them. None is part of any
    # package; the check row names how many were carried.
    $localOnlyInputs = @('CLAUDE.md', 'AGENTS.md', '.sza-canon.json', '.sza-profile.json', 'docs\contracts',
        'docs\DOCUMENT_REGISTRY.jsonl', 'docs\releases', 'dev', '.claude\rules', 'tools\harness.ps1',
        # The ticket journal: the parity gate checks that a gap row's ticket exists in it (PLAN/ is local since 2026-11-16).
        'PLAN\spec-catalog.jsonl')
    $carriedLocal = 0
    foreach ($relative in $localOnlyInputs) {
        $from = Join-Path $script:RepoRoot $relative
        if (-not (Test-Path -LiteralPath $from)) { continue }
        $files = if (Test-Path -LiteralPath $from -PathType Container) { @(Get-ChildItem -LiteralPath $from -Recurse -File) } else { @(Get-Item -LiteralPath $from) }
        foreach ($file in $files) {
            $rel = $file.FullName.Substring($script:RepoRoot.Length).TrimStart('\', '/')
            $dest = Join-Path $src $rel
            if (Test-Path -LiteralPath $dest) { continue }
            $null = New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent)
            Copy-Item -LiteralPath $file.FullName -Destination $dest
            $carriedLocal++
        }
    }
    Add-Check 'local-inputs' $(if ($carriedLocal) { 'PASS' } else { 'OPEN' }) "$carriedLocal local-only governance files carried from the working copy into the judged tree (gate inputs, in no package)"

    Set-Content (Join-Path $src 'local.properties') ("sdk.dir=" + ((Get-SdkRoot) -replace '\\', '\\' -replace ':', '\:')) -Encoding ascii

    # --- drift ----------------------------------------------------------------------------------
    $driftScript = Join-Path $src 'tools\port-ledger\check-drift.ps1'
    $driftOut = & pwsh -NoProfile -File $driftScript 2>&1
    $driftExit = $LASTEXITCODE
    $driftOut | Set-Content (Join-Path $out 'drift.log') -Encoding utf8
    $driftLast = ($driftOut | Select-Object -Last 1) -as [string]
    Add-Check 'drift' $(if ($driftExit -eq 0) { 'PASS' } else { 'FAIL' }) "exit $driftExit - $driftLast"

    # --- values (S0071) ---------------------------------------------------------------------------
    $valuesScript = Join-Path $src 'tools\port-ledger\check-values.ps1'
    $valuesOut = & pwsh -NoProfile -File $valuesScript 2>&1
    $valuesExit = $LASTEXITCODE
    $valuesOut | Set-Content (Join-Path $out 'values.log') -Encoding utf8
    $valuesLast = ($valuesOut | Select-Object -Last 1) -as [string]
    Add-Check 'values' $(if ($valuesExit -eq 0) { 'PASS' } else { 'FAIL' }) "exit $valuesExit - $valuesLast"

    # --- family gate (S0053) --------------------------------------------------------------------
    # The six release-blocking checks of the family order (drift, new source, feature parity, contract versions, help
    # and docs, static independence), run by the judged source's own scripts and ending in one PASS or FAIL line that
    # names the version. One check row per gate, so the final verdict can require each of them; the device half of the
    # independence proof is the manual review of tools/release/README.md.
    $familyScript = Join-Path $src 'tools\release\check-family-gate.ps1'
    $familyOut = & pwsh -NoProfile -File $familyScript -Root $src -Version $candidateVersion -OutDir $out 2>&1
    $familyExit = $LASTEXITCODE
    $familyOut | Set-Content (Join-Path $out 'family-gate.log') -Encoding utf8
    $familyJson = Join-Path $out 'family-gate.json'
    if (Test-Path -LiteralPath $familyJson -PathType Leaf) {
        $familyResult = Get-Content -LiteralPath $familyJson -Raw -Encoding utf8 | ConvertFrom-Json
        foreach ($familyGate in @($familyResult.gates)) { Add-Check $familyGate.id $familyGate.status "$($familyGate.detail) ($($familyGate.seconds) s)" }
        Add-Check 'family-gate' $(if ($familyResult.verdict -eq 'PASS') { 'PASS' } else { 'FAIL' }) $familyResult.line
    } else {
        Add-Check 'family-gate' 'FAIL' "exit $familyExit - the family gate wrote no result: $(($familyOut | Select-Object -Last 1) -as [string])"
    }

    # --- gates ----------------------------------------------------------------------------------
    # Every script gate and self-test of the judged source, the fast tier included (CLAUDE.md section 7).
    # The documentation gate needs a work tree of its own: temp/rc/src sits inside this repository, whose
    # .gitignore marks every file of it ignored and so turns each tracked registry into a local one. A snapshot
    # includes PLAN/ as part of the same judged snapshot.
    $gates = @(
        @{ id = 'help'; script = 'tools\help\check-help.ps1'; args = @() },
        @{ id = 'ui-source'; script = 'tools\ui\check-unified-ui.ps1'; args = @() },
        @{ id = 'strings'; script = 'tools\strings\check-string-tables.ps1'; args = @() },
        @{ id = 'docs'; script = 'tools\docs\check-docs.ps1'; args = @('-Check', 'all', '-Root', $src) },
        @{ id = 'site'; script = 'tools\site\check-site.ps1'; args = @() },
        @{ id = 'promotion'; script = 'tools\promotion\assert-promotion.ps1'; args = @() },
        @{ id = 'docs-selftest'; script = 'tools\docs\test-docs.ps1'; args = @() },
        @{ id = 'ledger-selftest'; script = 'tools\port-ledger\test-port-ledger.ps1'; args = @() },
        @{ id = 'strings-selftest'; script = 'tools\strings\test-string-tables.ps1'; args = @() },
        @{ id = 'release-selftest'; script = 'tools\release\test-release.ps1'; args = @() },
        @{ id = 'play-selftest'; script = 'tools\release\test-play-upload.ps1'; args = @() },
        @{ id = 'update-selftest'; script = 'tools\release\test-update-proof.ps1'; args = @() },
        @{ id = 'finalizer-selftest'; script = 'tools\release\test-final-verdict.ps1'; args = @() },
        @{ id = 'family-selftest'; script = 'tools\release\test-family-gate.ps1'; args = @() },
        @{ id = 'parity-selftest'; script = 'tools\parity\test-parity.ps1'; args = @() },
        @{ id = 'promotion-selftest'; script = 'tools\promotion\test-promotion-gate.ps1'; args = @() })
    $null = & git -C $src init -q 2>&1
    if ($LASTEXITCODE -ne 0) { throw "git init failed in $src." }
    try {
        foreach ($gate in $gates) {
            $gateArgs = $gate.args
            $gateOut = & pwsh -NoProfile -File (Join-Path $src $gate.script) @gateArgs 2>&1
            $gateExit = $LASTEXITCODE
            $gateOut | Set-Content (Join-Path $out "$($gate.id).log") -Encoding utf8
            $gateLast = ($gateOut | Select-Object -Last 1) -as [string]
            Add-Check $gate.id $(if ($gateExit -eq 0) { 'PASS' } else { 'FAIL' }) "exit $gateExit - $gateLast"
        }
    } finally {
        Remove-Item -Recurse -Force (Join-Path $src '.git')
    }

    # --- plan -----------------------------------------------------------------------------------
    # PLAN/ is the local ticket store, ignored by Git since 2026-11-16 (CLAUDE.md section 4 item 6), so the judged tree
    # never holds it: the release plan is read from this working copy, through its own forwarder (the forwarder sets
    # SZA_PROJECT_ROOT to the tree it lives in).
    $planOut = & pwsh -NoProfile -File (Join-Path $script:RepoRoot 'tools\harness.ps1') spec_catalog/release-queue -Validate 2>&1
    $planExit = $LASTEXITCODE
    $planOut | Set-Content (Join-Path $out 'plan.log') -Encoding utf8
    Add-Check 'plan' $(if ($planExit -eq 0) { 'PASS' } else { 'WARN' }) "release-queue -Validate exit $planExit$(if ($planExit) { ' (run -Reconcile)' })"

    # --- leaks ----------------------------------------------------------------------------------
    $leakPattern = '(?i)(\.(jks|keystore|p12|pfx|pem)$)|((^|/)keystore\.properties$)|((^|/)\.env$)'
    $leaks = @($carried | Where-Object { $_ -match $leakPattern })
    Add-Check 'leaks' $(if ($leaks.Count) { 'FAIL' } else { 'PASS' }) $(if ($leaks.Count) { "carried: $($leaks -join ', ')" } else { "$($carried.Count) files carried, no signing material" })

    # --- keys -----------------------------------------------------------------------------------
    if (-not $Keys) {
        $Keys = if ($env:TOURIST_KEYSTORE_PROPERTIES) { $env:TOURIST_KEYSTORE_PROPERTIES } else { 'P:\ANDROID\Tourist_credentials\keystore.properties' }
    }
    if (-not (Test-Path $Keys)) {
        Add-Check 'keys' 'FAIL' "no release key file at $Keys; every release package would be unsigned"
        $null = Write-Verdict $candidateVersion
        exit 1
    }
    $Keys = (Resolve-Path $Keys).Path
    $rehearsal = [bool](Select-String -Path $Keys -Pattern '^# REHEARSAL' -Quiet)
    Add-Check 'keys' $(if ($rehearsal) { 'OPEN' } else { 'PASS' }) $(if ($rehearsal) { "rehearsal keys ($Keys): re-run with the owner's keys" } else { $Keys })

    # --- build-logic ----------------------------------------------------------------------------
    $logicLog = Join-Path $out 'build-logic.log'
    Push-Location $src
    try {
        & .\gradlew.bat --no-daemon --console=plain -p build-logic :convention:test *> $logicLog
        $logicExit = $LASTEXITCODE
    } finally { Pop-Location }
    $logicLine = Select-String -Path $logicLog -Pattern '^BUILD (SUCCESSFUL|FAILED)' | Select-Object -Last 1 -ExpandProperty Line
    Add-Check 'build-logic' $(if ($logicExit -eq 0) { 'PASS' } else { 'FAIL' }) "gradlew -p build-logic :convention:test exit $logicExit - $logicLine"

    # --- build ----------------------------------------------------------------------------------
    $builds = @(
        @{ family = 'phone'; tasks = @(':phone:test', ':phone:assembleStoreRelease', ':phone:assembleNoLegalRelease', ':phone:bundleStoreRelease') },
        @{ family = 'wear'; tasks = @(':wear:test', ':wear:assembleStoreRelease', ':wear:assembleNoLegalRelease', ':wear:bundleStoreRelease') },
        @{ family = 'watchface'; tasks = @(':watchface:test', ':watchface:assembleRelease', ':watchface:bundleRelease') })
    $buildLog = Join-Path $out 'build.log'
    $previousKeys = $env:TOURIST_KEYSTORE_PROPERTIES
    $env:TOURIST_KEYSTORE_PROPERTIES = $Keys
    $buildFailures = @()
    Push-Location $src
    try {
        foreach ($build in $builds) {
            $familyLog = Join-Path $out "build-$($build.family).log"
            $code = Get-ExpectedVersionCode $build.family $instant
            $tasks = $build.tasks
            & .\gradlew.bat --no-daemon --continue --console=plain "-Ptourist.versionName=$candidateVersion" `
                "-Ptourist.versionCode=$code" @tasks *> $familyLog
            $buildExit = $LASTEXITCODE
            Get-Content -LiteralPath $familyLog | Add-Content -LiteralPath $buildLog -Encoding utf8
            if ($buildExit -ne 0) { $buildFailures += "$($build.family) exit $buildExit" }
        }
    } finally {
        Pop-Location
        if ($previousKeys) { $env:TOURIST_KEYSTORE_PROPERTIES = $previousKeys }
        else { Remove-Item Env:TOURIST_KEYSTORE_PROPERTIES -ErrorAction SilentlyContinue }
    }
    Add-Check 'build' $(if ($buildFailures.Count -eq 0) { 'PASS' } else { 'FAIL' }) `
        $(if ($buildFailures.Count) { $buildFailures -join '; ' } else { "three pinned family builds for $candidateVersion" })
    if ($buildFailures.Count) {
        $null = Write-Verdict $candidateVersion
        exit 1
    }

    # --- packages -------------------------------------------------------------------------------
    $expected = @(
        @{ key = 'phone-store'; family = 'phone'; variant = 'store'; kind = 'apk'; dir = 'phone\build\outputs\apk\store\release'; signer = 'upload' },
        @{ key = 'phone-store'; family = 'phone'; variant = 'store'; kind = 'aab'; dir = 'phone\build\outputs\bundle\storeRelease'; signer = 'upload' },
        @{ key = 'phone-noLegal'; family = 'phone'; variant = 'noLegal'; kind = 'apk'; dir = 'phone\build\outputs\apk\noLegal\release'; signer = 'app' },
        @{ key = 'wear-store'; family = 'wear'; variant = 'store'; kind = 'apk'; dir = 'wear\build\outputs\apk\store\release'; signer = 'upload' },
        @{ key = 'wear-store'; family = 'wear'; variant = 'store'; kind = 'aab'; dir = 'wear\build\outputs\bundle\storeRelease'; signer = 'upload' },
        @{ key = 'wear-noLegal'; family = 'wear'; variant = 'noLegal'; kind = 'apk'; dir = 'wear\build\outputs\apk\noLegal\release'; signer = 'app' },
        @{ key = 'watchface'; family = 'watchface'; variant = ''; kind = 'apk'; dir = 'watchface\build\outputs\apk\release'; signer = 'upload' },
        @{ key = 'watchface'; family = 'watchface'; variant = ''; kind = 'aab'; dir = 'watchface\build\outputs\bundle\release'; signer = 'upload' }
    )
    $packages = @()
    $missing = @()
    foreach ($e in $expected) {
        $files = @(Get-ChildItem (Join-Path $src $e.dir) -Filter "*.$($e.kind)" -File -ErrorAction SilentlyContinue)
        if ($files.Count -eq 0) { $missing += "$($e.key) .$($e.kind)"; continue }
        if ($files.Count -ne 1) { $missing += "$($e.key) .$($e.kind) is ambiguous ($($files.Count) files)"; continue }
        $file = $files[0]
        $packages += [pscustomobject]@{ spec = $e; path = $file.FullName; name = $file.Name }
    }
    Add-Check 'packages' $(if ($missing.Count) { 'FAIL' } else { 'PASS' }) $(if ($missing.Count) { "missing: $($missing -join ', ')" } else { "$($packages.Count) packages" })

    if (-not $Bundletool) { $Bundletool = $env:TOURIST_BUNDLETOOL_JAR }
    $bundletoolAvailable = $Bundletool -and (Test-Path -LiteralPath $Bundletool -PathType Leaf)
    if ($bundletoolAvailable) { $Bundletool = (Resolve-Path -LiteralPath $Bundletool).Path }
    $bundleProblems = @()
    foreach ($p in $packages) {
        $p | Add-Member signer (Read-Signer $p.path)
        $badging = $null
        if ($p.spec.kind -eq 'apk') { $badging = Read-ApkBadging $p.path }
        elseif ($bundletoolAvailable) {
            try { $badging = Read-BundleBadging $p.path $Bundletool }
            catch { $bundleProblems += "$($p.spec.key): $($_.Exception.Message)" }
        }
        $p | Add-Member -NotePropertyName badging -NotePropertyValue $badging
    }
    $apks = @($packages | Where-Object { $_.spec.kind -eq 'apk' })
    $bundles = @($packages | Where-Object { $_.spec.kind -eq 'aab' })
    $badApkSdk = @($apks | Where-Object { -not $_.badging.minSdk -or -not $_.badging.targetSdk } | ForEach-Object { $_.spec.key })
    Add-Check 'apk-metadata' $(if ($badApkSdk.Count) { 'FAIL' } else { 'PASS' }) `
        $(if ($badApkSdk.Count) { "missing SDK values: $($badApkSdk -join ', ')" } else { 'each APK declares minimum and target SDK values' })

    # --- ids ------------------------------------------------------------------------------------
    $badIds = @($apks | Where-Object {
        $want = if ($_.spec.family -eq 'watchface') { $script:WatchFaceId } else { $script:PhoneWatchId }
        $_.badging.package -ne $want } | ForEach-Object { "$($_.spec.key)=$($_.badging.package)" })
    Add-Check 'ids' $(if ($badIds.Count) { 'FAIL' } else { 'PASS' }) $(if ($badIds.Count) { "not the frozen anchor: $($badIds -join ', ')" } else { "$($script:PhoneWatchId) (phone, wear), $($script:WatchFaceId) (face)" })

    # --- signatures -----------------------------------------------------------------------------
    $problems = @()
    $unsigned = @($packages | Where-Object { -not $_.signer } | ForEach-Object name)
    if ($unsigned.Count) { $problems += "unsigned: $($unsigned -join ', ')" }
    $debug = @($packages | Where-Object { $_.signer -and $_.signer.subject -match 'CN=Android Debug' } | ForEach-Object name)
    if ($debug.Count) { $problems += "debug key: $($debug -join ', ')" }
    $groups = @{}
    foreach ($role in 'app', 'upload') {
        $digests = @($packages | Where-Object { $_.spec.signer -eq $role -and $_.signer } | ForEach-Object { $_.signer.sha256 } | Sort-Object -Unique)
        if ($digests.Count -gt 1) { $problems += "the $role-key packages carry $($digests.Count) different certificates" }
        $groups[$role] = $digests | Select-Object -First 1
    }
    if ($groups.app -and $groups.app -eq $groups.upload) { $problems += 'the app signing key and the upload key are one key (owner decision 4.2 wants two)' }
    foreach ($role in 'app', 'upload') { if (-not $groups[$role]) { $problems += "no signed package for the $role key" } }
    $sigDetail = if ($problems.Count) { $problems -join '; ' } else { "app key $($groups.app.Substring(0, 16)).. (noLegal), upload key $($groups.upload.Substring(0, 16)).. (store, face)" }
    Add-Check 'signatures' $(if ($problems.Count) { 'FAIL' } else { 'PASS' }) $sigDetail

    # --- version --------------------------------------------------------------------------------
    $names = @($apks | ForEach-Object { $_.badging.versionName } | Sort-Object -Unique)
    $version = $candidateVersion
    $vProblems = @()
    if ($names.Count -ne 1 -or $names[0] -ne $candidateVersion) { $vProblems += "expected $candidateVersion; package versionNames: $($names -join ', ')" }
    if ($instant) {
        foreach ($a in $apks) {
            $want = Get-ExpectedVersionCode $a.spec.family $instant
            if ($a.badging.versionCode -ne $want) { $vProblems += "$($a.spec.key) code $($a.badging.versionCode), expected $want" }
        }
    }
    $codes = ($apks | Group-Object { $_.spec.family } | ForEach-Object { "$($_.Name) $($_.Group[0].badging.versionCode)" }) -join ', '
    Add-Check 'version' $(if ($vProblems.Count) { 'FAIL' } else { 'PASS' }) $(if ($vProblems.Count) { $vProblems -join '; ' } else { "$version - $codes" })

    if ($bundletoolAvailable) {
        if ($bundles.Count -ne 3) { $bundleProblems += "expected 3 AABs, found $($bundles.Count)" }
        foreach ($bundle in $bundles | Where-Object badging) {
            $wantId = if ($bundle.spec.family -eq 'watchface') { $script:WatchFaceId } else { $script:PhoneWatchId }
            $wantCode = Get-ExpectedVersionCode $bundle.spec.family $instant
            if ($bundle.badging.package -ne $wantId -or $bundle.badging.versionName -ne $candidateVersion -or
                $bundle.badging.versionCode -ne $wantCode) {
                $bundleProblems += "$($bundle.spec.key): id or version differs from the pinned candidate"
            }
        }
        Add-Check 'bundle-metadata' $(if ($bundleProblems.Count) { 'FAIL' } else { 'PASS' }) `
            $(if ($bundleProblems.Count) { $bundleProblems -join '; ' } else { "$($bundles.Count) AAB base manifests match the pinned candidate" })
    } else {
        Add-Check 'bundle-metadata' 'OPEN' 'supply the standalone bundletool with -Bundletool or TOURIST_BUNDLETOOL_JAR to read AAB manifests'
    }

    # The output folder is named by the version it judged.
    $final = Join-Path $OutRoot $(if ($version) { $version } else { "unversioned-$stamp" })
    if (Test-Path -LiteralPath $final) { throw "A verdict already exists at $final; use another output root to preserve it." }
    Move-Item $out $final
    $out = $final
    $pkgDir = Join-Path $out 'packages'
    New-Item -ItemType Directory -Force $pkgDir | Out-Null
    foreach ($p in $packages) {
        $label = "tourist-$($p.spec.key)-$version.$($p.spec.kind)"
        Copy-Item $p.path (Join-Path $pkgDir $label)
        $p | Add-Member label $label
        $script:Artifacts += [pscustomobject]@{
            key = $p.spec.key; kind = $p.spec.kind; file = $label
            sha256 = (Get-FileHash -LiteralPath (Join-Path $pkgDir $label) -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }

    # --- catalog (families, contracts) ----------------------------------------------------------
    $claude = Get-Content (Join-Path $src 'CLAUDE.md') -Raw
    $catalog = if ($claude -match 'in the catalog at `([^`]+)`') { $Matches[1] } else { $null }
    $registryFile = if ($catalog) { Join-Path $catalog '_meta\REGISTRY.md' } else { $null }
    if (-not $registryFile -or -not (Test-Path $registryFile)) {
        Add-Check 'families' 'OPEN' 'UNVERIFIED: the contracts catalog cannot be read from this machine'
        Add-Check 'contracts' 'OPEN' 'UNVERIFIED: the contracts catalog cannot be read from this machine'
    } else {
        $rows = @(Get-Content $registryFile | Where-Object { $_ -match '^\| `[A-Z0-9-]+` \| tourist-mob(?:\s*\([^|]+\))? \|' })
        # Registration in the contract and the product's verification row are separate facts.
        $bandFile = Join-Path $catalog 'package-versioning\README.md'
        $bandPatterns = @(
            '\| Tourist phone \| `com\.sza\.tourist` \| `floor\(minute / 10\)` \| 0\.\.5 \|',
            '\| Tourist watch app \| `com\.sza\.tourist` \(shared id\) \| `6 \+ floor\(minute / 15\)` \| 6\.\.9 \|',
            '\| Tourist watch face \| `com\.sza\.tourist\.watchface` \| `floor\(minute / 10\)` \| 0\.\.5 \(own namespace\) \|')
        $bands = if (Test-Path -LiteralPath $bandFile) { Get-Content -LiteralPath $bandFile -Raw -Encoding utf8 } else { '' }
        $missingBands = @($bandPatterns | Where-Object { $bands -notmatch $_ })
        Add-Check 'families' $(if ($missingBands.Count) { 'OPEN' } else { 'PASS' }) `
            $(if ($missingBands.Count) { 'PACKAGE-VERSIONING: the registered family bands could not all be confirmed' } else { 'PACKAGE-VERSIONING rule 3 registers all three Tourist family bands' })

        $stampFile = Get-Content (Join-Path $src '.sza-canon.json') -Raw | ConvertFrom-Json
        $pointers = Get-Content (Join-Path $src 'docs\contracts\README.md') | Where-Object { $_ -match '^\| \[' }
        $absent = @()
        foreach ($line in $pointers) {
            $cells = $line -split '\|'
            if ($cells.Count -lt 5) { continue }
            foreach ($id in [regex]::Matches($cells[2], '`([A-Z0-9-]+)`') | ForEach-Object { $_.Groups[1].Value }) {
                # Role is column 5 of | Pointer | Contract | Version | Read | Role | State | (the Read column shifted it in S0047).
                if ($cells.Count -gt 5 -and $cells[5] -match 'conditional') {
                    if ($id -eq 'INSTALL-TRUST' -and 'github' -notin @($stampFile.channels)) { continue }
                    if ($id -in @('PAGE-CONTENT', 'PAGE-STYLE', 'SITE-FAMILY-MAP') -and $stampFile.site.kind -ne 'product') { continue }
                }
                if (-not ($rows | Where-Object { $_ -match "^\| ``$id`` " })) { $absent += $id }
            }
        }
        $pending = @($rows | Where-Object { $_ -match '\| pending \|' } | ForEach-Object { ($_ -split '`')[1] })
        $cDetail = @()
        if ($absent.Count) { $cDetail += "no Tourist row: $($absent -join ', ')" }
        if ($pending.Count) { $cDetail += "verification pending: $($pending -join ', ')" }
        Add-Check 'contracts' $(if ($cDetail.Count) { 'OPEN' } else { 'PASS' }) $(if ($cDetail.Count) { $cDetail -join '; ' } else { "$($rows.Count) Tourist rows, every pointer verified" })
    }

    # --- reach ----------------------------------------------------------------------------------
    $reach = [ordered]@{}
    foreach ($a in $apks) {
        $reach[$a.spec.key] = [ordered]@{ minSdk = $a.badging.minSdk; targetSdk = $a.badging.targetSdk
            nativeCode = $a.badging.nativeCode; requiredFeatures = $a.badging.requiredFeatures }
    }
    foreach ($bundle in $bundles | Where-Object badging) {
        $reach["$($bundle.spec.key)-aab"] = [ordered]@{ minSdk = $bundle.badging.minSdk; targetSdk = $bundle.badging.targetSdk
            nativeCode = $bundle.badging.nativeCode; requiredFeatures = $bundle.badging.requiredFeatures }
    }
    $reachDoc = [ordered]@{ version = $version; source = $script:SourceLabel; packages = $reach }
    $reachDoc | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $out 'reach-candidate.json') -Encoding utf8
    if (Test-Path $Baseline) {
        $base = Get-Content $Baseline -Raw | ConvertFrom-Json
        $shrinks = @(Get-ReachShrinks $base.packages $reach)
        Add-Check 'reach' $(if ($shrinks.Count) { 'FAIL' } else { 'PASS' }) $(if ($shrinks.Count) { "shrinks against $(Split-Path $Baseline -Leaf) ($($base.version)): $($shrinks -join '; ')" } else { "no shrink against $($base.version), per package" })
    } elseif ($baselineSpecified) {
        Add-Check 'reach' 'FAIL' "the requested reach baseline could not be read: $Baseline"
    } else {
        $summary = ($reach.Keys | ForEach-Object { "$_ min $($reach[$_].minSdk)" }) -join ', '
        Add-Check 'reach' 'PASS' "no shipped baseline: this candidate defines it ($summary); commit reach-candidate.json as tools/release/reach-baseline.json with the first release"
    }

    # --- play upload (GOOGLE-PLAY 0.1 section 4 rung 2, S0079) ------------------------------------
    # Read from a universal APK built from each bundle - the artifact Play's device filter sees (rule 9) - and judged by
    # tools/release/check-play-upload.ps1 against tools/release/play-history.json: versionCode above every used code
    # (rule 6), the target-API floor read for this release (rule 8), no reach regression (rule 9), no undeclared or new
    # foreground-service type (rule 22). The facts and the verdict stay with the release (play-facts.json, play-upload.*).
    if ($bundletoolAvailable -and $bundles.Count) {
        $universalDir = Join-Path $work 'universal'
        $playFacts = [ordered]@{ version = $version; source = $script:SourceLabel; packages = [ordered]@{} }
        foreach ($bundle in $bundles) {
            $apk = New-UniversalApk $bundle.path $Bundletool $universalDir
            $u = Read-ApkBadging $apk
            $playFacts.packages[$bundle.spec.key] = [ordered]@{
                applicationId = $u.package; formFactor = $bundle.spec.family; versionCode = $u.versionCode
                targetSdk = $u.targetSdk; minSdk = $u.minSdk; nativeCode = @($u.nativeCode)
                requiredFeatures = @($u.requiredFeatures)
                fgsPermissions = @($u.permissions | Where-Object { $_ -like 'android.permission.FOREGROUND_SERVICE_*' })
                fgsTypes = @(Read-ApkFgsTypes $apk)
            }
        }
        $playFactsFile = Join-Path $out 'play-facts.json'
        $playFacts | ConvertTo-Json -Depth 6 | Set-Content $playFactsFile -Encoding utf8
        $playOut = & pwsh -NoProfile -File (Join-Path $src 'tools\release\check-play-upload.ps1') -Facts $playFactsFile `
            -History (Join-Path $src 'tools\release\play-history.json') -OutFile (Join-Path $out 'play-upload.json') 2>&1
        $playExit = $LASTEXITCODE
        $playOut | Set-Content (Join-Path $out 'play-upload.log') -Encoding utf8
        $playJson = Join-Path $out 'play-upload.json'
        if (Test-Path -LiteralPath $playJson -PathType Leaf) {
            foreach ($row in @((Get-Content -LiteralPath $playJson -Raw -Encoding utf8 | ConvertFrom-Json).rows)) { Add-Check $row.id $row.status $row.detail }
        } else {
            Add-Check 'play-upload' 'FAIL' "exit $playExit - $(($playOut | Select-Object -Last 1) -as [string])"
        }
    } else {
        Add-Check 'play-upload' 'OPEN' 'GOOGLE-PLAY rung 2 needs the universal APK of each bundle: supply bundletool with -Bundletool or TOURIST_BUNDLETOOL_JAR'
    }

    # --- notices --------------------------------------------------------------------------------
    $needNotices = @()
    $noticeInventory = @()
    foreach ($package in $packages) {
        $entries = Get-ZipEntryNames $package.path
        $native = @($entries | Where-Object { $_ -match '^([^/]+/)?lib/.+\.so$' })
        $hasNotice = [bool]($entries | Where-Object { $_ -match '(^|/)THIRD-PARTY-NOTICES\.txt$' })
        if ($native.Count -and -not $hasNotice) { $needNotices += "$($package.spec.key).$($package.spec.kind) ($($native.Count) .so)" }
        elseif (-not $hasNotice -and ($entries | Where-Object { $_ -match '(^|/)classes\d*\.dex$|\.(ttf|otf|woff2?)$' })) {
            $noticeInventory += "$($package.spec.key).$($package.spec.kind)"
        }
    }
    $noticeStatus = if ($needNotices.Count) { 'FAIL' } elseif ($noticeInventory.Count) { 'OPEN' } else { 'PASS' }
    $noticeDetail = if ($needNotices.Count) { "native binaries without THIRD-PARTY-NOTICES.txt: $($needNotices -join ', ')" }
        elseif ($noticeInventory.Count) { "inventory bundled code and fonts and supply required notices: $($noticeInventory -join ', ')" }
        else { 'packages carry required notices or contain no detected bundled binaries' }
    Add-Check 'notices' $noticeStatus $noticeDetail
    Add-Check 'notices-review' 'OPEN' 'review the third-party inventory and notice contents for every distributed package'

    # --- privacy and channels -------------------------------------------------------------------
    $stampFile = Get-Content (Join-Path $src '.sza-canon.json') -Raw | ConvertFrom-Json
    $perm = @('# Permissions per package', '', "Version $version, read from the built packages with aapt2.", '')
    foreach ($a in @($apks) + @($bundles | Where-Object badging)) {
        $perm += "## $($a.spec.key).$($a.spec.kind)", ''
        $perm += @($a.badging.permissions | ForEach-Object { "- ``$_``" }); $perm += ''
    }
    Set-Content (Join-Path $out 'permissions.md') $perm -Encoding utf8
    $privacyPage = $stampFile.privacy.page
    $privacyExists = $privacyPage -and (Test-Path -LiteralPath (Join-Path $src $privacyPage) -PathType Leaf)
    Add-Check 'privacy-page' $(if ($privacyExists) { 'PASS' } else { 'OPEN' }) $(if ($privacyExists) { "page $privacyPage exists in the candidate" } else { 'the declared privacy page is missing from the candidate' })
    Add-Check 'privacy' 'OPEN' 'manually compare permissions.md, the privacy pages and Play data safety for this version'
    Add-Check 'distribution-reach' 'OPEN' 'review Play countries, age rating, form factors and bundle targeting for every shipping package'
    $missingChannels = @('github', 'play' | Where-Object { $_ -notin @($stampFile.channels) })
    Add-Check 'channels' $(if ($missingChannels.Count) { 'OPEN' } else { 'PASS' }) $(if ($missingChannels.Count) { "not declared: $($missingChannels -join ', ')" } else { 'GitHub sideload and Play declared' })

    $verdict = Write-Verdict $version
    if ($verdict -eq 'PASS') {
        $harness = Join-Path $script:RepoRoot 'tools\harness.ps1'
        $ledgerKind = if ($WorkingTree -or $rehearsal) { 'test' } else { 'release' }
        $ledgerEntries = @(
            @{ pkg = 'phone'; flavor = 'store'; file = "tourist-phone-store-$version.aab" },
            @{ pkg = 'phone'; flavor = 'noLegal'; file = "tourist-phone-noLegal-$version.apk" },
            @{ pkg = 'wear'; flavor = 'store'; file = "tourist-wear-store-$version.aab" },
            @{ pkg = 'wear'; flavor = 'noLegal'; file = "tourist-wear-noLegal-$version.apk" },
            @{ pkg = 'watchface'; flavor = 'default'; file = "tourist-watchface-$version.aab" }
        )
        foreach ($entry in $ledgerEntries) {
            $artifactPath = Join-Path $pkgDir $entry.file
            try {
                $rlArgs = @('releases/release-ledger', 'build', '-Package', $entry.pkg, '-Flavor', $entry.flavor,
                    '-Kind', $ledgerKind, '-Version', $version, '-Artifact', $artifactPath)
                if ($rehearsal) { $rlArgs += @('-Note', 'rehearsal keys') }
                & pwsh -NoProfile -File $harness @rlArgs
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "preflight: release-ledger build ($($entry.pkg)/$($entry.flavor)) exited $LASTEXITCODE (ignored)."
                }
            } catch {
                Write-Warning "preflight: release-ledger build ($($entry.pkg)/$($entry.flavor)) failed: $($_.Exception.Message)"
            }
        }
    }
    exit $(if ($verdict -eq 'PASS') { 0 } else { 1 })
} catch {
    Write-Error "preflight could not run: $($_.Exception.Message)" -ErrorAction Continue
    if (Test-Path -LiteralPath $out -PathType Container) {
        try {
            Add-Check 'preflight' 'FAIL' $_.Exception.Message
            $null = Write-Verdict $candidateVersion
        } catch { Write-Error "Could not write the failed verdict: $($_.Exception.Message)" -ErrorAction Continue }
    }
    exit 2
}
