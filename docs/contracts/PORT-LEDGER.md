# PORT-LEDGER - pointer

| Field | Value |
| --- | --- |
| **Id** | `PORT-LEDGER` 0.1, draft; and `HARNESS-PROFILE` 0.17 rule 13 (the `extraction` block) - registry, read 2026-11-14 (S0046) |
| **Home** | shared contracts catalog, `port-ledger/` (the block in `rule-adoption/`) |
| **Owner** | shared |
| **Role here** | consumer - a product derived from FastMediaSorter Android by copying; FastMediaSorter Android is the source and reads and writes nothing of this repository |

Origin: filed by this repository as `rule-adoption/PROPOSAL-2026-11-13-port-ledger-format` (tickets S0045, S0046,
S0052), accepted with corrections and folded into one contract on 2026-11-13. The process around an extraction (build
order, lag budget, carry-back, release gate) is not in the contract; it is `CLAUDE.md` section 2, and the request to
move it into the canon is `PLAN/S0046_kit-behaviour-contract-proposal/requests/canon-extraction-parity.md` (delivery is
the owner's; undecided).

What this repository owes, rule by rule, with its state read on 2026-11-14 (code and ledger read, the drift check run
- `tools/fast-check.ps1 -Area drift`, exit 0, one uncarried row inside the budget and no `NEW SOURCE`; no conformance case of
the contract exists to run). Rules 2, 4, 5 and 6 were read again after S0052:

| Rule | What the contract asks | State here |
| --- | --- | --- |
| 1 | one UTF-8 JSON Lines file, relative forward-slash paths | held: `docs/port-ledger.jsonl`, 490 lines (read 2026-11-14, after S0068) |
| 2 | required fields; optional `carriedOn`, `decision`, `destinationSha256`, `kind`, `region`, `docs`; unknown fields survive | held: all rows carry the four required fields; `destinationSha256` on 130 rows, `decision` on 25, `docs` on 257 (S0049, read 2026-11-14 after S0068: a list of help page names, the `help` ids of `help-map.json`, or repo-relative file paths; read by `check-drift.ps1`, which prints `affected help:` per uncarried row, and by `tools/help/check-help.ps1`), `kind: partial` with a `region` on 42 rows (S0052, read by `check-drift.ps1`, which refuses a partial row with no region and a region on a full row); the writer keeps every optional and unknown field (S0045) |
| 3 | a decision covers exactly one source hash | held: `tools/port-ledger/decide-drift.ps1` pins it |
| 4 | statuses `OK`, `DECIDED`, `DRIFT`, `SOURCE GONE`, `NO DEST`, `LOCAL EDIT` | held: `NEW SOURCE` since S0052 (rule 5), counted with the uncovered rows in the exit code and in the lag budget of the between-releases form; `LOCAL EDIT` is informative and never fails (S0045) |
| 5 | an optional scope file closes the blind spot of a ledger that lists only what was ported | held since S0052: `docs/port-scope.json` (57 include globs, 50 exclusions, each with a reason - 12 pinned to a file hash, 3 known gaps; the scope is 437 files of the source tree, read 2026-11-14 after S0068), found by its place beside the ledger because the profile declares no `extraction` block (rule 12). Extensions beyond the contract text, all optional on an exclusion and skipped by a reader that does not know them: `sourceSha256` + `decidedOn` (a decision pinned to one file version, written by `exclude-source.ps1 -Pin`) and `ticket` (a known gap, counted and never failed). The rule speaks of source files, not of Kotlin, so since S0068 the scope also holds the kit's layouts, drawables and widget xml (kit-word globs under `res`, a row for every resource that has a same-path counterpart; no extension of the contract). The file records its own `limits`: the manifests and the help pages are not watched, and the value tables of the phone and the watch are not files of the scope. Since S0071 they are watched per key by a process of this product beside the contract (`docs/port-values.jsonl`, `tools/port-ledger/check-values.ps1`): no row kind, no status and no exit code of the contract's check changes, so nothing is owed to the catalog; a proposal is written only if a second derived product needs the same watch |
| 6 | a `partial` row names the destination and the part | held since S0052: `kind: partial` and `region` are read, validated and reported (`PARTIAL: only part of this file is carried here`); 20 seam rows were marked by S0052 (`tools/port-ledger/mark-partial.ps1`) and 19 resource rows by S0068 (`region` begins `adapted:`), 42 partial rows in all; 29 Kotlin rows whose destination is under three quarters of the source were read by size only and are not marked |
| 7 | the check never writes to the source; exit 0, 1, 2 | held: `check-drift.ps1` reads the FastMediaSorter tree only |
| 8 | source root: argument, `SZA_PORT_SOURCE_ROOT`, registry path of `extraction.sourceProject` | **partial**: the argument and `TOURIST_FMS_ROOT` (which the rule keeps accepted until the next release) work; `SZA_PORT_SOURCE_ROOT` and the registry lookup are not read |
| 9 | read the ledger at the start of every release; every uncovered row ends carried or decided | held: `tools/release/preflight.ps1` runs `check-drift.ps1` with no budget; between releases `fast-check.ps1 -Area drift` is the cadence of `CLAUDE.md` section 2 rule 6 (process, not contract) |
| 10 | a defect found in ported behaviour is reported to the source's owner; the derived repository never edits the source | held: carry-back request packs under `PLAN/<ticket>/requests/`, classified in `docs/local-divergence.jsonl` (S0045), delivered by the owner |
| 11 | the source's release preflight lists the derived products' uncarried rows | the source's side, owed by FastMediaSorter Android; nothing is owed here |
| 12 | the `extraction` block of `HARNESS-PROFILE` | **open**: `.sza-profile.json` declares no `extraction` block and no local tool reads one. S0052 built the scope file the block would name and did not declare the block: the installed harness has no `extraction` key and its profile reader throws on an unknown dotted path, so a block would be a key nothing reads; the tools carry the absence default instead (the ledger `docs/port-ledger.jsonl`, the scope file beside it, `P:\ANDROID\FastMediaSorter_mob_v2`). The block is declared when the harness reads it |
| 13 | conformance cases from one reference implementation | none exists; the 27 cases of `tools/port-ledger/test-port-ledger.ps1 -Section local` are this product's own and are not the contract's |

Nothing here restates the contract's text. A fact about the ledger that the catalog does not yet hold (the check's
scheduling, the lag budget, the carry-back classification) lives in `CLAUDE.md` section 2 and `tools/port-ledger/README.md`
and is not claimed as a contract.
