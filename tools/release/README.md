# Release pipeline

The build side of a release (S0010): keys, the pre-release sweep and its written verdict, the update proof.
Nothing here tags, pushes, uploads or publishes; that is the `release` skill's one-way step, run only when
the owner asks for that exact release.

| Script | Who, when | What it does |
| --- | --- | --- |
| `new-release-keys.ps1` | once (created 2026-11-17, S0010 Q1) | creates the app signing key and the upload key and the `keystore.properties` the build reads, in `P:\ANDROID\Tourist_credentials` |
| `new-release-keys.ps1 -Rehearsal -Destination temp/<ticket>/keys` | a dry run | the same with throwaway keys and random passwords, under `temp/` only |
| `preflight.ps1 [-Ref <commit>] [-Keys <file>] [-Version <name>] [-Bundletool <jar>]` | start of every release | builds and judges every package, writes the build verdict (exit 0 PASS, 1 FAIL, 2 could not run) |
| `write-notices.ps1 [-Module phone,wear] [-Check]` | at the release, after a dependency change, before `preflight.ps1` | writes `THIRD-PARTY-NOTICES.txt` into the phone and watch assets from the components Gradle resolves for the store and noLegal release builds, with each license and the full Apache License 2.0 text (`licenses/Apache-2.0.txt`); a group with no license in its table stops it (exit 1); `-Check` reports a stale file; runs Gradle, release tier |
| `update-proof.ps1 -Serial <emulator> -Prior <apk> -Candidate <apk> [-NoLaunch]` | after a PASS | installs the candidate over a real prior install and checks version, install identity and data |
| `finalize-release.ps1 -Preflight <json> -ManualReview <json> [-DryRun] [-ExcludeWatchFace]` | after the build, device and manual checks | combines the evidence and writes a version-specific verdict; never publishes |
| `publish-play-release.ps1 -Authorization <json> [-Mode Plan\|Access\|Publish\|ReadBack] [-Execute -AuthorizationSha256 <hash>] [-ConsoleObservation <json>]` | the API half of a release, on the owner's order of that exact release (TOURST-0101) | the guarded Play Developer API publisher: `Plan` (default) judges the release binding offline; `Access` confirms read and edit access of each app without a commit; `Publish` runs one edit and one commit per app with `changesInReviewBehavior=ERROR_IF_IN_REVIEW` on both commit modes; `ReadBack` reads configured tracks and the release lifecycle apart (below). Exit 0 / 1 stop / 2 could not run / 3 indeterminate commit |
| `test-play-publisher.ps1` | after editing the publisher | self-test on a fake Play transport: binding, key path, token request, both commit modes with the guard, review stops, invalidation, indeterminate commit, lock, access probe, read-back; opens no connection |
| `publish-apk.ps1 [-BuildType debug\|release\|all] [-Module <m,..>] [-Variant <v,..>] [-Release <version>] [-Path <apk,..>] [-Destination <dir>] [-WhatIf]` | after any Gradle build; after a pre-flight with `-Release` | copies the built APKs, raw, to the Drive work folder `c:\GD\WORK\Tourist` (`TOURIST_APK_DEST` or `-Destination` change it); builds nothing, never fails a build, leaves a byte-identical file alone, flags a stale output (below) |
| `check-family-gate.ps1 [-Root <tree>] [-Version <name>] [-OutDir <dir>]` | run by `preflight.ps1`; by hand on request | the family gate (S0053): six release-blocking checks and one PASS or FAIL line naming the version (below) |
| `check-contract-versions.ps1`, `check-help-docs.ps1`, `check-independence.ps1` | run by `check-family-gate.ps1`; by hand on request | gates 4, 5 and 6 of the family gate, each exit 0 PASS, 1 FAIL, 2 could not run |
| `test-family-gate.ps1 [-Section contracts\|independence\|help\|gate\|gate-open]` | after editing the family gate scripts | self-test of the three checks and the verdict line on throw-away trees, 29 cases; each section is a run of 3 to 6 seconds |
| `test-release.ps1` | after editing the reach comparison | checks reach-shrink and reach-expansion cases on synthetic packages |
| `test-update-proof.ps1` | after editing update proof | checks that occupied or mismatched packages are refused before device writes, using synthetic tools |
| `test-final-verdict.ps1` | after editing the final verdict | checks the verdict against synthetic passing and failing evidence |

