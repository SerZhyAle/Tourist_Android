# Tourist family look record

Recorded 2026-11-14 for S0048. It answers one question: where does Tourist look like FastMediaSorter (and, where it
has the same surface, StreamsPlayer), where does it differ on purpose, and where does it differ with nothing on record.
Contract text is referenced by id and section and is never restated; the product choices are in
[UNIFIED_UI.md](UNIFIED_UI.md); the acceptance of the unified UI contracts stays in S0015 and is not duplicated here.

**What this record proves and what it does not.** Every row below comes from static inspection of source and resources
on 2026-11-14, nothing built and nothing run. A row says what the files show, not what a screen paints: rendered
captures are the release's (section 9). A status that the files cannot settle is `open - capture`.

## 1. What the family look includes

Decided for this record (an assumption of S0048, taken unattended on 2026-11-14; the owner may overrule it). The look is
seven layers; the first two and the sixth are fixed by catalog contracts, the others by the canon's UI/UX rule "one kit
of elements" and by the owner's recorded decisions.

| Layer | Authority | Freedom of a product |
| --- | --- | --- |
| 1. Controls and geometry: sizes, command buttons, boolean options, collapsible groups, settings pages | `UI-SIZING` 1.2, `BUTTONS` 2.2, `BOOLEAN-OPTION` 2.1, `COLLAPSIBLE-GROUP` 1.2, `SETTINGS-NAVIGATION` 2.1 | none; a variant is a recorded decision ([UNIFIED_UI.md](UNIFIED_UI.md)) |
| 2. Glyphs | `ICON-SET`, `ICON-RENDER` 0.25 | none; a missing meaning is drawn to the catalog's style and proposed to it |
| 3. Theme modes | system, light and dark, switched without a restart (the model of `APP-STYLE` section 2, a desktop contract read here as the family's default) | a product may offer more |
| 4. Colour | the canon's UI/UX section 5: a named palette for day and night, shared state hues, values default to the shared ones, a product takes its own accent only where its identity requires it and records why | the accent, with its reason in section 5 |
| 5. Identity artwork: launcher icon, watch face | none: `APP-STYLE` section 1 leaves the product's identity and icon artwork out, and no catalog document sets a rule for a launcher icon | the product's own |
| 6. About and related products | `SETTINGS-NAVIGATION` 2.1 section 3.3: description, version, licence, privacy, help, diagnostics, official resources, and related products with purpose labels | none |
| 7. Navigation shape | `SETTINGS-NAVIGATION` 2.1: one page rail, Main first, About last; `CONTEXT-HELP`: the help action of the top bar | the start screen of the product |

One observation for the canon session, not a request made from here: no catalog document names the value of "the shared
accent", so layer 4's default cannot be tested. FastMediaSorter's default theme uses `#FF1976D2`; StreamsPlayer sets no
`colorPrimary` and shows the Material 3 default.

## 2. How to read the tables

| Status | Meaning |
| --- | --- |
| `same` | the files agree once the package and style names are renamed and comments are removed |
| `deliberate divergence` | the files differ and a contract section or a recorded decision says why; the contract id or the record is in the row |
| `unintended` | the files differ and nothing records why; every such row has a ticket (section 7) |
| `no counterpart` | FastMediaSorter has no surface doing the same job; nothing to compare |
| `open - capture` | the files cannot settle it; the release capture decides |

Sources read on 2026-11-14: Tourist at commit `ea553a5` plus its working tree; FastMediaSorter at commit `1a3ddca74`
plus its working tree (read only); StreamsPlayer at commit `b8357e4` (read only, and only for the shared widgets, the
settings and About strings, the theme and the launcher plate).

Reproduce the file-level reading with `pwsh -NoProfile -File tools/ui/compare-family-look.ps1` (read only, 1 s measured
2026-11-14, exit 0); `-Show res/layout/activity_sos.xml` prints the changed lines of one file. The reading of
2026-11-14: phone resources SAME 63, DIFFERS 22, NO-COUNTERPART 14 (99 files; 50 of the 58 drawables are SAME); palette
day 28 values equal, 1 differing, 5 only here, night 5 equal, 1 differing, 2 only here; ported `ui/` Kotlin files SAME 70,
DIFFERS 49. A different count at the next reading is the signal to re-read the tables. The Kotlin verdict is not a look
verdict: its differences are mostly the sorter references cut at the port (`CLAUDE.md` section 2 rule 1), and the
look-bearing ones are the rows below.

## 3. Phone surfaces

| Surface | Tourist files | Against FastMediaSorter | Status | Contract or decision | StreamsPlayer |
| --- | --- | --- | --- | --- | --- |
| Start screen | `activity_main.xml` | its file of that name is the sorter's resource browser, a different job | no counterpart | the start screen of a product is its own (layer 7) | none: its main screen is the stream list |
| Dashboard, portrait and landscape | `activity_tourist_info.xml` and its `layout-land` twin | the four actions sit in a wrapping `CommandFlowLayout` where FastMediaSorter packs a constraint `Flow`; no toolbar title glyph | deliberate divergence | `BUTTONS` 2.2 sections 3 and 4 (request LD0005); the glyph: the ledger decision of the S0015 review on `StandardToolbar.kt` (source S4460), "revisit when Tourist adopts feature-title glyphs" | not compared |
| Dashboard tile and the four widgets | `item_tourist_tile.xml`, `widget_tourist_info.xml`, `widget_front_flashlight.xml`, `widget_water_flashlight.xml`, `widget_stopwatch.xml` | identical | same | - | none |
| Widget host theme | `xml/widget_*_info.xml` (four files) | the host theme is `Theme.Tourist` where FastMediaSorter names its own widget style | deliberate divergence | S0005: the widget theme is the product's own; follows the accent of section 5 | none |
| Counter | `activity_tourist_counter.xml`, `include_tourist_counter_extra_steps.xml` | wrapping command panels instead of weighted rows and fixed minus and plus sizes; a leading checkbox instead of the switch | deliberate divergence | `BUTTONS` 2.2 (LD0005); `BOOLEAN-OPTION` 2.1 section 1 (LD0002, the ledger decision of 2026-10-27) | none |
| Counter start dialog, history item and list | `dialog_tourist_counter_start.xml`, `item_tourist_counter_history.xml`, `include_tourist_counter_history.xml` | identical | same | - | none |
| Counter dialogs (start value, reset, clear history) | `TouristCounterDialogsManager.kt`; the start dialog's own layout is the identical file above | the answers go through `DialogCommandPolicy`; the start dialog's title carries the help entry | deliberate divergence | `BUTTONS` 2.2 section 4 (LD0005); `CONTEXT-HELP` (S0014). The file's edit is classified `local-by-design` (LD0010, S0056) | none |
| Lights | `activity_lights.xml` | FastMediaSorter has no lights screen | no counterpart | S0005: the product's own page for the lights, with the shade shortcut option | none |
| Front flashlight | `activity_front_flashlight.xml` | identical | same | - | none |
| Water flashlight | `activity_water_flashlight.xml` | identical | same | the touch lock is ported exactly (`INPUT-PARITY` 0.7 section 3.3) | none |
| Colour picker, portrait and landscape | `dialog_color_picker.xml`, `layout-land/dialog_color_picker.xml` | the answer row is a wrapping panel with the shared answer styles | deliberate divergence | `BUTTONS` 2.2 section 4 (LD0005) | none |
| SOS | `activity_sos.xml` | the mode selector uses the choice style, the stop command is content-width with a minimum height of 88 dp, a corner help button is added | deliberate divergence | `BUTTONS` 2.2 (LD0005); `CONTEXT-HELP` (S0014) | none |
| Stopwatch, portrait and landscape; participant region | `activity_stopwatch.xml`, `layout-land/activity_stopwatch.xml`, `view_stopwatch_region.xml` | wrapping command panels; no toolbar title glyph | deliberate divergence | `BUTTONS` 2.2 (LD0005); the glyph as for the dashboard | none |
| Stopwatch settings | `dialog_stopwatch_settings.xml` | checkbox rows instead of switch rows; the answer row is a wrapping panel | deliberate divergence | `BOOLEAN-OPTION` 2.1 (LD0002); `BUTTONS` 2.2 (LD0005) | none |
| Stopwatch result | `dialog_stopwatch_result.xml` | the Send answer shows its caption; FastMediaSorter's is an icon-only button | deliberate divergence | `BUTTONS` 2.2 section 4 (dialog answers keep their captions; LD0005) | none |
| Music picker | `dialog_music_picker.xml`, `item_music_track.xml` | identical | same | - | none |
| Settings rows | `view_settings_dropdown_row.xml`, `view_settings_selection_row.xml` | the inline help icon of the title cluster is not carried | deliberate divergence | `CONTEXT-HELP`: the corner help button and F1 replace it (layout comments, S0014). `SettingsDropdownRow.kt` also holds the one uncarried drift row of 2026-11-14 (FastMediaSorter changed it that day, inside the 7-day budget) | not compared |
| Settings: Main and About, group headers, boolean row | `SettingsActivity.kt`, `SettingsPages.kt`, `CollapsibleGroup.kt`, `view_collapsible_group.xml`, `view_settings_checkbox_row.xml`, `settings_navigation_background.xml`, `checkbox_square_*.xml`, `ic_group_state_triangle.xml` | FastMediaSorter's settings are a long set of fragment pages with its own group headers; none of these components exists there | deliberate divergence | `SETTINGS-NAVIGATION` 2.1, `COLLAPSIBLE-GROUP` 1.2, `BOOLEAN-OPTION` 2.1 (LD0006, LD0002); the design record | the rail, the collapsible header and a checkbox row exist there too; whether the two renders agree is `open - capture` |
| About: official site, support, repository | `SettingsPages.kt` | not part of FastMediaSorter's settings | open - capture | the entries wait for S0010 and `SETTINGS-NAVIGATION` section 3.3 stays open in S0015; StreamsPlayer's About carries portal, support and repository entries, Tourist's does not yet. Not duplicated here | its About carries them |
| Help window | `dialog_help.xml`, `view_help_dialog_title.xml`, `menu_help.xml` | FastMediaSorter has its own help page screen | no counterpart | `CONTEXT-HELP` (S0014): a full-screen dialog over the live screen | a help page screen: whether the two read as one family is `open - capture` |
| Toolbars | `Widget.Tourist.Toolbar.Flat`, `StandardToolbar.kt` | no title glyph; the counter, dashboard and stopwatch toolbars name the back button for accessibility where FastMediaSorter's layouts of the same screens do not | deliberate divergence | the glyph as above; the back name is not a visual difference | not compared |

## 4. Watch surfaces

| Surface | Tourist files | Against FastMediaSorter | Status | Contract or decision |
| --- | --- | --- | --- | --- |
| Application list | `AppsScreen.kt`, `WearAppAccentCatalog.kt`, `WearAppIconCatalog.kt` | only the kit programs are listed; their accent and icon entries are the same | deliberate divergence | S0008 section 5.2: everything the sorter's watch carries outside the kit stays behind |
| Dashboard and its cards | `TouristScreen.kt`, `TouristActionsRow.kt` (the cards themselves are identical files) | the action chips wrap in a `FlowRow` with a name each; the permission request differs (behaviour, not look) | deliberate divergence | the watch profile of `UI-SIZING` 1.2 section 6 and `BUTTONS` 2.2 ([UNIFIED_UI.md](UNIFIED_UI.md), "Watch profile"; request LD0007) |
| Counter | `StandardWearToggleChip.kt` (its caller `TouristCounterScreen.kt` is an identical file) | the extra-steps option is a product-drawn checkbox row, not the toolkit toggle chip; FastMediaSorter's S4627 (2026-11-14) now also leads with the checkbox, but inside the toolkit chip with its trailing slot left empty | deliberate divergence | `BOOLEAN-OPTION` 2.1 (LD0007, `LD0033`; the watch profile record; S0075 decided the S4627 drift row, 2026-11-15) |
| Chips, answers, action clouds | `StandardWearChip.kt`, `StandardWearAlertDialog.kt`, `WearActionCloud.kt`, `WearCommandChip.kt`, `WearRectangularButton.kt` | captions wrap instead of one clipped line, answers and clouds wrap, corner 4 dp, 48 dp target | deliberate divergence | `UI-SIZING` 1.2 section 6, `BUTTONS` 2.2 (LD0007) |
| SOS | `SosScreen.kt` | the content scrolls (a three-line change) | deliberate divergence | S0015 watch migration; the reason is read from the diff and the text-scale rule of the S0015 inventory, so the capture confirms it |
| Stopwatch | `WearStopwatchRegions.kt` (the result page is an identical file) | region commands wrap in their viewport, minimum height 48 dp instead of 28 dp | deliberate divergence | S0015 inventory ("retain full text and scroll inside their participant viewport"); LD0007 |
| Water flashlight and lock | `apps/waterflashlight/*` | no look-bearing difference | same | the locked input path is ported exactly |
| Screen scaffold and background | `WearScreenScaffold.kt` | no wallpaper layer | deliberate divergence | S0008 section 5.2: the wallpaper layer is not ported |
| Navigation | `WearRoutes.kt`, `WearLaunchRoutes.kt` | the sorter's routes are cut | deliberate divergence | the port rule 1 cut; S0008 |
| Watch face | `watchface/` | a rebranded clone of FastMediaSorter's face with its own strings and accents; the clock-style customisation is not carried | deliberate divergence | owner decision 4.4 of 2026-10-25 (S0009); the ledger decisions on `watchface.xml` and `third_party_notices.txt` |

## 5. Palette, theme and identity

| Item | Tourist | FastMediaSorter | StreamsPlayer | Status | Decision |
| --- | --- | --- | --- | --- | --- |
| Accent (`colorPrimary`) | `tourist_green` `#FF2E7D32`, night `#FF81C784`; ink `#FFFFFFFF` and `#FF0A2E0A` | `blue_500` `#FF1976D2` with a set of colour themes | not set: the Material 3 default | deliberate divergence | **Assumed (S0048, 2026-11-14), owner may overrule:** the green is the hike kit's identity, so layer 4's "own accent where identity requires" applies; nothing recorded the reason before this row |
| Status bar | `tourist_night` `#FF0B1210` | transparent | not compared | deliberate divergence | follows the accent decision |
| Other colours | 28 values equal to FastMediaSorter's (day), 5 (night) | - | - | same | - |
| `item_normal` (focus selector resting state) | `#00000000`, night `#00000000` | `#FFFFFFFF`, night `#FF121212` | not compared | deliberate divergence | **Assumed (S0063, 2026-11-14), owner may overrule:** kept transparent, so the resting state of a stopwatch region shows the window surface in both themes, as FastMediaSorter's does there (its resting value is its own window surface in both themes); a literal copy would paint a fixed colour over Tourist's Material 3 surface. Each colour file is classified `local-by-design` in `docs/local-divergence.jsonl` (S0063). Row U1 closed. |
| Theme modes | system, light, dark | the same, with a set of colour themes besides | not compared | deliberate divergence | S0004 port cuts: `ColorThemePrefs` is not ported; Main settings own theme, language, units and screen-awake ([UNIFIED_UI.md](UNIFIED_UI.md)) |
| Glyph set | 50 of 58 drawables equal; `ic_help_outline` equal in path, fill named differently | - | - | same | `ICON-SET` app.help (S0014); the `ICON-RENDER` 0.25 section 25 walk over the rail, About headers and command panels stays owed in S0015 |
| Launcher icon | adaptive: a vector compass on the plate `launcher_background` `#FF0B3D2E` | mipmap adaptive layers | plate `#FF0B82EB` | deliberate divergence | layer 5; the compass is a stand-in until the owner's icon decision (`CLAUDE.md` section 1) |
| Notification icon | `ic_notification` | the sorter's registry | not compared | deliberate divergence | handoff section 5: the product's own registry |

## 6. StreamsPlayer, where it has the same surface

Read only the shared widgets, the settings and About strings, the theme and the launcher plate. It carries
`CommandFlowLayout`, a settings navigation rail, a collapsible section header, a checkbox in its settings boolean row and
an About with portal, support, repository and "Related products". So of the three products Tourist and StreamsPlayer
carry the components of layers 1 and 6 in code (Tourist's full conformance is S0015's and still open), and FastMediaSorter
holds none of them (requests LD0002, LD0005, LD0006 and LD0007). The only visible three-way difference found is the accent
(section 5). Whether the renders of the two adopting products agree to the eye is `open - capture`; no StreamsPlayer file
was compared line by line, and nothing here edits it.

## 7. Unintended rows and their tickets

No row is unintended on 2026-11-14. Row U1 was closed by S0063 as a deliberate divergence (section 5); the closure is that ticket's assumption, and the owner may overrule it.

| Row | Difference | Ticket |
| --- | --- | --- |
| U1 | closed: `item_normal` stays transparent in Tourist as a deliberate divergence (section 5), with its reason recorded there | S0063 |

## 8. Outbound requests (FastMediaSorter has not adopted the contract-driven form)

Each is written in the S0028 form and classified once in `docs/local-divergence.jsonl`; the owner delivers the packs and
nothing is applied to FastMediaSorter from here. The open count is reported to the release gate and never blocks it.

| Record | Topic | Pack |
| --- | --- | --- |
| LD0002 | the checkbox presentation of the boolean row (existing, S0045) | `PLAN/S0045_local-divergence-ledger-and-carry-back/requests/fms-boolean-checkbox-row.md` |
| LD0005 | wrapping command panels and captioned dialog answers | `PLAN/S0048_family-look-parity-record/requests/fms-command-panels.md` |
| LD0006 | settings destinations, collapsible About topics, the related-products block | `PLAN/S0048_family-look-parity-record/requests/fms-settings-destinations.md` |
| LD0007 | the watch profile: chips, answers, boolean row | `PLAN/S0048_family-look-parity-record/requests/fms-wear-command-and-boolean.md` |

The toolbar title glyph is not requested: it is FastMediaSorter's own feature (S4460), decided here as not adopted.

## 9. Release items

Not built, not tested until the release. The release runs, in order: `pwsh -NoProfile -File tools/ui/compare-family-look.ps1`
(compare its counts with section 2), then the S0015 device matrix `pwsh -NoProfile -File tools/ui/run-ui-contracts.ps1
-Serial <S0015_ AVD>` and the help captures `tools/help/capture-help.ps1`. The captures settle every `open - capture` row
(the About resources, the help window, the StreamsPlayer comparison, the watch SOS screen) and confirm the rows above,
among them the stopwatch region's resting state in day and night (row U1 of section 5: it must show the window surface);
a row the capture contradicts becomes `unintended` with a ticket. The reading of the section-2 counts is repeated there
because a layout edited after 2026-11-14 changes the file-level reading without changing this record.
