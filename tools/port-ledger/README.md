# Port ledger, drift check and local divergence

Handoff section 6a, mechanism 2: this product copies FastMediaSorter's kit code instead of sharing it,
so a fix made in FastMediaSorter after the copy has to be found and carried across, and a fix made here
has to be found and handed back. The ledger (`docs/port-ledger.jsonl`) records what was copied from which
version and in which state; the scripts here keep it honest. They read FastMediaSorter and never write to it.
The ledger format is `PORT-LEDGER` 0.1 (rules 2, 4, 7 and 10 of the catalog contract).

| Script | When | What it does |
| --- | --- | --- |
| `record-port.ps1 -Source <fms path> -Destination <path here>` | right after porting a file | adds the row with the source's SHA-256 and the destination's SHA-256 as they are now |
| `check-drift.ps1 [-History] [-Json] [-MaxAgeDays N] [-Scope <file>]` | start of every release (no budget); between releases through `fast-check.ps1 -Area drift` (budget 7) | lists every ported file whose source changed since and every `NEW SOURCE` (a file inside `docs/port-scope.json` with no row and no exclusion); exit 1 if any is uncarried (with `-MaxAgeDays`: older than N days); lists `LOCAL EDIT` rows, which never change the exit code |
| `exclude-source.ps1 -Source <fms path or glob> -Reason "<why>" [-Pin] [-Ticket Snnnn]` | a `NEW SOURCE` is not the kit's, or not ported yet | writes the exclusion into `docs/port-scope.json`; `-Pin` pins it to the computed hash of one file, `-Ticket` marks a known gap that the port ticket removes (S0052) |
| `mark-partial.ps1 -Source <fms path> -Destination <path here> -Region "<part>"` (`-Full` undoes it); `record-port.ps1 ... -Region "<part>"` for a new row | a source was ported only in part (a seam) | sets `kind: partial` and `region` on the row, nothing else; a drift of that source then says that only part of the file is carried (S0052) |
| `record-port.ps1 ... -Refresh` | after carrying a newer version of a file | the row takes the current hashes of both files and gets `carriedOn`; it prints the row's `affected help:` as the reminder that the carry is not complete without it |
| `map-docs.ps1 -Destination <glob>.. -Docs <page>.. [-Add] [-Exclude <glob>..] [-Clear] [-DryRun]` | a row is written, or a help page is added | writes the row's `docs` field: the help pages that describe its behaviour (S0049); `record-port.ps1 -Docs` does it for one row |
| `decide-drift.ps1 -Source <fms path> -Note "<why>"` | a change is deliberately not carried | writes the decision next to the row, pinned to that source version |
| `report-local.ps1 [-Json] [-Strict]` | start of every release, and on demand | lists the ported files edited on this side, how each edit is classified, and the open carry-back requests |
| `classify-local.ps1 -Destination <path> -Class local-by-design\|carry-back -Note "<why>" [-Pack <pack>]` | an edit to a ported file is noticed | classifies it once, pinned to the content it was made about |
| `classify-local.ps1 -Resolve LDnnnn -State applied\|declined -Evidence "<answer>"` | FastMediaSorter answered a request | closes the request |
| `baseline-history.py` | once, 2026-11-14 | wrote `docs/port-history-baseline.jsonl` from the git history; refuses to run if the file exists |
| `baseline-from-history.ps1` | once, 2026-11-14 | seeded `destinationSha256` from a snapshot that matches its ledger row on the same day |
| `measure-fidelity.ps1 [-SummaryOnly] [-MaxKept N] [-Json] [-OutDir <dir>]` | on demand (read-only, between releases) | prints `kept` and `copied` line shares per ledger row and lists local-only `.kt`/`.xml` files outside the ledger (TOURST-0119) |
| `test-port-ledger.ps1 [-Section ledger\|local\|age\|docs\|scope]` | at release after editing these scripts | self-test on a throw-away tree; touches neither repository |

Paths are relative to their repository root, with forward slashes. The FastMediaSorter root is
found in the order of PORT-LEDGER rule 8: `-SourceRoot`, `$env:SZA_PORT_SOURCE_ROOT`, the registry entry `fms-a` of the portfolio registry (`repos.json` under `$env:SZA_PORTFOLIO_ROOT`, else the `.sza\portfolio` folder of the user profile), then the legacy `$env:TOURIST_FMS_ROOT`.