Run every script as `pwsh -NoProfile -File tools/release/<script>.ps1 ..` from the repository root.

## Delivering APKs to the Drive folder

`publish-apk.ps1` is the one script that puts APKs where they are picked up from; nobody copies them by hand. With no
argument it takes every APK a Gradle build left under `phone`, `wear` and `watchface` (`build/outputs/apk`) and copies
it as `Tourist_<module>_<variant>_<buildType>.apk`, an unversioned name that overwrites the previous build (for example
`Tourist_phone_store_debug.apk`, `Tourist_watchface_debug.apk`). A release APK built without the keystore ends in
`_unsigned` and cannot be installed. The console line of each file carries its size, the `versionName` read from
`output-metadata.json` and the build time; an output older than 24 hours is flagged `STALE`, because the script copies
what is on disk and does not build. `-Module phone,wear` and `-Variant store` narrow the set. The launcher at the repository
root builds and delivers in one step: `.\a.ps1 d` (phone, store, debug), `nd`, `wd`, `wnd`, `wfd`, `da` (all five debug APKs);
`.\a.ps1 pa` is this script alone (`tools/builders/build-debug.ps1` runs the Gradle call, `--no-daemon`, and then this script
for exactly the APKs it built). `.\a.ps1` with no command lists every command.

`-Release <version>` copies the APKs of that pre-flight (`temp/release/<version>/packages`) under their own versioned names;
AABs are never copied. It is an explicit step after the verdict, never part of the pre-flight: the release builds are
signed with the owner's keys and the folder syncs to the cloud. `-Path` copies named files under their own names;
`-WhatIf` lists the copies and writes nothing. When `c:\GD\WORK` is not on the machine the script warns and exits 0, so a
caller's build is never failed by its courtesy copy; a missing source or a failed copy exits 1.

## Keys and signatures

Owner decision 4.2: Play App Signing with the product's own key imported as the app signing key, plus a
separate upload key. The build (build-logic `ReleaseSigning`) reads one properties file, named by
`TOURIST_KEYSTORE_PROPERTIES` or found as `keystore.properties` in the repository root (ignored by git):
`storeFile`, `storePassword`, `keyAlias`, `keyPassword` for the app signing key and the same four with the
prefix `upload.` for the upload key.

| Package | Signed with | Why |
| --- | --- | --- |
| phone and wear, `noLegal` APKs | app signing key | sideload; the same certificate Play puts on its downloads |
| phone and wear, `store` APKs and AABs | upload key | uploaded to Play, which re-signs them with the app signing key |
| watch face APK and AAB | upload key | Play-bound; it has no variants |

A locally built `store` APK therefore does not update a `noLegal` install (two certificates); a store build
installed from Play does. The phone and the watch of one variant always share a certificate, which the Data
Layer needs. Without the properties file the release packages are built unsigned, with a warning; without
the `upload.` keys the Play-bound ones are.

APK signatures are verified with `apksigner`. AAB signatures are checked with `jarsigner` before their
certificate is read; an altered archive, unsigned entry or multiple signers fails the signature check.

Importing the app signing key into Play (the PEPK step, completed 2026-11-17 for both console apps in
`docs/play/PLAY_RELEASE_RECORD.md`) and keeping the offline backup (`c:\GD\Private\Tourist_credentials`)
are the owner's, in Play Console (S0027).

## The verdict

`preflight.ps1` judges a commit extracted with `git archive` into a unique directory under `temp/rc/` and
writes `temp/release/<versionName>/`: `preflight.json` and `preflight.md`
(the verdict naming the version), `build.log`, `build-logic.log`, `drift.log`, one log per gate, `packages/`,
`reach-candidate.json`, `permissions.md`.

The release is where the full build and every check above 5 seconds run (TESTING_AND_QA section 2; the fast
tier between releases is `tools/fast-check.ps1`, `CLAUDE.md` section 7). The pre-flight runs all of it on the
judged source:

