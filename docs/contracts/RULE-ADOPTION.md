# Rule adoption family - pointer

| Field | Value |
| --- | --- |
| **Ids** | `REPO-STAMP` 0.13, `HARNESS-PROFILE` 0.17, `REPO-LAYOUT` 0.11, `RULE-DELIVERY` 0.12 (registry; the first, third and fourth read 2026-10-25, S0011, the profile read through 0.17 on 2026-11-14, S0047) |
| **Home** | shared contracts catalog, `rule-adoption/` |
| **Owner** | sza-unified-rules |
| **Role here** | adopter |

What this repository owes:

- `REPO-STAMP`: `.sza-canon.json` at the root, values looked up from the live tree, digest recomputed, never
  moved by hand. Both `canon.adoptedOn` and `canon.reconciledOn` stay present and parseable, so the age of the
  stamp is never unknown (section 2 rule 4). The optional `schemaVersion` (0.13, absent means wire 1.0) arrived with
  the re-sync of 2026-11-14 (S0047), written by that adoption run and not moved since.
- `HARNESS-PROFILE`: `.sza-profile.json` at the root, `version` `"1"` (wire 1.0); harness scripts run from the
  plugin through `tools/harness.ps1`, never copied or edited. Ledger shape `none` keeps no dev-log (section 3
  rule 2), so `paths.changelog` is not declared here. 0.14 to 0.17 read 2026-11-14 (S0047), every addition optional
  and the wire unchanged: the per-instance runner fields and `portfolio` (rules 8 to 10) and `runner.effortByModel`
  (rule 12) are the portfolio's and this profile keeps the shipped defaults; `commands.compileCheck` (rule 11) is not
  declared, so an unattended pass here records "no compile command"; the `extraction` block (rule 13) is owed with the
  scope file of S0052 (`PORT-LEDGER.md`, rule 12 there).
- `REPO-LAYOUT`: the names tools address - `PLAN/`, `temp/`, `docs/contracts/`; the `Sxxxx` ticket scheme and the
  three release package files are named in `CLAUDE.md`, which is what rule 3's exceptions need.
- `RULE-DELIVERY`: the canon arrives as the `sza` plugin; staleness is judged by the compliance gate from the
  digest, aged from `canon.reconciledOn`. Re-synced 2026-11-14 (S0047) from canon 2026.10.17.1 to 2026.11.13.8: the
  changed rule docs were read, the stamp's version, digest and `reconciledOn` were written by that run, and the gate
  no longer warns of a stale digest. The canon repository's per-project record is written through the canon
  session's own route, not from here.