## Drift: what FastMediaSorter changed

A decision stops covering a file the moment FastMediaSorter changes it again: the next change is drift
until it is carried or decided too. An empty ledger is in step by definition. Exit codes of
`check-drift.ps1`: 0 nothing uncarried, 1 at least one `DRIFT`, `SOURCE GONE` or `NO DEST` row, 2 the
check could not run.

**Between releases, with a lag budget (S0044).** `check-drift.ps1 -MaxAgeDays N` fails only a row older than N days;
`tools/fast-check.ps1 -Area drift` runs it with the budget of `CLAUDE.md` section 2 rule 6 (7 days, `-LagBudgetDays`).
A row's age counts from the date the current version of its source appeared (`Get-SourceChangeDate` in `_ledger.ps1`):

- the date of the last FastMediaSorter commit that touched the file, when the file is clean in a git checkout;
- the file's last-write date, when it holds an edit that is not committed there, or the root is no git checkout;
- for a removed file, the date of the last commit that touched it.

A row inside the budget is listed with its age and the run ends `WITHIN BUDGET:` with exit 0. A row past the budget, a
row whose age cannot be found (never counted as young) and a `NO DEST` row (a fault of this ledger, not a lag behind
FastMediaSorter) end the run `PAST BUDGET:` with exit 1. Without `-MaxAgeDays` nothing changes: every uncarried row
fails and the last line stays `UNCARRIED:`, which `tools/release/preflight.ps1` reads. `-Json` adds `lagBudgetDays`,
`pastBudget` and, per uncarried row, `changedOn`, `ageDays` and `pastBudget`. A decision (`decide-drift.ps1`) ends the
lag of a row at once, and a carry (`record-port.ps1 -Refresh`) too; the budget is never a reason to wait.

## New source: what FastMediaSorter added (S0052)

