# Tourist UI design record

Recorded 2026-10-27 for S0015. Contract text is referenced by id; this record contains only product choices.

The product choices below sit under the owner's overrule of 2026-11-28 (TOURST-0116), decided 2026-12-01 by
TOURST-0118: FastMediaSorter's look wins. Controls, rows, headers and surfaces ported from FastMediaSorter follow it
under the dated exception `canon:CANONR-0268` (`UI-SIZING`, `BUTTONS`, `BOOLEAN-OPTION`, `COLLAPSIBLE-GROUP`,
`SETTINGS-NAVIGATION`); a control with no FastMediaSorter counterpart stays bound by those contracts. Restored by
TOURST-0123 (button styles), TOURST-0124 (command rows), TOURST-0125 (boolean rows), TOURST-0127 (settings pages) and
TOURST-0129 (watch chips and answers).

- Stable touch profile throughout the phone and watch. No pointer profile or compact selector is exposed.
  Smallest supported target is 48 x 48 dp. OS density scales dp/vector geometry once; independent font scaling
  supports 0.85 through 2.0. Heading glyphs remain 20 dp, group markers 16 dp; text enlargement grows text and
  layout without enlarging those glyphs.
- General (`settings_tab_general`) and Management (`settings_tab_operations`) are the settings tabs over one
  content frame (restored to FastMediaSorter's anatomy by TOURST-0127 under the dated exception `canon:CANONR-0268`).
  General owns the Interface card (language, colour theme, disable animations, power saving, units) and the About card
  last; Management owns Additional programs (stopwatch settings dialog row, home widget) and Operating system
  interaction (screen-awake toggle with inline help tooltip). Program parameters retain their original editors and
  commit semantics; stopwatch settings retain `StopwatchSettingsDialogFragment` (FMS_A S4634).
- Tab selection, each viewport anchor/offset and card expansion use stable keys across openings (`CollapsibleSectionHeader`,
  restored by TOURST-0127). Inside the About card, License and Privacy start collapsed; Resources, Watch and Related
  products start expanded.
- Command rows ported from FastMediaSorter keep its layout (TOURST-0124): the dashboard action bar, counter steps,
  extra steps and stopwatch region row are centred constraint `Flow` chains, the hero stopwatch and stopwatch action
  bars are centred rows, dialog action rows sit at the end, and the stopwatch result answers Send with an icon-only
  button. Bound controls with no FastMediaSorter counterpart keep the contract form: the program shortcut row
  (`include_tourist_program_shortcuts.xml`, TOURST-0106) starts at reading start in `CommandFlowLayout`, wraps whole
  content-width buttons with 8 dp gaps and equalizes each visual row's height; the stopwatch region binder reserves
  the widest known action label at the current text scale; the water flashlight's lock-retry dialog keeps both
  captioned answers whole through `DialogCommandPolicy` (LD0087). No panel uses secondary overflow.
- Boolean options are FastMediaSorter's switch rows (`SettingsToggleRow`, restored by TOURST-0125 under the dated
  exception of `canon:CANONR-0268`): one accessible switch node, and a tap anywhere on the row toggles it. The Lights
  screen's shade-shortcut switch is the same row FastMediaSorter draws in its settings
  (`fragment_settings_destinations.xml`), so it is covered by the exception although its screen is Tourist's own. The
  inline help icon (`HelpableRow` / `TooltipDialog`) is restored across `SettingsToggleRow`, `SettingsDropdownRow`,
  `SettingsSelectionRow` and `CollapsibleSectionHeader` by TOURST-0127 alongside corner help and F1.
- Navigation cards, instrument tiles and the SOS exclusive mode selector retain their content/selection
  semantics. The water flashlight's touch lock and the watch SOS signal retain their ported input rules.
- The watch face has no product configuration activity or UserConfigurations node. System complication
  selection is system-owned UI. No watch-face button or settings editor is migrated by this ticket.

## Watch profile

Recorded 2026-11-14 for S0047, the size-profile record that the Wear OS amendment of 2026-11-13 asks for.

