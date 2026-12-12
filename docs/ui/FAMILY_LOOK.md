# Tourist family look record

Recorded 2026-11-14 for S0048. It answers one question: where does Tourist look like FastMediaSorter (and, where it
has the same surface, StreamsPlayer), where does it differ on purpose, and where does it differ with nothing on record.
Contract text is referenced by id and section and is never restated; the product choices are in
[UNIFIED_UI.md](UNIFIED_UI.md); the acceptance of the unified UI contracts stays in S0015 and is not duplicated here.

**What this record proves and what it does not.** Every row below comes from static inspection of source and resources
on 2026-11-14, nothing built and nothing run. A row says what the files show, not what a screen paints: rendered
captures are the release's (section 9). A status that the files cannot settle is `open - capture`.

**Overruled.** The owner overruled the assumption-based divergences of this record on 2026-11-28 (TOURST-0116): the kit
must look and behave like FastMediaSorter's hike kit, on the phone and on the watch. The rows that assumption carried now
read `unintended` with their restoration ticket (section 7); the standing owner decisions hold (the start screen, the
launcher icon, screen pinning, the store watch, the watch-face brand). Where the unified UI contracts and FastMediaSorter's
look conflict, the choice is the owner's decision ticket TOURST-0118.

## 1. What the family look includes

Decided for this record (an assumption of S0048, taken unattended on 2026-11-14; its look freedom was overruled on
2026-11-28, TOURST-0116). The look is
seven layers; the first two and the sixth are fixed by catalog contracts, the others by the canon's UI/UX rule "one kit
of elements" and by the owner's recorded decisions.

