# Contract pointers

One pointer per shared contract this product produces, consumes or adopts: id, version, home, role, and what
this repository owes to stay conformant. The contract text lives only in the shared contracts catalog, which
`CLAUDE.md` locates; nothing here restates it. Cite a contract by id and section, never by link or path.
Versions were read from the catalog registry on 2026-10-02, for the rule-adoption family again on 2026-10-25
(S0011), for the whole table on 2026-10-26 (S0016, the 2026-10-17 proposal consolidation) and again on 2026-11-14
(S0047): every contract that moved since its pointer was read from the pointer's version to the registry's, and the
`Read` column dates each pointer so the next gap is visible. On 2026-11-17 the seven contract versions the release gate
found behind were read the same way; five moved to the registry's version and two stay behind under a version exception below. Re-read the registry, not this table, before work at
a boundary. The five unified UI contracts (`UI-SIZING`, `BUTTONS`, `BOOLEAN-OPTION`, `COLLAPSIBLE-GROUP`,
`SETTINGS-NAVIGATION`) apply to this product and are migrated under ticket S0015 (plan in
`PLAN/S0015_unified-ui-contracts/migration-plan.md`, no end dates: each milestone stands until it is
closed); the
pointer is [UNIFIED-UI.md](UNIFIED-UI.md), with scope and evidence limits recorded explicitly.

**Contracts owned here: none.** The kit's behaviour is written in no catalog contract (handoff section 6a item
3; decision of S0046, 2026-11-14, in `CLAUDE.md` section 2 item 3), so the port ledger is the whole guarantee for the
SOS signal, the dashboard, its tiles and the stopwatch: they touch no second product. Two catalog contracts bind the
kit's edges - `INPUT-PARITY` 0.7 section 3.3 (the water flashlight as a touch-locked screen) and `PORT-LEDGER` 0.1
(the ledger itself) - both accepted on this product's proposals of 2026-11-13. If a behaviour must be shared with a
third product - the SOS signal or its Data Layer messages, for example - it is written in the catalog first, and a
pointer appears here.

**No pointer, on purpose.** `FUNCTION-PARITY` 0.1 (the register of the FastMediaSorter family, since 2026-11-13) has
no pointer and no registry row for this product: a derived product joins by adding its column, which is the owner's
act and rides on S0050 and S0051, not a reading of this table.

