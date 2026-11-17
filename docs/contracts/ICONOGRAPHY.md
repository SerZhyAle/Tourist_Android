# Iconography - pointer

| Field | Value |
| --- | --- |
| **Ids** | `ICON-SET` 0.41, `ICON-RENDER` 0.26 (registry; `ICON-SET` read 2026-11-15, S0078; `ICON-RENDER` 0.26 read 2026-11-17) |
| **Home** | shared contracts catalog, `iconography/` |
| **Owner** | FastMediaSorter Android |
| **Role here** | consumer |

What this repository owes:

- One glyph and one name per meaning as `ICON-SET` states, coloured and sized as `ICON-RENDER` states, on
  every surface that draws a contract glyph. The ported screens keep the glyphs they were ported with; the
  usage rows filed by S0004 were accepted as a usage record in `ICON-SET` 0.37. The catalog did not confirm
  seven subject-to-meaning mappings or register the watch heart-rate drawing. Current conformance remains pending.
- `app.help` is drawn by the help button (S0014): the catalog glyph, named "Help (F1)" in the UI language,
  touch target at least 48 dp (`ICON-RENDER` rule 5). The glyph means help and nothing else in this product.
- `ICON-RENDER` 0.15 to 0.24 in one reading (S0016): 0.16 navigation identity inks stay scoped to Windows
  navigation; 0.17 and 0.18 are the Windows pointer-first and web hit-target floors, not Android; 0.19 is a
  Windows dialog-answer exception; 0.20 to 0.24 delegate button-surface rules to `BUTTONS`, group markers to
  `COLLAPSIBLE-GROUP`, settings-destination glyph policy to `SETTINGS-NAVIGATION` and target floors for
  covered components to `UI-SIZING`. The Android 48 dp target floor this product already holds is unchanged;
  the render rules this product renders by (vector geometry at actual size, no raster enlargement, theme
  roles) are unchanged. The button/glyph geometry work on this product's surfaces is migration S0015.
- `ICON-RENDER` 0.26 read 2026-11-17, from the code, nothing run: section 28 reads two items into section 25 rule 2 -
  a toolbar's text action that `BUTTONS` section 2 rule 1 lets be text-only, and a select or input in a toolbar, are
  not counted with the toolbar's glyph commands (I), and a mark of an item's current state, such as a group header's
  triangle, is not a member of a sibling set (J). Both narrow what rule 1 counts, so nothing new is owed; item J is the
  reading this product already made of its group headers (`CollapsibleGroup` draws the triangle and the title only).
  The section 25 walk itself is unchanged and stays owed to S0015 (M3), so the registry row stays `partial`.
- `ICON-SET` 0.41 read 2026-11-15 (S0078): section 27 enters DeviceInfo Android's five System-information meanings as
  `proposed` records with two declared shares; none of the five is drawn by this product, so nothing is owed, and the
  vocabulary-and-exporter step is the reference product's owed work. The section 25 walk stays owed to S0015 (M3):
  a static reading of 2026-11-15 finds the About command rows all drawing a glyph and the group headers drawing none
  (the state triangle is not the topic glyph, `COLLAPSIBLE-GROUP` 1.3), and the definitive per-surface walk is the
  migration row's.
- `ICON-SET` 0.37 to 0.40 and `ICON-RENDER` 0.25 in one reading (S0047, 2026-11-14): 0.38 to 0.40 add names for
  other products' surfaces (`app.behavior`, `action.unarchive`, six `proposed` names of the reference product's
  sibling-set migration); none is drawn here. `ICON-RENDER` 0.25 section 25 is the one item with a claim on this
  product: a sibling set (one menu level, the headers of one page, the rows of one group, list, picker or sheet) draws
  a glyph on every member or on none. The settings rail (two destinations), the About headers and the command panels
  have not been walked against it, so it stays pending with the row, and the walk is owed to the S0015 inventory;
  the contract's own staged-migration rule applies meanwhile.
- `ICON-SET` 0.17 to 0.36 in one reading (S0016): additions are records for other products' surfaces plus
  `app.tour` (0.35) and `action.paste` activated (0.36); none of them names a glyph this product draws, so
  no vocabulary work follows for the shipped surfaces. The one drawing the vocabulary lacked
  (`ic_favorite`, the watch heart-rate tile) is the proposal's registration ask, covered by the usage row
  above. The version carrier `vocabulary.version` (section 5) is read by the owner's exporter, not by this
  product; this product reads no vocabulary file at build or run time.