- the port-ledger drift check and, right after it, the family gate (the next section);
- the script gates: the help gate with freshness (`check-help.ps1`), the UI source gate
  (`check-unified-ui.ps1`), the string and documentation gates, the site gate (`check-site.ps1`, S0057), the promotion gate
  (`tools/promotion/assert-promotion.ps1`, S0012), and their self-tests, including
  `test-release.ps1` for reach, `test-update-proof.ps1` for update-proof preconditions, and
  `test-final-verdict.ps1` for the combined verdict, `test-family-gate.ps1` for the family gate, `tools/parity/test-parity.ps1`
  for the parity map's check and `tools/promotion/test-promotion-gate.ps1` for the promotion gate;
- the build-logic unit tests (`gradlew -p build-logic :convention:test`);
- one Gradle invocation per family, each running its unit suite and release APK and AAB tasks. All three use
  one instant and the corresponding family-specific pinned versionCode, including the watch's separate band.

Without `-Version`, a tag ref `v<versionName>` supplies the version; otherwise a fresh local clock reading
does. `-Version` pins an already chosen version for a retry and must match a version-bearing tag ref. A
version's existing output is never overwritten: use another `-OutRoot` to retain both attempts. A failed or
interrupted pre-flight keeps its scratch and any written verdict under a unique `pending-*` directory.

Each check is PASS, WARN, OPEN or FAIL:

- **FAIL** is a defect of the candidate (drift uncarried, a red gate or self-test, a leak, a failed build or
  test, a missing or unsigned package, a debug or mixed signature, a wrong id or version, a reach shrink,
  native code without notices).
  Any FAIL makes the verdict FAIL.
- **OPEN** includes rehearsal keys, a working-tree snapshot, missing family registration, unverified contract
  rows and manual checks. Supply the standalone Android bundletool JAR with `-Bundletool` or
  `TOURIST_BUNDLETOOL_JAR` to read each AAB's base manifest, version, permissions, SDK, features and native
  base-module ABIs; without it bundle metadata is OPEN. Compare `permissions.md` with the privacy pages and Play data
  safety, review the third-party inventory and notice contents, and check Play countries, age rating, form
  factors and bundle targeting separately. Code or fonts without a notice file stay OPEN until inventoried.
- **WARN** is the release plan not validating; reconcile it and carry on.

`-WorkingTree` judges tracked and non-ignored untracked files, including `PLAN/`, as a snapshot for a dry run.
The build verdict records `buildReady` only when it has no FAIL or OPEN checks. Its `shippable` field is
always false: it does not combine the device and manual evidence into a final release verdict.

The help pages are refreshed before the candidate commit is cut, so the pre-flight's help gate judges them:
the debug build on an emulator, `tools/help/capture-help.ps1`, `build-help.ps1`, `check-help.ps1`
(`tools/help/README.md`). The pre-release sweep is then the verdict plus its device half, each PASS written
into the same folder:

- one `update-proof.ps1` PASS per package that ships;
- the help walk, `tools/help/walk-help.ps1`, on the candidate's debug build;
- the UI device matrix, `tools/ui/run-ui-contracts.ps1` on its `S0015_` AVD (`tools/ui/README.md`).

A FAIL in any of them blocks the release. `finalize-release.ps1` reads the build verdict, validates every
packaged file against its recorded SHA-256 and requires the update proofs for both phone and watch variants
and the face. Each proof names the exact candidate APK by hash. `-ExcludeWatchFace` is for a release whose
owner has decided the face does not ship; it is not accepted for a dry run. A real release needs a commit
source and no unresolved build, contract or key preconditions. A dry run may retain the external OPEN
preconditions and writes `dry-run-verdict.json` with `shippable: false`.

The manual review is a JSON file beside the evidence it names. `preflightSha256` is the SHA-256 of this run's
`preflight.json`, in lowercase. Each evidence file lives inside the pre-flight output folder; its relative
path and SHA-256 bind the review to the actual file. The reviewer records seven PASS checks: `privacy`,
`distribution-reach`, `notices-review`, `help-walk`, `ui-matrix`, `independence-absent` and `independence-beside` (the last
two are the device half of the independence proof, below). If an update proof cannot inspect data,
add a `data-<package-key>` review with independent preservation evidence. A launcherless watch face with no
prior data files needs no such review. If the `notices` check is OPEN, add a `notices` review with the
completed inventory and its outcome; a FAIL for a missing required notice cannot be overridden. Example shape:

