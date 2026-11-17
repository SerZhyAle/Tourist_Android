# CLAUDE.md - Tourist for Android

Shared contracts live outside this repository, in the catalog at `P:\Contracts` - the one file here that names it. Cite a contract by id and section, never by path or link; pointers in `docs/contracts/`.

> **Canon:** the SZA Unified Rules, shipped as the `sza` Claude Code plugin (`/plugin marketplace add SerZhyAle/sza-unified-rules`, `/plugin install sza@sza-unified-rules`; outside Claude Code read `rules/INVARIANTS.md` at https://github.com/SerZhyAle/sza-unified-rules). Consumption model **reference**: the canon is not restated; this file keeps only this repository's deltas. Overlay **B** (Android). Adoption stamp: `.sza-canon.json`. Per-project record: `rules/contrib/tourist_mob.md` in the canon repository. A universal rule that looks wrong for this repo is reported to the canon session, never patched here.

`AGENTS.md` delegates to this file.

## 1. The product

- A hike kit for the phone and the watch: the Tourist dashboard (with a compass hero tile), SOS, the water
  flashlight that no wet touch can switch off, the screen and camera flashlights, a multi-participant stopwatch.
  Phone app and Wear OS app under one application id, plus a watch face.
- "Tourist" is the product name; the store name is "Tourist: Hiking Kit" and the watch face's "Tourist Watch Face"
  (owner, 2026-11-13, closing decision 4.6 for the store). The face's every icon is a capture of the face itself, never a
  drawing: store icon, feature graphic, launcher icon and picker preview come from one capture (`GOOGLE-PLAY` 0.1 rule 25,
  S0080).
- An independent product, extracted from FastMediaSorter Android. The only coupling to any other product is the
  shared contracts catalog: no shared code, no shared Gradle module, no shared release.
- Origin, owner decisions and the extraction source map: `docs/BOOTSTRAP_HANDOFF.md` - written 2026-10-02 by the
  FastMediaSorter session of its ticket S4070, before this repository's first commit. Not edited from this
  repository's sessions; its open items are tickets now, and work is driven from the ticket store, not from the
  handoff.
- Read-only from sessions in this repository: `P:\ANDROID\FastMediaSorter_mob_v2` (the extraction source) and
  `P:\ANDROID\StreamsPlayer_mob` (a sibling extracted the same way: reuse its decisions where they fit, never its
  code).

## 2. Standing law - staying in step with FastMediaSorter (handoff section 6a)

The kit's behaviour must never quietly diverge from FastMediaSorter's. With no shared code allowed, seven
rules carry that guarantee, and each binds every ticket:

1. **Full port, never a rewrite.** Every class of the handoff source map is copied into this tree and cleaned
   (package `com.sza.fastmediasorter` -> `com.sza.tourist`, sorter references cut), together with its unit
   tests. Reimplementing a behaviour that can be ported is refused in review.
2. **Port ledger and drift check.** Every ported file has a row in the committed port ledger: source path in
   FastMediaSorter, the source file's SHA-256 at port time, destination path, port date. The drift-check script
   re-hashes the sources and lists every file changed in FastMediaSorter since its port - the to-do list for
   carrying a fix across. It runs at the start of every release; a change left uncarried is a decision written
   next to its ledger row, never silence. Both exist before the first ported file (S0002). Since S0045 a row also
   carries the destination's SHA-256 (`PORT-LEDGER` rule 2), so an edit made here is visible too (rule 5). Since S0068 the kit's layouts, drawables and widget
   xml are ported files like the Kotlin: a row each (an adapted one is a `partial` row whose region begins `adapted:`), and a
   file of a kit name under `res` with no row is `NEW SOURCE`; the manifests and the help pages are not watched (`limits` of
   `docs/port-scope.json`: the help pages are authored here, FastMediaSorter's are a reference). The phone's and the watch's value
   tables (strings, dimens, colors, styles) have no row and are watched per key since S0071, beside the contract:
   `docs/port-values.jsonl` anchors FastMediaSorter's default value of every key a ported file uses and both tables define,
   `tools/port-ledger/check-values.ps1` reports `VALUE DRIFT`, `VALUE GONE` and `UNANCHORED` (run first by `-Area drift`, under
   the same lag budget, and by the release preflight with none), and `record-values.ps1` anchors, carries (`-Refresh`) or decides
   (`-Decide`) a key (`tools/port-ledger/README.md`, Values).
3. **No behaviour contract for the kit as a whole (S0046, decided 2026-11-14).** The SOS signal, the dashboard
   and its tiles, the stopwatch and the unit hand-over touch no second product: the Data Layer paths use disjoint
   prefixes (`/tourist/` here, `/fms/` in FastMediaSorter), so nothing else reads them and there is no cross-product
   wire to write down; for these the ledger is the whole guarantee. Two catalog contracts bind the kit's edges and are
   cited, never restated: `INPUT-PARITY` 0.7 section 3.3 (the water flashlight is a touch-locked screen, a permanent
   variant) and `PORT-LEDGER` 0.1 (the ledger and its check); their pointers are in `docs/contracts/`. A behaviour that
   must be shared with a third product is written in the catalog first, never as a document here; a Tourist watch
   talking to a FastMediaSorter phone would be a new owner decision and a new contract.
4. **Build order: FastMediaSorter first.** A new kit capability is realised in FastMediaSorter and ported here
   afterwards through the ledger (owner, 2026-11-13); it is never built here ahead of it. A new FastMediaSorter
   feature record or a new file inside the kit scope (S0051, S0052) opens a port ticket here, and the two tickets name
   each other, as FastMediaSorter S4560 / S0037, S4524 / S0038 and S4525 / S0039 do.
5. **Carry-back.** An edit made here to a ported file, or to a seam file that adapts ported behaviour, is classified
   once in `docs/local-divergence.jsonl` (`tools/port-ledger/classify-local.ps1`): `local-by-design` with its reason, or
   `carry-back` with a request pack in the S0028 form at `PLAN/<ticket>/requests/fms-<topic>.md`. The owner delivers the
   pack to FastMediaSorter's own session; it is never applied from here (section 1, read-only), and the request stays
   open until FastMediaSorter applies or declines it, closed only by `classify-local.ps1 -Resolve` with FastMediaSorter's
   answer as evidence. `tools/port-ledger/report-local.ps1` lists the unclassified edits and the open requests; the open
   count is reported to the release gate and never blocks it (S0053). A defect found here in ported behaviour is
   reported this way, never fixed in FastMediaSorter's tree (`PORT-LEDGER` rule 10).
6. **Cadence and lag budget between releases (S0044).** The drift check does not wait for a release:
   `tools/fast-check.ps1 -Area drift` (read-only, 1.3 s measured 2026-11-14, section 7) runs at two moments - at the
   start of every working session in this repository, before the first edit, and at the end of every ticket that
   touches a ported file or a seam file (rule 5), before the ticket takes `Implemented` (again after any later edit
   of those files). It is the one cadence of every report of the family "what changed in FastMediaSorter": the parity
   inventory (S0051) joined the wrapper as `-Area parity` on 2026-11-14 (1.03 s measured, section 7), and the new-source
   detection (S0052) joined `-Area drift` itself the same day (1.3 to 1.4 s measured, section 7): `check-drift.ps1` reports
   `NEW SOURCE`, a FastMediaSorter file inside `docs/port-scope.json` with no ledger row and no exclusion, beside `DRIFT`,
   under the same lag budget, counted from the date the file's current version appeared; it is answered by porting the
   file (`record-port.ps1`) or by an exclusion with a reason (`exclude-source.ps1`), never left. **The lag budget is 7 days** (the
   default written by S0044 on 2026-11-14, not an owner figure: the owner may set another by changing `-LagBudgetDays` of
   `tools/fast-check.ps1` and this sentence together): the greatest age of an uncarried, undecided FastMediaSorter change,
   counted from the date the changed source's current version appeared - its commit date, or the file's last-write date
   while the edit is not committed there. Within the budget the check lists the rows and exits 0; past it, or when no age
   can be found, it exits 1, and a ticket that touches a ported file is not closed while it is red: carry the row
   (`record-port.ps1 -Refresh`) or write the decision (`decide-drift.ps1`), never wait the budget out. The budget exists
   because a lag nobody sees grows unseen (on 2026-11-13, 17 changed sources had waited two to three weeks); the release
   keeps its stricter form - `tools/release/preflight.ps1` runs `check-drift.ps1` with no budget, so zero uncovered
   rows, whatever their age (`family-parity-release-gate`, S0053).
7. **Documentation travels with the carry (S0049).** Carrying a behaviour change is not complete while the help and the
   strings that describe it are old: in the same edit, every shipped locale (en, ru, uk), and the `{ui:..}` names the help
   prose cites. What a row affects is written in its `docs` field in `docs/port-ledger.jsonl` (`PORT-LEDGER` 0.1 rule 2: the
   help pages that describe the row's behaviour; `tools/port-ledger/map-docs.ps1` writes it, `record-port.ps1 -Docs` sets it for
   one row), and `check-drift.ps1` prints `affected help:` under every uncarried row, so the carry list is also the
   documentation to-do list. A new ported file with user-visible behaviour is mapped when its row is written. When a text must
   change, FastMediaSorter's own help page for the same behaviour (`app_v2/src/main/assets/help/<locale>/`, read-only, section 1) may be read
   for its decisions - what it says, in which order, which claims it refuses - and its wording is never copied: this product's
   pages keep their own anatomy, their own strings and their own present-tense text. A carry whose help needs no change says so in the
   ticket audit (the pages read, no change), never silence. `tools/help/check-help.ps1` keeps the mapping honest: a `docs`
   entry that names no page or no file fails, and so does a page of the help map that no row names (an exemption for a page
   with no ported behaviour is written in `docs/help/help.config.json` with its reason; none stands since S0065 gave the
   launcher page a ported watch control). README and listing sentences have no machine link: a
   carry that changes what the product claims reads `docs/play/PLAY_LISTING.md` and the README as well (`feature-to-site`).

## 3. Frozen anchors and owner decisions

- **Application ids** (owner, 2026-10-02): `com.sza.tourist` for phone and watch (one shared id - the Data Layer
  requires it) and for the noLegal variant, which never meets the store variant on one store;
  `com.sza.tourist.watchface` for the watch face. Frozen forever once the first package ships.
- **Signing** (owner, 2026-10-02): the key lives in `P:\ANDROID\Tourist_credentials`, outside the repository;
  Play App Signing with this product's own key imported as the app signing key, plus a separate upload key.
  Store builds and sideload APKs carry one signature. The keys exist since 2026-11-17 (`tourist-app-signing.jks` and
  `tourist-upload.jks`, created on the owner's order, S0010 Q1); the console key exchange is the owner's step.
- **License:** MIT (owner, 2026-10-02).
- **Watch face:** the module exists (owner, 2026-10-02); its composition is decided before S0009.
- **Variants:** two - `store` and `noLegal`. Interface in `src/main`, implementation in the variant source set,
  one DI module per variant. The FastMediaSorter flavor matrix is not inherited.
- **Location** is foreground-only, read through the platform `LocationManager` while a screen is open: no
  background location, no Google Play services dependency for it. A watch in ambient is not an open screen
  (owner, 2026-11-08): the dashboard's sensor and location registrations stop there and restart on interactive
  wake.
- **The water flashlight's rule** - no wet touch can switch it off - is the product's signature and is ported
  exactly.
- **Public presence** (owner's order of 2026-11-13, "Выполни всё это теперь для Tourist_mob", the DeviceInfo procedure
  of canon S0058; the owner's answers of the same day are recorded in `docs/play/PLAY_DATA_SAFETY.md` and S0054):
  - public remote `https://github.com/SerZhyAle/Tourist_Android`, branch `main`; the first push included `PLAN/`;
    issues on, wiki and projects off; the five foundation commits were rewritten before the push to drop a private
    address (backup bundle outside the repository), and the product tree arrived in commit `5db4d6e`;
  - GitHub Pages from `site/` by `.github/workflows/pages.yml` (check on Windows, deploy on Linux): the three privacy
    pages, `sitemap.xml` and `robots.txt` answer 200; the landing, guide and support pages went live on 2026-11-14
    (S0026, commit `ce78efe`), the site root `https://serzhyale.github.io/Tourist_Android/` answers 200 and is the
    repository homepage; the website field of both Play listings holds it (saved 2026-11-15, S0054 item 4);
  - Play Console, personal account `8446656778368889827`: `com.sza.tourist` ("Tourist: Hiking Kit", app
    `4975092571968022444`) and `com.sza.tourist.watchface` ("Tourist Watch Face", app `4973503680609248842`), both App,
    Free, both package names now bound to the account; App content of both "all caught up", store settings, the
    en-US/ru-RU/uk listing of the main app with icon and feature graphic, and the Wear OS form factor of both are recorded
    in `docs/play/PLAY_DATA_SAFETY.md` ("Console record") and `docs/play/PLAY_LISTING.md`. Nothing is uploaded or
    published; what remains is S0054.
- Open owner decisions are owner-input items inside the ticket of the phase that needs them (section 3.3 of each
  ticket); each is asked once, in question-with-options form, right before that phase.

## 4. Ticket store and the release package plan

- **The harness is adopted from the plugin, not copied.** Run any harness script through the forwarder:
  `pwsh -NoProfile -File tools/harness.ps1 <cluster>/<script> [args]` (for example `spec_catalog/validate`,
  `spec_catalog/select -Id S0002 -Format json`). Configuration is `.sza-profile.json` and nothing else; never
  edit or copy a harness script.
- **Ticket ids:** `S0001` onward (`^S\d{4}$`, the harness grammar, which its allocator hard-codes). These ids
  overlap FastMediaSorter's and StreamsPlayer's S spaces, so a ticket of another repository is always cited with
  the repository name next to its id.
- Specs: `PLAN/Sxxxx_<slug>.md`. Journal: `PLAN/spec-catalog.jsonl`, written only through `spec_catalog/insert`,
  `update`, `close`, `archive` - never by hand.
- **Release package plan** - six decisions, recorded once:
  1. Files: `PLAN/RELEASE_QUEUE.md` (work remaining), `PLAN/RELEASE_READY.md` (ready),
     `PLAN/RELEASE_QUEUE_DONE.md` (shipped history, newest first).
  2. Single write path: every journal mutation goes through the harness's `Write-Catalog`, which calls
     `Sync-ReleaseQueue`; no skill or script maintains the files by itself.
  3. Ready set: `Implemented`, `Verified`, `BlockNeedUserTest`. Work remaining: `Draft`, `Approved`, `Tactical`,
     `In Progress`, `Partial`, `Broken`, `BlockByOtherTask`, `BlockQuestions`, `BlockExternal`. `Archived` leaves
     the plan.
  4. Package number: the `current-next-release:` marker in `PLAN/RELEASE_QUEUE.md`, starting at 1, advanced by
     `-Ship`. Not tied to a branch - this repository works on `main`. `--` is the not-scheduled bucket.
  5. Operator commands (all through `tools/harness.ps1 spec_catalog/release-queue`): `-List`, `-List -Ready`,
     `-Validate`, `-Reconcile`, `-SetCurrent N`, `-Ship -Release N [-Version X] -DryRun`. Package headings and
     line order are the owner's; no script reorders them.
  6. `PLAN/`, its journal and its archive are local and ignored by Git (owner, 2026-11-16).

## 5. Repository layout

- `PLAN/` - tickets and the release plan. `docs/` - the handoff record, `docs/contracts/` pointers and `docs/play/`
  (the Play listing texts, the App content and IARC answers, the listing graphics). `site/` - the hand-written privacy
  pages (en, ru, uk), the landing, guide and support pages that `tools/site/build-site.ps1` renders from the copy deck
  `tools/site/deck.json` (render targets: edit the deck, never the pages), the page layer `site/assets/policy.css` and
  the vendored family kit, checked by `tools/site/check-site.ps1` and published to GitHub Pages by
  `.github/workflows/pages.yml`. `tools/` - the harness forwarder and the product's gates; `tools/store/` renders the
  listing graphics. Gradle modules (phone, wear, watchface) arrive with S0002.
- Scratch and evidence that is not committed: `temp/<ticket>/` (gitignored). `.gitignore` carries the leak
  globs for signing material.
- Android SDK on this machine: `C:\Users\serzh\AppData\Local\Android\Sdk`.

## 6. In-app help (S0014, `CONTEXT-HELP`)

- **The help map** is `phone/src/main/assets/help/help-map.json`: one row per surface the phone app and the watch app
  draw, with its form (`page`, `inherit` or `none`; `layer` and `both` are not built) and the elements of its page in
  marker order. The resolver and the gate read the same file. A new screen, dialog or widget - on the phone or on the
  watch - needs a row in the same edit (the gate fails without it); a screen whose touch must never be spent keeps
  `ask: off` and says why.
- **Where things live.** Prose: `docs/help/src/<help>.json`, all shipped locales in one file, UI names written as
  `{ui:string_name}` so a renamed button is renamed in its help, and a name the watch shows as `{wear:string_name}`.
  Generated, never edited by hand: the pages and screenshots under `phone/src/main/assets/help/<locale>/` and the
  capture records in `docs/help/shots/`.
  Tools: `tools/help/` (README there): `capture-help.ps1` (emulator), `build-help.ps1`, `check-help.ps1` (the gate).
- **The watch has no help button and no key**, but its screens are surfaces (`CONTEXT-HELP` 0.4 items L and M, built in
  S0061): each watch screen, sheet, page and confirmation has a map row marked `"app": "wear"` that `inherit`s from the phone
  surface of the same program (or is `none` for a confirmation), and that surface's page names it in its `e-watch` entry,
  in every shipped locale, with the watch's own string. The gate enumerates the watch surfaces from the wear source, so a
  new watch screen without a row fails it. A watch screen whose touch must never be spent (the water flashlight, SOS, the
  dashboard lock) keeps `ask: off` and says why. Location truth and the over-claim lines of S0012 section
  2.1 bind help text; the water flashlight is a touch lock, not waterproofing, and SOS sends no SMS and makes no call.

## 7. Verification between releases

Between releases run only checks measured at 5 seconds or less and a direct inspection of the change; defer the
full build and slower or unmeasured tests to the release (TESTING_AND_QA section 2). Record each skipped rung in
the ticket audit as `RELEASE` with the exact release command; report "not built, not tested until the release".

- Fast command: `pwsh -NoProfile -File tools/fast-check.ps1 -Area ui`, or `-Area help`, or `-Area docs` after an
  edit to the documentation corpus, or `-Area site` after an edit of `site/` or `tools/site/` (1.3 s measured
  2026-11-14; run `tools/site/build-site.ps1` first after a deck edit); for a PowerShell edit use `-Area scripts -Path <script.ps1>`. The scripts
  check parses the named file; it does not prove its behaviour.
- Launcher (`a.ps1` at the root, owner's order of 2026-11-15, the shape of FastMediaSorter's `a.ps1`): `.\a.ps1 <command> [options]`
  is a short name for a script of this repository, forwards every option and returns the script's exit code; `.\a.ps1` alone lists
  the commands. `d`, `nd`, `wd`, `wnd`, `wfd` and `da` build debug APKs and copy them to `c:\GD\WORK\Tourist`
  (`tools/release/publish-apk.ps1`, `tools/release/README.md`); `id`, `ind`, `iw`, `iwn` and `iwf` install a built one; the fast
  checks have names (`fdrift`, `fparity`, `fui`, `fdocs`, `fsite`, `fhelp`, `f -Area <area>`). A release-tier command - a build, `pf`,
  `up`, `fin` - is refused in an agent shell with exit 6 unless the owner named the run (`TOURIST_TIER=Release`): the rule of this
  section, kept in the table of `a.ps1`.
- Drift between releases (S0044): `pwsh -NoProfile -File tools/fast-check.ps1 -Area drift` is a between-releases rung, run
  at the two moments of section 2 rule 6. It calls `tools/port-ledger/check-values.ps1 -MaxAgeDays 7` (S0071, the value
  tables per key; its verdict line begins `OK:`, `VALUES WITHIN BUDGET:` or `VALUES PAST BUDGET:`), then
  `tools/port-ledger/check-drift.ps1 -MaxAgeDays 7`, exits with the greater code, and reads the
  FastMediaSorter tree without writing to it. Exit 0: nothing uncarried, or every uncarried row is within the lag budget
  (listed, last line `OK:` or `WITHIN BUDGET:`); exit 1: a row past the budget, of unknown age, or with no destination here
  (`PAST BUDGET:`); exit 2: the check could not run. **What a ticket audit records:** for a ticket that touched a ported
  or seam file, one line with the command, its exit code and the verdict line, and the count and oldest age of the
  uncarried rows it listed. Exit 0 is PASS (rows within the budget are the budget's tolerance, not a failure); exit 1 is
  FAIL and the ticket does not take `Implemented` until the row is carried or decided; exit 2 is UNCHECKABLE with the
  reason and the release re-runs it. The release form is the same script with no budget (any uncarried row fails). Since S0052 an
  uncarried item is also a `NEW SOURCE` (listed with its age; the last line counts rows and new source files); excluded files are
  counted and a ticketed gap is listed as `gap`, neither fails. The include globs of `docs/port-scope.json` are edited together
  with any new kit area, and a new exclusion is checked by re-running the same command.
- Feature parity between releases (S0051): `pwsh -NoProfile -File tools/fast-check.ps1 -Area parity` (1.03 s measured
  2026-11-14, three runs, exit 0) calls `tools/parity/check-parity.ps1`: it reads FastMediaSorter's `docs/ALL_FEATURES.jsonl`
  without writing to it and lists every active record inside the scope file `docs/kit-parity-scope.json` that has no row in
  the map `docs/kit-parity.jsonl` (`NEW`), and every row that breaks the rules of `tools/parity/README.md` (`INVALID`).
  Exit 0: every in-scope record has a sound row, open `gap` rows only counted (last line `OK:`); exit 1: `NEW FUNCTIONALITY:`
  or `INVALID ROWS:`; exit 2: could not run. It is run at the start of a session beside the drift check, and after any edit
  of the map or the scope file; a `NEW` line is resolved with `tools/parity/record-parity.ps1` (present, absent-by-design or
  a ticketed gap), never left. The release form adds `-FailOnGap`; its self-test `tools/parity/test-parity.ps1` (6.8 s) is
  release tier.
- String tables (S0042): any edit of a `values*/*.xml` file runs `-Area strings` (`-Area ui` includes it): it
  fails on double-encoded text, invalid UTF-8, a BOM, U+FFFD, C1 or NUL characters in every table of phone, wear
  and watchface, 0.6 s. A table is edited only through UTF-8-explicit tools; Windows PowerShell 5.1 `Get-Content`
  without `-Encoding` re-encodes it (`tools/strings/README.md`). After an edit of `tools/strings/`, run its
  self-test: `pwsh -NoProfile -File tools/strings/test-string-tables.ps1` (1.8 s).
- Promotion sources (S0012): any edit of the README, a string table, the copy deck, the help prose, a Play listing file,
  `docs/POSITIONING.md` or `tools/promotion/forbidden-terms.json` runs `pwsh -NoProfile -File tools/fast-check.ps1 -Area promo`
  (1.04 s measured 2026-11-14; `-Area ui` does not include it): no other product's name or over-claim in a published text, the
  listings inside 30, 80 and 4000 characters and agreeing with `docs/POSITIONING.md`, valid topics, the one contact, no analytics
  SDK. Its self-test `tools/promotion/test-promotion-gate.ps1` (28 cases in four `-Group` runs, 6 to 16 s each on a loaded machine
  2026-11-14) and the counter script `write-checkpoint.ps1` (3.8 s, network reads) are release tier (`tools/promotion/README.md`).
- Documents: a new file under `docs/` (or a Markdown file under `tools/`) needs a record in
  `docs/DOCUMENT_REGISTRY.jsonl` in the same edit; the local `PLAN/` registry is outside the gate; `-Area docs` fails without
  it (S0029, `tools/docs/README.md`).
- Measured 2026-10-29 with a process-inclusive Stopwatch: UI source gate 0.380 s (exit 0); help gate with
  `-SkipFreshness` 1.369 s (exit 1, existing capture/baseline findings); full help gate 1.527 s (exit 1);
  port-ledger self-test 5.685 s (exit 0, release tier). Through the wrapper, same method: `-Area docs` 1.906 s
  (exit 0); the full timing list is in S0030. The docs self-test, the build-logic tests and the device scripts
  have no recorded time: release tier.
- Measured 2026-11-14 (S0044), same method, ledger of 378 rows, one uncarried row: `check-drift.ps1` run directly
  0.62, 0.64, 0.65 s (exit 1, release form); `fast-check.ps1 -Area drift` 0.912, 0.927, 0.933 s (exit 0, within the
  budget); port-ledger self-test `-Section age` 0.84 s (11 cases, exit 0) and `-Section local` 0.8 s (27 cases, exit 0).
  The `-Section ledger` cases (child processes) have no recorded time of their own: release tier.
- Measured 2026-11-14 (S0052), same method, ledger of 379 rows and a port scope of 371 source files: `fast-check.ps1 -Area drift`
  1.309, 1.355, 1.413 s (exit 0, within the budget, no `NEW SOURCE`); `check-drift.ps1` run directly 1.130 s (exit 1, release form,
  the one uncarried row); port-ledger self-test `-Section scope` 1.16 s (34 cases, exit 0), `-Section age` 0.91 s (11 cases),
  `-Section local` 0.79 s (27) and `-Section docs` 0.73 s (22), all exit 0. The `-Section ledger` cases still have no recorded
  time: release tier.
- Measured 2026-11-14 (S0068), same method, ledger of 490 rows (86 of them resources) and a port scope of 437 source files:
  `fast-check.ps1 -Area drift` 1.303, 1.322, 1.395 s (exit 0, within the budget, 0 `NEW SOURCE`, 3 ticketed gaps); port-ledger self-test
  `-Section scope` 1.48 s (41 cases, exit 0, the 7 resource cases included).
- Measured 2026-11-14 (S0071), same method, ledger of 491 rows and 502 value anchors: `fast-check.ps1 -Area drift` (now the value
  check, then the drift check) 2.349, 2.428, 2.341 s (exit 0, 502 values in step, the drift row within the budget);
  `check-values.ps1` run alone 1.0 to 1.2 s; port-ledger self-test `-Section values` 1.02 s (15 cases, exit 0).
- Known red: the help gate has stale/missing captures and stale baseline entries, tracked with S0014; it remains
  a gate, never a green result. Gradle suites have no fast form or recorded time and belong to release.
- Release: the first step is the contract catch-up (canon `CONTRACTS` section 6 item 6, the owner's order of
  2026-11-15, carried out for this product by S0078): `tools/contract-lag.ps1 -Product "Tourist Android" -EmitSpec`
  (the canon checkout `P:\WEB\sza-unified-rules\tools\contract-lag.ps1`, or the plugin's copy) writes the
  synchronization spec, every document-log entry it lists is read against the code, a divergence is fixed or recorded
  as a dated exception, and this product's own registry rows move to the current versions with fresh dates, before
  `pwsh -NoProfile -File tools/release/preflight.ps1` runs the drift check, the family gate (S0053,
  `tools/release/check-family-gate.ps1`: drift, new source, feature parity with the owner's exception to a gap, contract pointer
  versions, help pages current in every locale, static independence; one PASS or FAIL line naming the version), every script gate
  (help with freshness, UI source, string tables, docs) and the self-tests, the build-logic tests, and the full Gradle build with
  every module's unit suite, then the `GOOGLE-PLAY` 0.1 rung-2 rows on a universal APK of each bundle (S0079, `play-*`:
  versionCode history, target-API floor, reach, foreground-service declarations; bundletool required); complete the device half in `tools/release/README.md` (help capture and walk, UI matrix, update proof,
  and the independence proof: installed with FastMediaSorter absent, then beside it).