| Pointer | Contract | Version | Read | Role | State |
| --- | --- | --- | --- | --- | --- |
| [GOOGLE-PLAY.md](GOOGLE-PLAY.md) | `GOOGLE-PLAY` | 0.1 | 2026-11-15 | producer (P), two console apps | all 27 rules read (S0079); the row is `partial 0.1`: rung 1 is `docs/play/PLAY_RELEASE_RECORD.md`, rung 2 the pre-flight's `play-*` rows (`tools/release/check-play-upload.ps1`), rung 3 the console record and `read-play-public.ps1`; nothing uploaded, so no rung has evidence on a real bundle yet - dated exceptions in the registry; S0027, S0054, S0064, S0080 |
| [PACKAGE-VERSIONING.md](PACKAGE-VERSIONING.md) | `PACKAGE-VERSIONING` | 0.9 | 2026-11-17 | consumer (Android profile) | families registered in 0.6 and the bands of `VersionStamp.kt` equal the table; read at 0.8 (S0078); 0.9 (the offset family, three FastMediaSorter rows, the edition label of rule 2) read 2026-11-17, nothing owed: no Tourist family lacks a band and no variant appends a label; the suite run and the built-artifact read-back are RELEASE items; S0010, S0054 |
| [INPUT-PARITY.md](INPUT-PARITY.md) | `INPUT-PARITY` | 0.8 | 2026-11-17 | adopter | declared; S0004 onward; 0.4 read 2026-10-26 (S0016); 0.5 and 0.6 read 2026-11-14 (S0047), nothing owed; section 3.3 (touch-locked screen) read 2026-11-14 (S0046): the watch gate meets it, the phone's exit is held since S0058 and the Play listing wording since S0059 (2026-11-15); 0.8 read 2026-11-17, nothing owed: item M is `INPUT-CHORD`, not adopted, and by item N `search` is not applicable, no screen having a search field |
| [PORT-LEDGER.md](PORT-LEDGER.md) | `PORT-LEDGER`, `HARNESS-PROFILE` rule 13 | 0.1 / 0.17 | 2026-11-14 | consumer | read 2026-11-14 (S0046): rules 1-4, 6, 7, 9, 10 held; gaps recorded: no scope file and no `NEW SOURCE` (rule 5, S0052), `SZA_PORT_SOURCE_ROOT` not read (rule 8), no `extraction` block (rule 12); no conformance case exists (rule 13) |
| [ICONOGRAPHY.md](ICONOGRAPHY.md) | `ICON-SET`, `ICON-RENDER` | 0.41 / 0.26 | 2026-11-17 | consumer | usage record accepted in 0.37; 0.41 names DeviceInfo Android's meanings, none drawn here; `ICON-RENDER` 0.26 (section 28: a toolbar's text action and a state mark are not counted in a sibling set) read 2026-11-17, nothing owed; section 25 (sibling sets) not walked against this product, the row `partial 0.25` (S0078); S0015 |
| [DIAGNOSTIC-REPORT.md](DIAGNOSTIC-REPORT.md) | `DIAGNOSTIC-REPORT` | 0.15 | 2026-11-14 | producer | explicit allowlisted ZIP export from About; 0.15 owes nothing; S0015 |
| [INSTALL-TRUST.md](INSTALL-TRUST.md) | `INSTALL-TRUST` | 1.2 | 2026-11-15 | adopter, conditional | the row is `partial 1.2` (S0078): the page rides the release that opens the ordered sideload channel; no package distributed yet; S0054 |
| [RULE-ADOPTION.md](RULE-ADOPTION.md) | `REPO-STAMP`, `HARNESS-PROFILE`, `REPO-LAYOUT`, `RULE-DELIVERY` | 0.13 / 0.17 / 0.11 / 0.12 | 2026-11-14 | adopter | adopted in S0001, re-read 2026-10-25 (S0011); profile 0.14 to 0.17 read and the canon re-sync done 2026-11-14 (S0047) |
| [PRODUCT-WEB-PAGES.md](PRODUCT-WEB-PAGES.md) | `PAGE-CONTENT`, `PAGE-STYLE`, `SITE-FAMILY-MAP` | 1.5 / 3.12 / 1.13 | 2026-11-17 | adopter | privacy pages hosted; landing, guide and support rendered in en, ru, uk by `tools/site/` and live since 2026-11-14 (commit `ce78efe`); rows normalised 2026-11-15 (S0078); read 2026-11-17: `PAGE-STYLE` 3.11 and 3.12 held, 3.13 not met; `SITE-FAMILY-MAP` 1.13, 1.15 (the hub entered this product's row) and 1.17 owe nothing, 1.14 and 1.16 not met - both under a version exception below; S0028 |
| [CONTEXT-HELP.md](CONTEXT-HELP.md) | `CONTEXT-HELP` | 0.5 | 2026-11-17 | consumer | F1 and a `?` button on the phone screens, bundled pages in EN, RU and UK, the help map and its gate (S0014); the focused help button (0.3, S0060) and the watch screens as inherited surfaces named on the companion pages (0.4, S0061) are closed in code; the row moved to `0.4` on 2026-11-15 (S0078); 0.5 item P (a page anchor for a surface with a `pages` row) read 2026-11-17, nothing owed: the map holds no `pages` row |
| [TEST-LAB.md](TEST-LAB.md) | `TEST-LAB` | 0.1 | 2026-11-14 | reporter | report filed 2026-10-23 (S0017), proposed; the version is unchanged in the catalog |
| [DOCUMENTATION-QUALITY.md](DOCUMENTATION-QUALITY.md) | `DOC-INTERNAL-QUALITY`, `DOC-EXTERNAL-QUALITY` | 0.13 / 0.14 | 2026-11-14 | consumer; internal corpus, and the site guide since S0026 | internal: rules 1-3, 5, 6 held by `tools/docs/check-docs.ps1` since S0029 (2026-10-29), rule 4 by the help gate, rule 7 in fact; 0.12 and 0.13 read 2026-11-14, nothing owed. External (the guide and support pages of the site, 2026-11-14): rules 2, 5 and 7 held by `tools/site/check-site.ps1`, rule 3 structurally, rule 4 against the app's own strings, rules 1 and 6 in part - see the pointer |

Unified component/navigation contracts: [UNIFIED-UI.md](UNIFIED-UI.md).

## Version exceptions

The release gate `tools/release/check-contract-versions.ps1` (S0053) fails when a pointer above names an older version
than the catalog registry. A pointer that is knowingly behind is covered by a row here, pinned to the catalog version
it was written against; when the catalog moves again, the row covers nothing. An exception has no end date and no
renewal (the catalog's no-deadlines rule, 2026-11-16; S0084): the `Until` column and its date comparison are gone,
and no release of this product is blocked because a date passed. Two pointers are behind today, both read on
2026-11-17 and each with its row: `PAGE-STYLE` at 3.12 and `SITE-FAMILY-MAP` at 1.13.

| Contract | Catalog version decided against | Reason |
| --- | --- | --- |
| `PAGE-STYLE` | 3.13 | 3.11 and 3.12 are held, so the pointer names 3.12. Unmet: the 3.13 kit revision (the Cyrillic font pair Manrope and Golos Text, kit `8d49a8f0..`) - `site/assets/sza-kit.css` and `phone/src/main/assets/help/sza-kit.css` are still the 3.12 file `d7eee0bc..`, and the pages link no web font at all (since S0026 `tools/site/check-site.ps1` refuses a third-party font origin), so the section 11 item that the pair is loaded and draws the Cyrillic of the ru and uk pages is not met. Follow-up: re-vendor the 3.13 kit byte for byte with `site/assets/PROVENANCE.txt`, and an owner decision on the fonts - self-host the pair or keep the system fonts as a recorded variant. |
| `SITE-FAMILY-MAP` | 1.17 | 1.13, 1.15 and 1.17 owe nothing, so the pointer names 1.13. Unmet: rule 1 for the rows added in 1.14 (DeviceInfo) and 1.16 (FastMediaSorter for Web) - the landing footer grid is rendered from the `family` list of `tools/site/deck.json`, which still holds the nine rows of 1.12. Follow-up: add both rows to the deck with their Type label in en, ru and uk, re-render with `tools/site/build-site.ps1` and pass `tools/site/check-site.ps1`. |