```json
{
  "version": "<preflight version>",
  "preflightSha256": "<sha256 of preflight.json>",
  "reviewer": "<reviewer>",
  "checks": [
    { "id": "privacy", "status": "PASS", "evidence": "<what was checked>", "file": "reviews/privacy.txt", "sha256": "<sha256 of the evidence file>" }
  ]
}
```

Each of the other required checks uses the same shape. A missing or mismatched review, proof, artifact or
required gate yields FAIL. A manual review cannot turn a failed build check into PASS. The real verdict is
`release-verdict.json`; the release operation must consume its PASS for the same version before shipping.

Beside the sweep and outside its verdict (S0013 decision 8.4: release candidate only, not a gate), the stand's
measurements run on the candidate's debug build: the S0013 matrix (`PLAN/TOURST-0013_deep-dynamic-audit/INDEX.md`) and the
soak re-measure of S0021 (section 6.4 of that ticket, about 2 hours of emulator time).

## The family gate

This product is one of a family: the standalone app of one FastMediaSorter sub-program, kept in step with it
(`CLAUDE.md` section 2). The family gate (S0053, `check-family-gate.ps1`) is what keeps that true at every release. The
pre-flight runs it on the judged source right after the drift check and records one row per gate, then the verdict line
that `finalize-release.ps1` requires:

```
FAMILY GATE: PASS for <version> - 6 of 6 gates PASS
FAMILY GATE: FAIL for <version> - 3 of 6 gates PASS; not PASS: family-drift, family-parity, ..
```

