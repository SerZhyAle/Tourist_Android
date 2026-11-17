# Unified UI - pointers

| Id | Version read | Home | Role |
| --- | --- | --- | --- |
| UI-SIZING | 1.2 | `ui-sizing/` | consumer |
| BUTTONS | 2.3 | `buttons/` | consumer |
| BOOLEAN-OPTION | 2.2 | `boolean-option/` | consumer |
| COLLAPSIBLE-GROUP | 1.3 | `collapsible-group/` | consumer |
| SETTINGS-NAVIGATION | 2.3 | `settings-navigation/` | consumer |

Read 2026-10-27 at 1.1, 2.0, 2.0, 1.1 and 2.0. The 2.1 amendments of `BUTTONS` and `SETTINGS-NAVIGATION` were read
2026-11-12 (S0040). The Wear OS amendment of 2026-11-13 (`UI-SIZING` 1.2 section 6, `BUTTONS` 2.2, `BOOLEAN-OPTION` 2.1,
`COLLAPSIBLE-GROUP` 1.2) was read 2026-11-14 (S0047), from the code, nothing run. The clarifications of 2026-11-15
(`BOOLEAN-OPTION` 2.2 and `COLLAPSIBLE-GROUP` 1.3 section 8 items B and C - a row, a header set or a child level without
glyphs is conformant only when every sibling is without one, and the state triangle is not the topic glyph;
`SETTINGS-NAVIGATION` 2.2 item E and 2.3 item F) were read 2026-11-15 (S0078): this product's group headers are one set
without topic glyphs, its About command rows all draw a glyph, and 2.3 item F moves the phone settings surface out of
`SETTINGS-NAVIGATION`'s scope (no Wear settings page is drawn and no web client exists, so nothing binds today).
`BUTTONS` 2.3 (section 11, items F and G) was read 2026-11-17 from the code, nothing run: item F reads section 9 for a
Windows toolbar, which this product does not have, and item G only allows a floating command panel to ellipsize a
caption under three conditions, a variant this product does not claim, so nothing is owed. The
contracts bind the screens of the
watch app under a watch profile: the toolkit's chips, buttons and lists on the round display are a permanent variant,
recorded with a review condition in the design record ([UNIFIED_UI.md](../ui/UNIFIED_UI.md), "Watch profile"), not an
expiring exception. Owed by it and settled in that record: the watch draws no collapsible group header
(`COLLAPSIBLE-GROUP` has nothing to bind there); its one boolean option, the counter's extra steps, is a product-drawn
checkbox row and not the toolkit's `ToggleChip`, so the dated exception `BOOLEAN-OPTION` 2.1 section 7 asks for a
toolkit toggle is not owed. The measured watch evidence stays with S0015.

ICON-RENDER 0.26 delegates covered geometry to these contracts; its pointer remains
[ICONOGRAPHY.md](ICONOGRAPHY.md). APP-SETTINGS 0.7 applies only to the reversible settings lifecycle.
WINDOWS-UI and PAGE-STYLE have no applicable product surface.

Implementation and declared variants: [design record](../ui/UNIFIED_UI.md). Migration inventory:
S0015, `PLAN/S0015_unified-ui-contracts/`. Source gate: `tools/ui/check-unified-ui.ps1`. Real-control fixture
and frame-commit runner ship only in debug APKs; `tools/ui/run-ui-contracts.ps1` records the device matrix.

Full conformance remains open: the release-build timing and minimum-platform evidence must
be recorded before the measured adoption gate closes, and the on-target sweeps of M3 are unrecorded (the migration
row, S0015, carries no end date: it stands until it is closed). SETTINGS-NAVIGATION's About-resource item no
longer arises from that contract: 2.3 item F (2026-11-15) moves the Android phone settings surface out of its
scope; a debug measurement is not release conformance.