| Layer | Authority | Freedom of a product |
| --- | --- | --- |
| 1. Controls and geometry: sizes, command buttons, boolean options, collapsible groups, settings pages | `UI-SIZING` 1.2, `BUTTONS` 2.2, `BOOLEAN-OPTION` 2.1, `COLLAPSIBLE-GROUP` 1.2, `SETTINGS-NAVIGATION` 2.1 | none; a variant is a recorded decision ([UNIFIED_UI.md](UNIFIED_UI.md)) |
| 2. Glyphs | `ICON-SET`, `ICON-RENDER` 0.25 | none; a missing meaning is drawn to the catalog's style and proposed to it |
| 3. Theme modes | system, light and dark, switched without a restart (the model of `APP-STYLE` section 2, a desktop contract read here as the family's default) | a product may offer more |
| 4. Colour | the canon's UI/UX section 5: a named palette for day and night, shared state hues, values default to the shared ones, a product takes its own accent only where its identity requires it and records why | the accent, with its reason in section 5 |
| 5. Identity artwork: launcher icon, watch face | `ICON-RENDER` section 3 rule 9 fixes the structure of the launcher icon (adaptive, foreground in the safe zone, a background layer, a `monochrome` layer, on every edition) and section 10 item E the decorated look; section 7 leaves the picture itself to the product. Owner's order of 2026-11-19 (S0096): the icon inherits FastMediaSorter's Tourist sub-program - its `ic_tourist` glyph, white, on the program's plate `#2E7D32` at 44 of 108 units, the same on the phone, the watch, the store icon and the help pages; the watch face keeps FastMediaSorter's own blue palette, and its icons are captures of it (`GOOGLE-PLAY` 0.1 rule 25) | the picture, inside those rules |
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
| Start screen | `TouristInfoActivity.kt` via `.MainActivity` launcher alias | opens directly on the ported Tourist dashboard (`activity_main.xml` and `MainActivity.kt` retired in TOURST-0106) | deliberate divergence | TOURST-0106 owner decision (2026-11-25): phone opens directly on the ported dashboard with quick access to Lights, SOS, Stopwatch and Settings (layer 7) | none: its main screen is the stream list |
| Dashboard, portrait and landscape | `activity_tourist_info.xml`, its `layout-land` twin and `include_tourist_program_shortcuts.xml` | adds a shared wrapping `CommandFlowLayout` shortcut row (Lights, Stopwatch, Settings) above the hero card; the four bottom actions sit in a wrapping `CommandFlowLayout` where FastMediaSorter packs a constraint `Flow`; no toolbar title glyph; task-root launch hides the toolbar back icon | unintended | owner overrule of 2026-11-28 (TOURST-0116): the command rows are restored by TOURST-0124 and the title glyph by TOURST-0126; TOURST-0118 decides the contracts' form (`BUTTONS` 2.2) against FastMediaSorter's look; the shortcut row itself stays the owner decision TOURST-0106 (2026-11-25), and the hidden back icon is launch behaviour, not look | not compared |
| Dashboard tile and the four widgets | `item_tourist_tile.xml`, `widget_tourist_info.xml`, `widget_front_flashlight.xml`, `widget_water_flashlight.xml`, `widget_stopwatch.xml` | identical | same | - | none |
| Widget host theme | `xml/widget_*_info.xml` (four files) | the host theme is `Theme.Tourist` where FastMediaSorter names its own widget style | deliberate divergence | S0005: the widget theme is the product's own; follows the accent of section 5 | none |
| Counter | `activity_tourist_counter.xml`, `include_tourist_counter_extra_steps.xml` | wrapping command panels instead of weighted rows and fixed minus and plus sizes | unintended | owner overrule of 2026-11-28 (TOURST-0116): the weighted rows and fixed step sizes are restored by TOURST-0124; the extra-steps switch row (`SettingsToggleRow`, FastMediaSorter's own) was restored by TOURST-0125 on 2026-12-01; TOURST-0118 decides against `BUTTONS` 2.2 | none |
| Counter start dialog, history item and list | `dialog_tourist_counter_start.xml`, `item_tourist_counter_history.xml`, `include_tourist_counter_history.xml` | identical | same | - | none |
| Counter dialogs (start value, reset, clear history) | `TouristCounterDialogsManager.kt`; the start dialog's own layout is the identical file above | the answers go through `DialogCommandPolicy`; the start dialog's title carries the help entry | unintended | owner overrule of 2026-11-28 (TOURST-0116): the dialog answers are restored by TOURST-0123; TOURST-0118 decides against `BUTTONS` 2.2 section 4. The start-dialog help entry stays the product's own help (S0014); the LD0010 `local-by-design` classification of the file's edit moves with the restoration | none |
| Lights | `activity_lights.xml` | FastMediaSorter has no lights screen | no counterpart | S0005: the product's own page for the lights, with the shade shortcut option | none |
| Front flashlight | `activity_front_flashlight.xml` | identical | same | - | none |
| Water flashlight | `activity_water_flashlight.xml` | identical | same | the touch lock is ported exactly (`INPUT-PARITY` 0.7 section 3.3) | none |
| Colour picker, portrait and landscape | `dialog_color_picker.xml`, `layout-land/dialog_color_picker.xml` | the answer row is a wrapping panel with the shared answer styles | unintended | owner overrule of 2026-11-28 (TOURST-0116): the answer row is restored by TOURST-0123; TOURST-0118 decides against `BUTTONS` 2.2 section 4 | none |
| SOS | `activity_sos.xml` | the mode selector uses the choice style, the stop command is content-width with a minimum height of 88 dp, a corner help button is added | unintended | owner overrule of 2026-11-28 (TOURST-0116): the selector and the stop command are restored by TOURST-0123 and TOURST-0124; TOURST-0118 decides against `BUTTONS` 2.2. The corner help button stays the product's own help (S0014) | none |
| Stopwatch, portrait and landscape; participant region | `activity_stopwatch.xml`, `layout-land/activity_stopwatch.xml`, `view_stopwatch_region.xml` | wrapping command panels; no toolbar title glyph; Start/Lap and Stop/Reset of a region grow to the largest target the region has room for (up to 192 x 120 dp) where FastMediaSorter keeps 88 x 48 dp on a phone | unintended; the large region buttons: deliberate divergence | owner overrule of 2026-11-28 (TOURST-0116): the command panels are restored by TOURST-0124 and the title glyph by TOURST-0126; TOURST-0118 decides against `BUTTONS` 2.2. Large region buttons: owner's order of 2026-12-12 (TOURST-0175), requested from FastMediaSorter as LD0114 and LD0115 | none |
| Stopwatch settings | `dialog_stopwatch_settings.xml` | the answer row is a wrapping panel; the two boolean rows are FastMediaSorter's switch rows again (an identical file) | unintended | owner overrule of 2026-11-28 (TOURST-0116): the answer row is restored by TOURST-0123; the switch rows were restored by TOURST-0125 on 2026-12-01; TOURST-0118 decides against `BUTTONS` 2.2 | none |
| Stopwatch result | `dialog_stopwatch_result.xml` | the Send answer shows its caption; FastMediaSorter's is an icon-only button | unintended | owner overrule of 2026-11-28 (TOURST-0116): the icon-only Send is restored by TOURST-0124; TOURST-0118 decides against `BUTTONS` 2.2 section 4 | none |
| Music picker | `dialog_music_picker.xml`, `item_music_track.xml` | identical | same | - | none |
| Settings rows | `SettingsDropdownRow.kt`, `SettingsSelectionRow.kt`, `view_settings_dropdown_row.xml`, `view_settings_selection_row.xml`, `SettingsValueRowGroup.kt`, `SettingsValueStackPolicy.kt`, `HelpableRow.kt`, `TooltipDialog.kt` | identical files ported whole with inline help icon (`sdr_iconHelp`, `ssr_iconHelp`) restored; corner help button and F1 stay (S0014) | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0127 on 2026-12-01; `canon:CANONR-0268` | not compared |
| Settings: General and Management tabs, group headers, boolean row | `SettingsActivity.kt`, `SettingsPages.kt`, `CollapsibleSectionHeader.kt`, `view_collapsible_section_header.xml`, `SettingsToggleRow.kt` (`CollapsibleGroup.kt` and its resources deleted) | General and Management tabs over a single content frame with `CollapsibleSectionHeader` cards, `About` card last on General keeping `ABOUT-PAGE` 1.1 items, `rowOpenStopwatchSettings` on Management opening `StopwatchSettingsDialogFragment` (FMS_A S4634 reverted S4622), and `SettingsToggleRow` with inline help icon | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0127 on 2026-12-01 (`SettingsToggleRow` whole-file port completed with `HelpableRow`); TOURST-0118 (`canon:CANONR-0268`) decides against `SETTINGS-NAVIGATION` 2.1 and `COLLAPSIBLE-GROUP` 1.2 | `open - capture` |
| About: official site, support, repository | `SettingsPages.kt` | not part of FastMediaSorter's settings | open - capture | the entries wait for S0010 and `SETTINGS-NAVIGATION` section 3.3 stays open in S0015; StreamsPlayer's About carries portal, support and repository entries, Tourist's does not yet. Not duplicated here | its About carries them |
| Help window | `dialog_help.xml`, `view_help_dialog_title.xml`, `menu_help.xml` | FastMediaSorter has its own help page screen | no counterpart | `CONTEXT-HELP` (S0014): a full-screen dialog over the live screen | a help page screen: whether the two read as one family is `open - capture` |
| Toolbars | `Widget.Tourist.Toolbar.Flat`, `StandardToolbar.kt` | no title glyph; the counter, dashboard and stopwatch toolbars name the back button for accessibility where FastMediaSorter's layouts of the same screens do not | unintended | owner overrule of 2026-11-28 (TOURST-0116): the title glyphs (source S4460) are restored by TOURST-0126; the back name is not a visual difference | not compared |

## 4. Watch surfaces

| Surface | Tourist files | Against FastMediaSorter | Status | Contract or decision |
| --- | --- | --- | --- | --- |
| Application list | `AppsScreen.kt`, `WearAppAccentCatalog.kt`, `WearAppIconCatalog.kt` | only the kit programs are listed; their accent and icon entries are the same | deliberate divergence | S0008 section 5.2: the sorter's non-kit programs stay off the watch - not ticketed by TOURST-0116 (its inventory section 4), the owner may order any of them as a new ticket. The exclusions of the same section that TOURST-0116 did ticket are restored by their own tickets: the backdrop by TOURST-0128, the screen-off command and last-program row by TOURST-0130, settings and onboarding by TOURST-0131, the Programs tile and complications by TOURST-0132 |
| Dashboard and its cards | `TouristScreen.kt`, `TouristActionsRow.kt` (the cards themselves are identical files) | the action row is FastMediaSorter's: weighted reset chips with up to two centred lines, the toolkit chips for the athlete and SOS commands; the permission request differs (behaviour, not look) | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0129 on 2026-12-01: `TouristActionsRow.kt` is FastMediaSorter's again and its S0075-era drift decision is gone; the dated exception is `canon:CANONR-0268` (TOURST-0118) |
| Counter | `StandardWearToggleChip.kt` (its caller `TouristCounterScreen.kt` is an identical file) | the extra-steps option is the toolkit toggle chip with the leading checkbox in its label and the trailing slot empty (FastMediaSorter S4627); the file is identical | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0125 on 2026-12-01: the file is FastMediaSorter's again, `LD0033` and `LD0035` are closed and the S0075 drift decision is gone; the dated exception is `canon:CANONR-0268` (TOURST-0118) |
| Chips, answers, action clouds | `StandardWearChip.kt`, `StandardWearAlertDialog.kt`, `WearActionCloud.kt`, `WearRectangularButton.kt` (`WearCommandChip.kt` is deleted; every watch screen uses the toolkit chips) | the files are identical: one-line stretched chips, a stacked answer column, an 8 dp cell corner and the default button size | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0129 on 2026-12-01; the dated exception is `canon:CANONR-0268` (TOURST-0118) |
| SOS | `SosScreen.kt` | the file is identical: the fixed screen, no scrolling | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0129 on 2026-12-01; the S0015 text-scale reading does not survive the overrule |
| Stopwatch | `WearStopwatchRegions.kt`, `WearStopwatchScreen.kt` (the result page is an identical file) | weighted region buttons that take all the height the text leaves, where FastMediaSorter asks for 28 dp at least; number and laps share a line for two and four participants; the label and the lap count shrink to fit; the Menu button is half as wide as the regions and stands lower on the glass | deliberate divergence | owner's order of 2026-12-12 (TOURST-0175, TOURST-0176), requested from FastMediaSorter with `fms-watch-stopwatch-height.md` of TOURST-0176; until then the file was identical (TOURST-0129, 2026-12-01: `LD0007` is resolved and `LD0034` is superseded); the dated exception is `canon:CANONR-0268` (TOURST-0118) |
| Water flashlight and lock | `apps/waterflashlight/*` | no look-bearing difference | same | the locked input path is ported exactly |
| Screen scaffold and background | `WearScreenScaffold.kt` | no wallpaper layer | unintended | owner overrule of 2026-11-28 (TOURST-0116): the backdrop layer behind every screen is restored by TOURST-0128, which lifts the S0008 section 5.2 exclusion |
| Navigation | `WearRoutes.kt`, `WearLaunchRoutes.kt` | the sorter's routes are cut | deliberate divergence | the port rule 1 cut; S0008 |
| Watch face | `watchface/` | a rebranded clone of FastMediaSorter's face with its own strings and accents; the clock-style customisation is not carried | unintended | owner overrule of 2026-11-28 (TOURST-0116): the clock styles, button zones and screen-off button are restored by TOURST-0133, which waits on the owner's word on decision 4.4; the rebrand - own strings, own store listing - stays owner decision 4.4 of 2026-10-25 (S0009), with its ledger decisions on `watchface.xml` and `third_party_notices.txt` |

## 5. Palette, theme and identity

| Item | Tourist | FastMediaSorter | StreamsPlayer | Status | Decision |
| --- | --- | --- | --- | --- | --- |
| Accent (`colorPrimary`) | `blue_500` `#FF1976D2`, night `#FF64B5F6`, with the full role set of `Theme.Tourist.Base` (day and night) | `blue_500` `#FF1976D2` with a set of colour themes | not set: the Material 3 default | same (the colour themes are row U3) | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0121 on 2026-11-30: the palette, the colour roles and the transparent system bars equal FMS_A's, the green stays on the launcher plate (S0096). The S0048 assumption is overruled |
| Status bar | transparent (status and navigation bars, day and night) | transparent | not compared | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0121 on 2026-11-30 |
| Other colours | 38 values equal to FastMediaSorter's (day), 18 (night); `launcher_background` (S0096) and `flashlight_accent_amber` are this product's own names | - | - | same | restored with the palette by TOURST-0121 (2026-11-30) |
| `item_normal` (focus selector resting state) | `#FFFFFFFF`, night `#FF121212` | `#FFFFFFFF`, night `#FF121212` | not compared | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0121 on 2026-11-30, which supersedes the S0063 records LD0015 and LD0016 (now stale) |
| Theme modes | nine colour themes (`AUTO`, `LIGHT`, `DARK`, and dark/light green, blue, red overlays) via ported `ColorThemePrefs` with restart confirmation | the same (six `ThemeOverlay.*` overlays, `ColorThemePrefs` mirror, restart prompt) | not compared | same | owner overrule of 2026-11-28 (TOURST-0116), restored by TOURST-0122 on 2026-12-01 (reversing the S0004 cut); the selector's host page anatomy remains TOURST-0127's |
| Glyph set | 50 of 58 drawables equal; `ic_help_outline` equal in path, fill named differently | - | - | same | `ICON-SET` app.help (S0014); the `ICON-RENDER` 0.25 section 25 walk over the rail, About headers and command panels stays owed in S0015 |
| Launcher icon | adaptive: the `ic_tourist` glyph, white, on the plate `launcher_background` `#FF2E7D32` (the 2026-11-14 reading named a compass stand-in on `#FF0B3D2E`; S0096 landed after it) | mipmap adaptive layers | plate `#FF0B82EB` | deliberate divergence | layer 5; owner decision S0096 (2026-11-19): the icon inherits FastMediaSorter's Tourist sub-program - its `ic_tourist` glyph, white, on the program's plate `#2E7D32` at 44 of 108 units, the same on the phone, the watch, the store icon and the help pages |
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

The owner overruled the assumption-based divergences on 2026-11-28 (TOURST-0116); every row below reads `unintended` in
sections 3 to 5 until its ticket restores it. U1, U2 (TOURST-0121, 2026-11-30) and U3 (TOURST-0122, 2026-12-01) are restored; their section-5 rows read
`same`. Rows kept by owner decisions stay `deliberate divergence` with the decision named in
their sections: the start screen (TOURST-0106), the launcher icon (S0096), the watch-face rebrand (S0009 decision 4.4).
The widget host theme (S0005), the non-kit watch scope of the application list and the routes (S0008) and the
notification icon (handoff section 5) keep theirs as standing port records.

| Row | Difference | Ticket |
| --- | --- | --- |
| U1 | phone palette, colour roles, transparent status and navigation bars (section 5) | TOURST-0121 (restored 2026-11-30) |
| U2 | `item_normal` resting state back to FMS_A's values (section 5; the reopened U1 of S0063, records LD0015 and LD0016) | TOURST-0121 (restored 2026-11-30) |
| U3 | nine colour themes and `ColorThemePrefs` (section 5) | TOURST-0122 (restored 2026-12-01) |
| U4 | button styles and dialog answers: the counter dialog answers, the colour picker answer row, the SOS mode selector, the stopwatch settings answer row (section 3) | TOURST-0123 |
| U5 | command rows: the dashboard rows, the counter weighted rows, the stopwatch command panels, the SOS stop command, the icon-only Send (section 3) | TOURST-0124 |
| U6 | boolean rows: the counter extra-steps switch, the stopwatch settings switch rows, the settings switch rows (section 3) and the watch counter toggle chip (section 4) | TOURST-0125 (restored 2026-12-01) |
| U7 | toolbar title glyphs (section 3) | TOURST-0126 |
| U8 | settings: the inline help icon of the title cluster and FMS_A's settings page anatomy (General/Management tabs, `CollapsibleSectionHeader` cards, `rowOpenStopwatchSettings`) | TOURST-0127 (restored 2026-12-01; FMS_A reverted S4622 in S4634 so `StopwatchSettingsDialogFragment` stays) |
| U9 | watch backdrop layer behind every screen (section 4) | TOURST-0128 |
| U10 | watch chips, answers, action clouds, dashboard reset chips, the fixed SOS screen, the 28 dp stopwatch region buttons (section 4) | TOURST-0129 |
| U11 | watch face clock styles, button zones and screen-off button (section 4) | TOURST-0133 |

## 8. Outbound requests (FastMediaSorter has not adopted the contract-driven form)

Each is written in the S0028 form and classified once in `docs/local-divergence.jsonl`; the owner delivers the packs and
nothing is applied to FastMediaSorter from here. The open count is reported to the release gate and never blocks it.

| Record | Topic | Pack |
| --- | --- | --- |
| LD0002 | the checkbox presentation of the boolean row (existing, S0045) | `PLAN/TOURST-0045_local-divergence-ledger-and-carry-back/requests/fms-boolean-checkbox-row.md` |
| LD0005 | wrapping command panels and captioned dialog answers | `PLAN/TOURST-0048_family-look-parity-record/requests/fms-command-panels.md` |
| LD0006 | settings destinations, collapsible About topics, the related-products block | `PLAN/TOURST-0048_family-look-parity-record/requests/fms-settings-destinations.md` |
| LD0007 | the watch profile: chips, answers, boolean row | `PLAN/TOURST-0048_family-look-parity-record/requests/fms-wear-command-and-boolean.md` |

The toolbar title glyph is not requested: it is FastMediaSorter's own feature (S4460); the overrule of 2026-11-28 restores
it here through TOURST-0126. The same overrule reverts the divergences the four packs above describe, so each record is
resolved or re-classified by its restoration ticket - LD0002 by TOURST-0125, LD0005 by TOURST-0123 and TOURST-0124,
LD0006 by TOURST-0127, LD0007 by TOURST-0129 - and whether a pack is still delivered stays the owner's.

## 9. Release items

Not built, not tested until the release. The release runs, in order: `pwsh -NoProfile -File tools/ui/compare-family-look.ps1`
(compare its counts with section 2), then the S0015 device matrix `pwsh -NoProfile -File tools/ui/run-ui-contracts.ps1
-Serial <S0015_ AVD>` and the help captures `tools/help/capture-help.ps1`. The captures settle every `open - capture` row
(the About resources, the help window, the StreamsPlayer comparison) and confirm the rows above, among them the
stopwatch region's resting state in day and night against the `item_normal` values TOURST-0121 restores (row U1 of
section 5); a row the capture contradicts becomes `unintended` with a ticket. The reading of the section-2 counts is repeated there
because a layout edited after 2026-11-14 changes the file-level reading without changing this record.