- The watch app takes the same stable touch profile as the phone: 48 x 48 dp smallest target, one interface scale,
  one localized name per command.
- Permanent variant: the watch draws its commands, cards and lists with the Wear Material toolkit - chips
  (`StandardWearChip`, `StandardWearLongPressChip`), cards (`StandardWearCard`) and the module's lists
  (`WearListColumn`) - and keeps the toolkit's pill ends and round-display edge scaling. Review condition: this record
  is read again when the pinned Wear Compose Material version changes or when the contracts' watch profile changes;
  it carries no expiry date. A button or group header the product draws itself on the watch keeps the phone geometry.
- The watch draws no collapsible group header, so the group-header variant is not recorded.
- The counter's extra-steps option is the toolkit's toggle chip (`StandardWearToggleChip` with `radio = false`),
  FastMediaSorter's file whole since TOURST-0125 (2026-12-01): the leading checkbox glyph sits inside the chip's label
  and the trailing slot stays empty (FastMediaSorter S4627). The dated exception for the library `ToggleChip` caller
  is `canon:CANONR-0268`; `LD0033` and `LD0035`, which recorded the product-drawn row, are closed.
- The watch face draws no control.

About resource inventory:

| Resource | Owning source or action |
| --- | --- |
| Description | Authored settings strings, 13 locales |
| Running version | Generated build metadata |
| Author | Author block with the author's site (`ABOUT-PAGE`, TOURST-0115) |
| License | Root LICENSE, embedded mechanically in BuildConfig |
| Privacy | Authored local page text, 13 locales |
| Help | Bundled help and its canonical help map; the online guide link |
| Diagnostics | Explicit system destination picker, bounded allowlisted ZIP, no upload |
| Necessary resources | Local help, legal text and companion watch-face resource index |
| Watch | Watch app and Tourist Watch Face pages, store or guide by install source (TOURST-0114) |
| Related products | Authored purpose description |
| Official site | Product landing per locale (TOURST-0026) |

Since 2026-11-27 (`SETTINGS-NAVIGATION` 2.7 item N) the About content is `ABOUT-PAGE`'s, adopted on phone and watch
by TOURST-0114 and TOURST-0115; 2.3 item F had already moved the phone settings surface out of
`SETTINGS-NAVIGATION`. The S0010 wait of 2026-10-27 ended on 2026-11-30 (official repository TOURST-0025, site and
guide TOURST-0026).

Where Tourist's look differs from FastMediaSorter's and why: [family look record](FAMILY_LOOK.md) (S0048).

Evidence procedure: [UI tools](../../tools/ui/README.md). RTL ships (`ar` and `ur` among the 13 locales,
`supportsRtl` on phone and watch) and is in the capture matrix; desktop pointer, browser zoom and Windows high
contrast have no applicable surface. Android accessible text, native focus, light/dark and density/font-scale
changes remain in scope.

## Sibling-set glyphs (`ICON-RENDER` section 25)

Walked statically 2026-12-01 (TOURST-0015) against the post-restoration tree; every set draws a glyph on every member
or on none:

| Sibling set | Treatment |
| --- | --- |
| Settings card headers, General (Interface, About) and Management (Additional programs, Operating system interaction) | glyph on every header |
| Interface card rows (language, theme, disable animations, power saving, units) | none |
| Additional programs card rows (stopwatch settings, add home widget) | glyph on every row |
| About card sub-headers (License, Privacy, Resources, Watch, Related products) | none; the state triangle is not a member |
| About, Resources and Watch command rows | glyph on every command |
| Lights rows (three launch cards and the shade-shortcut switch) | glyph on every row |
| Program shortcut row (Lights, Stopwatch, Settings) | glyph on every command |
| Dashboard tiles (one tile layout, icon set per tile) | glyph on every tile |
| Permission rows | none; the state indicator is a state mark |
| Music picker rows | none |
| Watch chip lists (counter, onboarding, settings) | none |
| Toolbar menu (help) | one member |

The on-device observation of section 25 is part of the release capture matrix.