| Gate (check id) | Red when | Cleared by |
| --- | --- | --- |
| `family-drift` | a FastMediaSorter file the ledger ported has changed and nobody carried it or wrote a decision (`check-drift.ps1`, no lag budget) | `record-port.ps1 -Refresh` with the help and strings of the carry, or `decide-drift.ps1` |
| `family-new-source` | a FastMediaSorter file inside `docs/port-scope.json` has no ledger row and no exclusion; no scope file is red too | `record-port.ps1` or `exclude-source.ps1` |
| `family-parity` | an active FastMediaSorter feature record of the kit scope has no row in `docs/kit-parity.jsonl`, a row is invalid, or a `gap` row is open without an owner exception | the port ticket closes and the row becomes `present`; or the owner's acceptance, `record-parity.ps1 -AcceptGap` (`tools/parity/README.md`) |
| `family-contracts` | a pointer of `docs/contracts/` names an older version than the catalog registry | read the contract's change rows and update the pointer; or a dated row in the pointer README's "Version exceptions" |
| `family-help-docs` | a help page that a ledger row maps to is missing in a shipped locale or differs from its rebuild (`tools/help/build-help.ps1` from the prose and strings), or a `{ui:..}` name does not resolve | `build-help.ps1` and commit the pages |
| `family-independence` | a file of the build surface (Gradle files, `build-logic`, `.github`, every module's main and test sources) names the FastMediaSorter tree or its `TOURIST_FMS_ROOT`, imports its package, or reaches into another product's folder, or a script outside the declared readers calls `Get-SourceRoot` | remove the reference; the drift and parity scripts are the only readers |

A gate that cannot run (no FastMediaSorter root, no catalog) is `OPEN`, and the verdict is FAIL: no verdict stops the
release. Measured 2026-11-14 on this workstation: drift 1.1 s, parity 0.8 s, contracts 0.3 s, help-docs 2.2 s,
independence 0.5 s, all of them under 5 seconds each; the gate and its parts run only at the release (the between-releases
rungs stay `tools/fast-check.ps1 -Area drift` and `-Area parity`).

What the gate does not prove: that a help page's prose states what a carried change now does (a reading, written in the
ticket audit of the carry), and that no Gradle plugin reads the other product (a static scan sees the build's own files).
The device half below carries both ends of that.

### Independence on a device (the device half)

Handoff section 9 items 1, 4 and 5: the kit works with FastMediaSorter absent, installs and updates on its own. Run it on
the candidate packages after the pre-flight PASS, on emulators or devices, and record each result as a review check of the
manual review file (`finalize-release.ps1` requires both):

1. **`independence-absent` - FastMediaSorter not installed.** On a device or emulator whose package list holds no
   `com.sza.fastmediasorter*` package (`adb shell pm list packages | findstr fastmediasorter` prints nothing; keep that
   output as the evidence file), install the candidate release packages (phone, watch app, watch face) and walk every
   kit surface on both form factors: the Tourist dashboard with its compass tile and every other tile, SOS, the water
   flashlight, the screen and camera flashlights, the stopwatch, the counter, the settings, the phone-to-watch unit
   hand-over, the help. Every surface opens and does its work with no prompt that mentions another app. A watch pairs with
   the phone of the same variant only.
2. **`independence-beside` - installed beside FastMediaSorter.** The application ids differ, so both install. On one
   device or emulator install a current FastMediaSorter build and the candidate packages together, then check there is no
   clash: the notifications of SOS and of the lights are the Tourist app's own and open it; the home-screen widgets of each
   app appear in the picker under their own names and work; with a phone paired to a watch, a Tourist SOS or unit change
   from the watch reaches the Tourist phone only (the Data Layer paths are `/tourist/` here and `/fms/` there) and the
   FastMediaSorter watch app is unaffected; the camera torch lit by one app is either taken or reported in use by the other,
   never a crash and never left lit after both are closed. Then update the Tourist packages over a prior Tourist build with
   FastMediaSorter still installed (`update-proof.ps1`, whose prior is always a Tourist package): FastMediaSorter's
   `versionCode`, `lastUpdateTime` and data are unchanged, and Tourist's data survived.
3. **The update itself** is the existing update proof of invariant 6 (one `update-proof.ps1` PASS per shipping package,
   a real prior install, never only a fresh one); item 2 adds only that FastMediaSorter is untouched by it.

A FAIL in either blocks the release like any other. The evidence of each is a file inside the pre-flight output folder,
bound into the review by its path and SHA-256 (the shape above).

## Reach

The first release defines the reach baseline: commit its `reach-candidate.json` as
`tools/release/reach-baseline.json` in the same change that records the release. From then on every candidate
is compared per package (phone and wear per variant, the watch face): a higher minSdk, a dropped ABI or a newly
required feature is a FAIL that needs an owner decision before the release. Countries and form factors are
console settings and are checked in the console (S0027).

## Google Play (`GOOGLE-PLAY` 0.7)

Use the Play Developer API for signed AAB transfer. Follow `store-publish`, Google Play section 7, for the API sequence.
Use Play Console for setup, App content declarations, Publishing overview and the review or publication actions the owner
authorizes. Keep the per-app evidence in [the Play release record](../../docs/play/PLAY_RELEASE_RECORD.md).

1. **Bind the release.** Require the owner's order for the exact release and a written pre-flight PASS naming the version
   and all candidate artifacts. Match each signed AAB and versionCode to its package, upload signer and authorized track.
   Use the release's own notes in `en-US`, `ru-RU` and `uk`, each within 500 characters. The pre-flight derives facts
   from universal APKs (`bundletool build-apks --mode=universal`, then `aapt2`) and runs `check-play-upload.ps1` against
   `play-history.json`. Require increasing versionCodes, the current target-API floor, no reach loss and the FGS check.
   Read the target-API floor for the release and verify Console countries and form factors against the release record.
2. **Check first use and credentials.** The 2026-11-17 entries in the Play release record show accepted Console artifacts
   for both application IDs. Confirm prior accepted artifact evidence for each target app before opening a publishing edit.
   Stop before API upload when the evidence is missing. A Console bootstrap requires separate authorization for the exact
   release and each write. Check the `play-fgs` manifest delta and confirm that each required declaration is saved in App
   content before API upload, outside any edit. If the form is unavailable or saving fails, stop before the API write.
   Set `SZA_PLAY_SERVICE_ACCOUNT_JSON` to the key outside the repositories and confirm the service account's release
   permissions for each target app and track in Play Console. `publish-play-release.ps1 -Mode Access` confirms read and edit access without a commit; a track read proves read access only, and upload and commit rights stay **Unverified** until the authorized upload.
3. **Select the app, cadence and serialization.** Use `com.sza.tourist` with `internal` / `production` for phone and
   `wear:internal` / `wear:production` for Wear OS. Use `com.sza.tourist.watchface` with `wear:internal` / `wear:production`
   for the face. Confirm the exact track IDs before publishing. Recorded `GOOGLE-PLAY` 0.6 section 10 watch release shape:
   **Shape 1 (one salvo)** - a same-app release puts the phone track, any changed Wear OS track, the three release-note
   blocks and any listing changes in one edit and one successful commit, omitting an unchanged watch track; when the watch
   face changes with the release, `com.sza.tourist.watchface` ships in its own edit and review batch in the same sitting.
   Separately authorized phone-only or watch-only releases follow rules 28-30 with the unchanged companion omitted. For each
   app, serialize the publisher (`%LOCALAPPDATA%\sza\play-publishing\<applicationId>.lock`, section 9), Console writes and
   readers that open edits. Finish and delete transient track edits first. Stop if the edit is deleted and reconcile what
   invalidated it.
4. **Prepare, guard and commit.** Use `publish-play-release.ps1` (TOURST-0101), which batches all same-app changes in one edit and sets
   `changesInReviewBehavior=ERROR_IF_IN_REVIEW` on both commit modes. The FastMediaSorter publisher reviewed by the canon
   commits each invocation and omits that guard: it is never used here. Before each commit,
   confirm in Publishing overview that the whole app is clear of review and that the pending Console changes match the
   authorized batch. Use `changesNotSentForReview=true` only on the specific rule 18 refusal and carry the same guard.
   Stop on active or unknown review, `CHANGES_ALREADY_IN_REVIEW`, or an unusable guard. Reconcile an indeterminate commit
   by independent read-back after the edit ends. Never retry that commit.
5. **Read back and record.** After the edit ends, confirm configured track, versionCode, rollout status and note languages.
   Record the track and observation time for any `applications.tracks.releases.list` GET result. Its lifecycle is track-scoped.
   Read the app-wide batch and review in Publishing overview, and claims and declarations in Policy status and App content.
   After approval, run `read-play-public.ps1`, inspect the served artifact, and prove the update over the previous install
   where applicable. Record the mode and result, and keep the signed AAB. Once a bundle reaches a track, update
   `usedVersionCodes`, the corresponding package facts under `lastRelease`, and the dated `declaredFgsTypes` evidence in
   `play-history.json` alongside the release record. Preserve the other package facts when only one form factor ships.

### The publisher (`publish-play-release.ps1`, TOURST-0101)

It performs the API half of steps 2 to 5 and nothing of the Console half. It is run by the owner, or on the owner's written order of that exact release; an agent session never runs a live mode.

- **Authorization record.** The owner writes `play-authorization.json` beside the release's verdicts: `version`, `releaseDir`, `ownerOrder` (who ordered which release, and when), `authorizedOn`, `notes` and `notesSha256` (a file of `en-US`, `ru-RU` and `uk` blocks, each within 500 characters), and per app `package`, `expectedPendingChanges` and `artifacts[]` of `key` (`phone-store`, `wear-store`, `watchface`), `sha256`, `versionCode`, `track` and `status` (`draft` or `completed`). `Plan` (the default) judges it offline against the release's `preflight.json`, `release-verdict.json` (a shippable, non-dry-run PASS naming that pre-flight file), `play-facts.json`, the packaged AABs and `play-history.json`: the pre-flight `play-*` checks PASS (a first-use or OPEN declaration stops the API path), a prior accepted artifact is recorded for the app, every versionCode exceeds every used code, the artifact bytes equal the pre-flight and authorization hashes, and each track is one the artifact may use.
- **Live modes** need `-Execute` and `-AuthorizationSha256` equal to the record's hash, so a changed or stale record cannot run. The key is read only from `SZA_PLAY_SERVICE_ACCOUNT_JSON`, refused inside a repository, and never logged or written; the token is a service-account JWT exchange.
- **Serialization.** An operating-system lock per application id covers the publisher, `Access` and `ReadBack`, so no two of them open an edit for one app together, and a crashed run leaves no stale lock. A Console write is the owner's side of the same rule, attested in the observation below.
- **Console observation** (`-ConsoleObservation`, required by `Publish`): `{ "apps": { "<id>": { "observedAt": "<ISO time>", "inReview": false, "pendingChanges": 0, "consoleWritesQuiet": true } } }`, read from Publishing overview at most 15 minutes before, and read again immediately before each commit. An absent entry, a review state that is not `true` or `false`, a stale time, a review in progress, a pending count other than `expectedPendingChanges` or no quiet attestation stops the run. The release lifecycle GET of every track of the app can add a stop (a release in review) and never clears one.
- **Publish** per app: `edits.insert`; each bundle uploaded (a versionCode already stored must carry the same SHA-256, else stop); each track set with the release name and the three note blocks; `edits.validate`; the fresh observation and lifecycle check; then one commit with `changesInReviewBehavior=ERROR_IF_IN_REVIEW`. The held request (`changesNotSentForReview=true`, same guard) is sent only after an HTTP 400 that names that parameter, and its result is recorded as the mode that landed. `CHANGES_ALREADY_IN_REVIEW`, an edit-deleted answer (contention, never a content defect), any other refusal or a failed pre-commit step stops the app and deletes the open edit. A lost or 5xx commit response is **indeterminate**: no retry, no fallback, the edit is neither deleted nor reused, a lifecycle read is recorded, exit 3. A committed or indeterminate app writes `play/<id>.state.json` in the release folder and is never published again for that version; every run writes `play/<id>-<time>.record.json` (edit id, guard, requests and their kinds, lifecycle observations, no token or key content).
- **ReadBack** after the publishing edit ended: the configured tracks (an edit read, deleted afterwards) are judged against the order (versionCode, status, note languages and text); the release lifecycle of each track (a GET, with its track and time) is printed apart and never changes the verdict; review and verdict, claims and declarations and public serving are named as not established there.
- **Not exercised.** The self-test uses a fake transport. No authenticated request has been made: effective grants, the account's behavior of the guard and of `applications.tracks.releases.list`, and first-AAB acceptance stay **Unverified** until the owner's authorized release.

## Update proof

Emulator only: use a separate clean emulator for each package sharing an application id. The script refuses
an existing install and does not uninstall it. It checks identity and version order before installing the
prior package, then launches it and installs the candidate with `adb install -r`. The device must report the
candidate's versionCode with the same `firstInstallTime`. On a userdebug image (`adb root`) every prior data
file must remain with the same SHA-256, excluding caches. If root is refused, or a launcherless package
has no files to compare, the data step is SKIP. For a dry run the prior is the package of an earlier
pre-flight, at least 15 minutes before the candidate; for a release it is the package last shipped on that
channel.

## Release ledger (`RELEASE-LEDGER` 0.3)

The repository records its last builds and channel publication history in `docs/releases/` (`channels.json`,
`builds.json`, `history.jsonl`, rendered `RELEASES.md`) via `tools/harness.ps1 releases/release-ledger <verb>`
(pointer `docs/contracts/RELEASE-LEDGER.md`; moving `docs/releases/` out of the public git index per 0.3 rule 1 is
tracked by `TOURST-0111`). Never edit `RELEASES.md` by hand.

- **Packages:** `phone`, `wear`, `watchface` (`store` and `noLegal` flavors on `phone` and `wear`, `default` on
  `watchface`).
- **Channels:** `github-phone` and `github-wear` (`SerZhyAle/Tourist_Android` sideload `noLegal`), and one Play
  track entry per track (`play-phone-internal`, `play-phone-prod`, `play-wear-internal`, `play-wear-prod`,
  `play-face-internal`, `play-face-prod`).
- **Build hooks:** `tools/builders/build-debug.ps1` records `debug` builds and `tools/release/preflight.ps1` records
  passing `release` (or `test` for `-WorkingTree` / rehearsal) builds as their last step, warning without failing
  the build on a non-zero ledger exit.
- **Release steps.** Record each channel transition as it happens with `release-ledger publish -Key <channel> -Version <v> -State pending|submitted|live|blocked|rejected|withdrawn`. Run `release-ledger probe` for non-Play channels after the publishing edit ends (per `RELEASE-LEDGER` 0.2, the Play probe writes no ledger event because an API track read is not proof of public serving). Use `release-ledger confirm` with independent Console or public-serving evidence for Play tracks.