A ledger lists what was ported, so a class FastMediaSorter adds to a kit package after the port has no row and no check could
see it. `docs/port-scope.json` closes that gap (`PORT-LEDGER` 0.1 rule 5): `include` is a list of globs over FastMediaSorter
paths (`*` and `?` stay inside a directory, `**/` is any number of directories, the first segment is literal and bounds the
walk of the source tree), `exclude` is a list of `{ glob, reason }` objects. A file an include glob matches that has no
ledger row and no exclusion is `NEW SOURCE`: `check-drift.ps1` lists it, counts it with the uncovered rows (exit 1 in the
release form, the lag budget in the between-releases form, counted from the date the file's current version appeared) and
prints how to answer it. A NEW SOURCE ends in one of two ways, never in silence:

- **port it** - `record-port.ps1 -Source <fms path> -Destination <path here>` after the file is in place;
- **exclude it** - `exclude-source.ps1 -Source <path or glob> -Reason "<why>"`. For one file add `-Pin`: the exclusion is pinned
  to the file's SHA-256 (computed, never typed) and covers that version only, so the next change to the file is `NEW SOURCE`
  again and the decision is made anew. A glob is a standing exclusion for a family that is not the kit's by design. `-Ticket
  Snnnn` marks the file as a known gap, to be ported by that ticket: the check lists it as `gap`, counts it, never fails on it,
  and the ticket removes the entry in the edit that ports the file.

The scope file carries its own `basis` (how the globs were derived) and `limits` (what it cannot see). Two limits matter: the
manifests and the help pages are not watched, and the value tables are watched per key, not by the scope (see Resources and
Values below); and a class with no kit word in its
name that sits in a directory the kit shares with the sorter is reached through the kit file that imports it, which then drifts. A file that matches no include glob is invisible here: when the kit takes a new
area, add its globs to `include` in the same edit. An exclusion that covers no file is printed as `unused` (never a failure),
and a product with no scope file prints `Scope: none` and says it cannot see a new file. `-Json` adds a `scope` block
(`files`, `newSource`, `excluded`, `gaps`, `gapSources`, `unusedExcludes`).

**Partial rows (seams).** A source of which only a part was ported (the torch out of `DeviceActionHandler`, the SOS routes out of
`PhoneWearListenerService`, one field of a settings payload) always had a row for the whole file. A row of kind `partial`
(`mark-partial.ps1`, or `record-port.ps1 -Region` for a new row) adds `kind` and `region`, the text that names the ported part;
when its source drifts the report prints `PARTIAL: only part of this file is carried here - <region>`, so the carrier reads the
change against that part first. `kind` never changes an exit code. On 2026-11-14 twenty rows were marked, each from what its
destination holds and from handoff section 5 (the seams and the Data Layer paragraphs); 29 rows whose destination is
under three quarters of the source were read by size only and are not marked - the carrier marks one when its source drifts.

**Resources (S0068).** The ledger and the scope are about files, so the kit's layouts, vector drawables and widget provider xml are
watched with the machinery of the Kotlin sources and no tool of their own: one row per file (`record-port.ps1`), `NEW SOURCE`
for a file of a kit name that has no row, `DRIFT` when FastMediaSorter changes one. Two decisions make a resource row:

- **Whole or partial.** A copy that equals its source once the port's own cleaning is set aside (comments dropped, the package and
  product names renamed) is a whole-file row. A copy that differs in structure or style is a `partial` row whose `region` begins
  with `adapted:` and names what differs by design (a `CommandFlowLayout` command row, a `SettingsCheckboxRow`, a title-glyph
  attribute not carried), so the carrier reads a drift against that part first. On 2026-11-14, 86 rows were written this way: 67
  whole and 19 partial, each partial one read against its source.
- **What is watched.** The scope's `include` names six kit words under every `res` directory of the phone and the watch
  (`app_v2/src/*/res/**/*stopwatch*` and the others); a resource with no kit word is watched through its row alone. The value
  tables of the phone and the watch (strings, dimens, colors) have no row: they are watched per key (Values, below). The manifests, own files that share a path with a sorter file (the launcher screen, the launcher mipmaps) and
  the help pages are not watched, and `limits` in `docs/port-scope.json` gives the reason of each: the help pages are authored
  and generated here, so FastMediaSorter's are a reference and never a source, and the row's `docs` field is the only link.

A new resource that a ported layout or class starts to use is part of that carry: the carrier ports it with `record-port.ps1`,
and the three known gaps (the counter's landscape layout, S0070, and the two glyphs of the watch back affordance, S0065) are
`gap` lines until their tickets remove them.

## Values: what FastMediaSorter changed inside a shared table (S0071)

A value table (`values/strings.xml`, `dimens.xml`, `themes.xml`, ..) is shared with the sorter's other screens and differs here
by design (own names, own wording, three locales), so a file row would say nothing. The watch works per key instead, and it is
this product's process beside `PORT-LEDGER`, not a row kind or a status of the contract: `check-drift.ps1` and the ledger are
unchanged.

- **Watched key.** A string, plurals, array, dimen, colour, style, integer, bool, fraction, attr or styleable that a ported file
  of the phone or the watch references (the destination of a ledger row: `R.<type>.<name>` in Kotlin, `@<type>/<name>` and
  `?attr/<name>` in xml) and that both default tables of the module define (`app_v2/src/main/res/values` and
  `phone/src/main/res/values`; `wear/src/main/res/values` on both sides). The references inside a watched source value are
  followed, so a dimen that only a watched style uses is watched too. The port's renaming is read back: `Widget.Tourist.Button`
  is `Widget.FastMediaSorter.Button` there. Not watched: ids (no value), the platform's own names, the qualified tables (night,
  sizes, `-v31`) and FastMediaSorter's translations - this product's ru and uk wording is its own, and a changed default value is
  the signal to read them. The one qualified table that is read is `values-night`, for the watched colours only: 17 dashboard
  colours were once carried without their night half, and the dark dashboard showed light text on light tiles (TOURST-0176).
- **Anchor.** `docs/port-values.jsonl`, one line per watched key: `module`, `key` (`<type>:<name>`, a style's dots written as
  underscores, the way R names it), `source` (the sorter's table that defines it), `sourceSha256` (SHA-256 of the normalised
  source element: comments and `tools:` attributes dropped, whitespace runs collapsed, so a reformatted table is no change and a
  changed word, placeholder, unit or item is), `anchoredOn`; optional `carriedOn` and a `decision` pinned to one value, as on a
  ledger row. Written by `record-values.ps1` only; the hash is computed, never typed.
- **Statuses** (`check-values.ps1`): in step, decided, `VALUE DRIFT` (the source value changed), `VALUE GONE` (the source no longer
  defines a key a ported file still uses), `NIGHT MISSING` (a watched colour has a value in FastMediaSorter's `values-night` and none in this product's), `UNANCHORED` (a
  ported file started to use a key nobody anchored), and `unused` (an
  anchor no ported file needs; informative). A changed string also prints `cited by help:`, the prose files of `docs/help/src`
  that name it as `{ui:..}` or `{wear:..}` (CLAUDE.md section 2 rule 7). The age of a drifted key is the age of its table's current
  version (`Get-SourceChangeDate`), a lower bound of the key's own, since a table changes for other keys too.
- **Answering a line.** Carry or check the new value, then `record-values.ps1 -Refresh -Key phone/string:foo`; or
  `record-values.ps1 -Decide -Key phone/string:foo -Note "<why>"`; for `UNANCHORED`, run `record-values.ps1` with no argument,
  which anchors every new key at its current value and prunes the unused anchors; for `NIGHT MISSING`, add the night value.
- **Cadence.** `tools/fast-check.ps1 -Area drift` runs `check-values.ps1 -MaxAgeDays 7` before `check-drift.ps1` and exits with the
  greater code: a drifted value past the budget or undated, a `NIGHT MISSING` colour or an `UNANCHORED` key (no age), fails the area like a file row.
  `tools/release/preflight.ps1` runs it with no budget (check `values`). The self-test is `test-port-ledger.ps1 -Section values`.

On 2026-11-14 the first anchor held 502 keys (phone: 243 strings, 81 dimens, 29 colours, 15 styles, 2 styleables, 1 integer;
watch: 127 strings, 4 colours). After the renaming, 483 of them equal this product's value; the 19 that differ are the app theme, the button and
toolbar styles this product names `Widget.Tourist`, `item_normal` (S0063), the two settings-row styleables, the watch offer message
written for the kit, and two dialog dimens with no recorded reason (S0072). The anchor is the sorter's value of that day: a
difference older than the anchor is not reported as drift.

## Documentation travels with the carry (S0049)

Carrying a behaviour change is complete only when the help and the strings that describe it are updated too, in every shipped
locale (en, ru, uk), in the same edit (`CLAUDE.md` section 2 rule 7). The ledger says which help that is:

- **The mapping.** A row's optional `docs` field is a list of the help pages that describe its behaviour (`PORT-LEDGER` 0.1
  rule 2): a page name (the `help` id of a page of `phone/src/main/assets/help/help-map.json`, for example `sos` or
  `stopwatch-settings`) or the repo-relative path of a help page file (under `phone/src/main/assets/help/` or `docs/help/src/`). `map-docs.ps1` writes it for a group of rows by destination glob
  (`*` matches any run of characters, `/` included); `record-port.ps1 -Docs` writes it for one. A row with no `docs` maps no
  page: infrastructure, a test, a seam. On 2026-11-14 193 of 378 rows were mapped (the kit's screens, their view models,
  domain and data classes, and the watch counterparts, to the phone page of the same behaviour).
- **The report.** Under every uncarried `DRIFT` or `SOURCE GONE` row `check-drift.ps1` prints `affected help: <page>
  (docs/help/src/<page>.json, N string(s)) - update the prose and the strings it names in en, ru, uk`; N counts the
  `{ui:string_name}` marks of the page's prose. A row with no mapping prints `none mapped` and says to check by hand whether the
  change reaches a help page, a string, the README or a listing sentence. `-Json` adds `affectedHelp` and `locales` per row.
  The exit code never depends on it.
- **The gate.** `tools/help/check-help.ps1` (`fast-check.ps1 -Area help`) reads the ledger's `docs` and fails an entry that is
  malformed, names no page of the map, or names a file that does not exist, and a page of the map that no row names (except
  the pages listed with a reason under `portedBehaviour.exemptPages` of `docs/help/help.config.json`; the list is empty since
  S0065, when the launcher page took a ported watch control).
- **A reference, not a source.** FastMediaSorter's own help page for the same behaviour may be read, read-only, for its
  decisions; its wording is never copied. A carry whose help needs no change says so in the ticket audit (the pages read, no
  change), never silence.

README and listing sentences (`docs/play/PLAY_LISTING.md`, `README.md`, the site) have no machine link to a row; a carry that
changes what the product claims updates them through `feature-to-site`.

## Local divergence: what was changed here

A row written since S0045 carries `destinationSha256`. Rows written before it do not, and the history of git
cannot give them the hash of the actual port, so `report-local.ps1` compares each row with the best baseline
it has and says which one it used:

- **`LOCAL EDIT`** - the row has `destinationSha256` (from `record-port.ps1`, or seeded from a committed snapshot taken
  on the same day as the row's port or carry, whose ledger row matched) and the file no longer hashes to it.
- **`EDITED SINCE SNAPSHOT`** - the row has no port hash, but `docs/port-history-baseline.jsonl` holds the closest
  committed snapshot of the destination and that snapshot was taken after the row's port or carry. The snapshot is
  an import or a later commit, not the port: an edit made before it is invisible, and the line says so.
- **Not listed** - no baseline (no snapshot, or one that is not after the anchor, or an uncommitted carry). The
  report counts these as `unknown`. They are never claimed in step: on 2026-11-14 that was 20 of 378 rows.

A line-ending-only difference is never an edit: git holds LF while a Windows working copy may hold CRLF, so a file
matches a recorded hash when its bytes, or its bytes with CRLF folded to LF, hash to it (binary files are not folded).

Every edit is classified once, in `docs/local-divergence.jsonl`, as:

- `local-by-design` - the edit stays here; the note is the reason;
- `carry-back` - FastMediaSorter should get it. A request pack must exist first, in the S0028 form: the exact change,
  the files, the tests and the reason, at `PLAN/<ticket>/requests/fms-<topic>.md`. The owner delivers the pack to
  FastMediaSorter's own session; nothing is ever applied to FastMediaSorter from here.

A classification is pinned to the hash of the content it was made about, computed by the tool and never typed. When
the file changes again the edit is `UNCLASSIFIED` until it is classified anew; the earlier record stays as history. A
carry-back request is `open` until FastMediaSorter answers. `-Resolve` needs FastMediaSorter's answer as evidence and
refuses text that names neither a FastMediaSorter ticket (`S4560`) nor a commit; a `record-port.ps1 -Refresh` never closes
a request. A record of a destination with no ledger row is a seam record; it is how an edit to a file that adapts
ported behaviour enters the report.

A request pack is recorded at the path its ticket lived at. When the ticket is archived and its folder moves into the
spec archive directory (`paths.specArchiveDir` of `.sza-profile.json`, here `PLAN/DONE`), the pack travels with it and
the report resolves it there, naming the path it was found at (S0088).

`report-local.ps1` exits 0 for a reading and 2 when a file is malformed; `-Strict` exits 1 while an edit is
`UNCLASSIFIED`. The count of open requests is part of its output (`openRequests` in `-Json`) and is reported, never
blocking.

## Build order

A new kit capability is built in FastMediaSorter first and ported here afterwards through the ledger; the two
tickets name each other. This is written in `CLAUDE.md` section 2, with the carry-back rule.

## Fidelity measurement (TOURST-0119)

`measure-fidelity.ps1` normalizes each ledger row's FastMediaSorter source and Tourist destination (renaming
packages and product names, trimming lines, dropping blanks, imports, package declarations and comments) and
computes two multiset line shares: `kept` (how much of the source survives in the destination) and `copied`
(how much of the destination comes from the source). It also lists `.kt` and `.xml` files under `phone/src`,
`wear/src` and `watchface/src` that have no ledger row (excluding `/res/values*`, which are watched per key).

The script is read-only by default, runs under 5 seconds (see `.claude/rules/verification.md` for measured wall
times), and accepts `-SummaryOnly`, `-MaxKept <0..1>`, `-Json`, and `-OutDir <dir>` (to export
`ledger-similarity.json` and `local-only-files.json`).

Run every script as `pwsh -NoProfile -File tools/port-ledger/<script>.ps1 ..` from the repository root
(`baseline-history.py` as `python -I`). Between releases, parse an edited script with
`pwsh -NoProfile -File tools/fast-check.ps1 -Area scripts -Path <script.ps1>`; `test-port-ledger.ps1 -Section local` and
`-Section age` run in about a second each, the whole self-test is release tier.
