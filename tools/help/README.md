# Help tools (S0014, `CONTEXT-HELP`)

Run from the repository root with `pwsh -NoProfile -File tools/help/<script>.ps1`. Exit codes follow
`CHECK-VERDICT` section 2; each script ends with one verdict line.

| Script | What it does |
| --- | --- |
| `check-help.ps1` | **The gate** (rule 19, rung 1 and the static half of rung 2): surfaces from the manifest, the dialog classes and the dialog call sites against `help-map.json`; the pages per shipped locale, their anatomy, links, request-free rule, house style, promises; per-surface capture freshness (plus `CONTEXT-HELP` 0.8 hash-bound carry-forward and legacy v1 support); the viewer's no-script, no-network settings; the port ledger's mapping to help (S0049: every `docs` entry of `docs/port-ledger.jsonl` names a page of the map or an existing file, and every page of the map is named by a row, except the pages exempted with a reason under `portedBehaviour.exemptPages` of `docs/help/help.config.json`; `-Ledger <path>` tries the gate on a copy); `docs/help/baseline.json` (accepted debt, may only fall). |
| `build-help.ps1` | Renders `<locale>/<help>.html` and `index.html` from the map, `docs/help/src/*.json`, the UI's own `strings.xml` and the capture records. Exit 1 when a source is inconsistent. |
| `capture-help.ps1 [-Serial emulator-NNNN] [-OnlyStale] [-PlanOnly]` | Drives an emulator over adb: per-app language, night mode, pinned status bar, the screen reached by intent and taps, element bounds from the UI dump, screenshots to JPEG. Writes `img/` and `docs/help/shots/` with `freshnessVersion: 2` per-surface hashes. `-OnlyStale` skips slices already fresh; `-PlanOnly` prints the plan offline without adb. Emulator only; puts the language, theme and status bar back. |
| `carry-help-shots.ps1 -TargetVersion <v> -Reason <text> [-BaseCommit <ref>]` | Records hash-bound `CONTEXT-HELP` 0.8 `carryForward` attestations on unchanged `(locale, page)` capture records while preserving the original capture version, date, and bounds; refuses sentinel versions, missing captures, or changed surface inputs. |
| `walk-help.ps1 [-Serial emulator-NNNN] [-BaseRef <ref>] [-IncludeWorkingTree] [-PlanOnly]` | Live help walk (`CONTEXT-HELP` rung 3): with `-BaseRef`, re-walks only `(locale, surface)` slices whose layouts, UI sources, strings, or help prose changed since the last valid walk and carries unchanged rows forward with the diff reason. |
| `test-help-freshness.ps1` | Offline self-test (`<= 5 s`) covering per-surface closure, single-surface/single-locale isolation, `carryForward` attestation/invalidation, `-PlanOnly` scoping, and Wear round target guards. |

**The watch (S0061, `CONTEXT-HELP` 0.4 items L and M).** A screen of the Wear OS app is a surface, but the watch shows no
help page, carries no button and answers no key. Its rows live in the same `help-map.json`, marked `"app": "wear"`: `inherit`
from the phone surface of the same program (anchor = the `e-watch` entry of that page, `nameRes` = the watch string that
entry must carry) or `none` for a confirmation. `host` is the fully qualified composable of the wear module
(`Class#member` for a confirmation dialog), `route` the value declared in `WearRoutes`. A page entry that names watch
screens is an element with `"on": "watch", "shot": false` and no view, so it has no marker on the phone screenshot and
carries the "On the watch" label. In prose a watch name is written `{wear:string_name}` and expands from the watch's own
`strings.xml`, as `{ui:..}` does from the phone's. `check-help.ps1` enumerates the watch surfaces from the wear source (every
`WearRoutes` constant, every public composable of `ui/apps` ending in `Screen`, `Sheet`, `Page`, `Overlay` or `Dialog`,
every `StandardWearAlertDialog` call site), fails on a surface without a row, a row without a surface, a form other than
`inherit` or `none`, and on a page entry that does not carry the watch string of its row in every shipped locale.

After a screen change, inspect the changed sources and run `pwsh -NoProfile -File tools/fast-check.ps1 -Area help`.
The existing capture and baseline findings are tracked with S0014. Per-surface freshness inputs live under `freshness`
in `docs/help/help.config.json` (`TOURST-0172`): at release, install the debug build on the emulator, inspect stale
slices with `capture-help.ps1 -OnlyStale -PlanOnly`, run `capture-help.ps1 -Serial <emu> -OnlyStale` for changed
surfaces (and `carry-help-shots.ps1` for unchanged slices if needed), then run `build-help.ps1` and `check-help.ps1`
and rebuild the app with the pages.

`phone/src/main/assets/help/sza-kit.css` and `help.css` are copies of the catalog's reference files
(`product-web-pages/reference/sza-kit.css` and `in-app-help/reference/help.css`, `help.css` re-read 2026-11-23); they make
no request and are refreshed from the catalog, never edited here. What this product's pages draw beyond the catalog anatomy
is styled by its own layer `tourist-help.css`, linked after them (TOURST-0097).

**The product's picture and the glyphs (`CONTEXT-HELP` 0.6 items Q and R, TOURST-0097).** Every page and the index carry
`tourist-mark.svg` - the `help.head` rendition of `PRODUCT-IDENTITY`, written by `tools/identity/build-identity.ps1` - before
the title and as the favicon. An element of `help-map.json` whose control draws an `ICON-SET` glyph names its vocabulary id in
`"glyph"`, and its entry shows that drawing before the name, inline in the text colour, read from the vendored catalog copy in
`assets/identity/glyphs/` (a new id is vendored and pinned by `build-identity.ps1` first). The gate fails a page without the
picture or the favicon, an entry without its glyph, and an entry with a glyph its row does not name.
