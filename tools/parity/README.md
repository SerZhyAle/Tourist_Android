# Kit parity map and its check

CLAUDE.md section 2 rule 3 and the owner's ordered state of 2026-11-13: this product has the whole functionality of the
corresponding FastMediaSorter sub-program, on phone and watch. The port ledger (`tools/port-ledger/`) records what was
ported; it cannot see a feature FastMediaSorter ships that nobody ported. This folder answers that question one level up,
per feature record of FastMediaSorter's inventory `docs/ALL_FEATURES.jsonl` (read-only from here).

| File | What it is |
| --- | --- |
| `docs/kit-parity.jsonl` | the map: one row per active inventory record inside the kit scope, with its Tourist state - `present` (the surface files and the tests that prove it), `absent-by-design` (a group of the scope file) or `gap` (the port ticket that closes it). Rows are written by `record-parity.ps1`, never by hand. |
| `docs/kit-parity-scope.json` | which records need a row: `areas` (every active record of the area), `includeText` (a regex over id, name and description for the other areas), `includeIds` (found by a human pass), and `groups` - the reason and its basis for every `absent-by-design` row. |
| `check-parity.ps1` | the read-only check; its last line is the verdict. |
| `record-parity.ps1` | writes or replaces one row after the same validation the check applies. |
| `test-parity.ps1` | self-test on a throw-away tree (release tier, child processes). |
| `_parity.ps1` | shared code, dot-sourced. |
| `capture-visual-parity.ps1` | captures side-by-side PNG screenshots of FMS_A vs Tourist on leased phone and watch emulators and writes `index.html` under `temp/visual-parity/` (TOURST-0119). |
| `visual-parity-screens.json` | screen matrix (24 phone and watch screens) for `capture-visual-parity.ps1`. |

```powershell
pwsh -NoProfile -File tools/fast-check.ps1 -Area parity      # between releases, about 1 second
pwsh -NoProfile -File tools/parity/check-parity.ps1 -FailOnGap  # the release form: an open gap row fails too
```

Exit codes (the convention of the port-ledger scripts): 0 every in-scope record has a sound row (open gaps are counted,
not failed); 1 a record with no row - new FastMediaSorter functionality - or an unsound row; 2 the check could not run
(no FastMediaSorter root, no inventory, a malformed scope, map or inventory). The FastMediaSorter root is found as the
port ledger finds it: `-SourceRoot`, `$env:SZA_PORT_SOURCE_ROOT`, the portfolio registry entry `fms-a`, then the legacy `$env:TOURIST_FMS_ROOT`.

## Resolving a `NEW` line

A `NEW <id>` line is a feature record that appeared in the inventory inside the scope. A session reads the record, then
writes one row:

```powershell
# the behaviour exists here: name the files and the tests
pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id <id> -State present -Surface <file>,<file> -Proof <test>
# the behaviour is deliberately not in the kit: name a group of the scope file (add a group there first if none fits)
pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id <id> -State absent-by-design -Group <key>
# the behaviour is missing: a port ticket, never a rewrite (CLAUDE.md section 2 rule 1)
pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id <id> -State gap -Ticket S0123
```

A `gap` row needs a ticket that exists in the journal; the ticket and the row name each other (the ticket cites the
record id, the row carries the ticket id). A row can carry `-Variant store=gap,noLegal=present` where the two
distribution variants differ; a gap variant makes the row a gap. A decision about an `absent-by-design` group is the
owner's: the basis written in the scope file (`handoff-non-goal`, `handoff-source-map`, `owner-decision`,
`recorded-decision`, `agent-decision`, `keyword-noise`) says on what ground, and a row with an `agent-decision` basis is
the first to confirm or turn into a gap.

## An open gap at the release (S0053)

The release form (`-FailOnGap`, wired into `tools/release/check-family-gate.ps1` as the gate `family-parity`) fails on
every open `gap` row. The one way past it other than closing the ticket is the owner's acceptance, written on the row:

```powershell
pwsh -NoProfile -File tools/parity/record-parity.ps1 -Id <id> -State gap -Ticket S0123 `
    -AcceptGap -Evidence "PLAN/S0123_..md section 3.3, owner 2026-11-20" -Reason "ships without it because .."
```

The row then carries `exception { acceptedOn, by: owner, evidence, note }`. The exception has no end date (S0086, the
catalog's no-deadlines rule of 2026-11-16): it stands until the ticket closes the gap, and the release form lists the row
as `ACCEPTED` and does not count it. Only the owner accepts a gap: run the command on the owner's word, with
`-Evidence` naming where that word is written (a ticket section, or the owner's message with its date), never invented;
a row whose exception is not `by: owner`, lacks any field, or sits on a row that is not a gap is `INVALID`. The
between-releases form never reads it: it only counts the gaps.

## What this is not

It is not the family register of the catalog contract `FUNCTION-PARITY`: that contract says a product's detailed map
stays in the product and agrees with its column of the register, and this map is that detailed map. Whether this product
joins the register is an open owner input of S0050 section 3.3. The map does not replace the drift check: a changed file
of an already ported feature is `tools/port-ledger/check-drift.ps1`'s question, and a new FastMediaSorter source file is
S0052's.

## Visual parity captures (TOURST-0119)

`capture-visual-parity.ps1` captures paired screenshots of FastMediaSorter (`FMS_A`, original) and Tourist (copy)
across phone (`portrait`, `landscape`) and Wear OS (`round`) form factors in `light` and `dark` themes, writing
PNGs, `manifest.json` and a filterable side-by-side `index.html` into `temp/visual-parity/`:

```powershell
pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -List
pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -CheckApks
pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -RenderOnly -OutDir temp/visual-parity
pwsh -NoProfile -File tools/parity/capture-visual-parity.ps1 -PhoneSerial emulator-5554 -WearSerial emulator-5556
```

- **FMS_A stays read-only:** the script discovers the newest debug APK on disk under FMS_A's build outputs
  (preferring matching emulator ABI when splits exist) or `DOWNLOADS/FastMediaSorter_*_debug.apk`, and never
  builds FMS_A from this repository. Explicit `-Fms*Apk` / `-Tourist*Apk` parameters override discovery.
- **Device lease and cleanup:** live emulator runs accept only `emulator-NNNN` serials, claim `avd:<name>` via
  `device-lease.ps1` before touching each target, restore night mode, rotation, locale and System UI Demo state in
  `finally`, and release the claimed leases.
- **Tier:** `-List`, `-CheckApks` and `-RenderOnly` run in under 1 s; a full live emulator capture is a release /
  device run.
