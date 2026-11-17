# CONTEXT-HELP - pointer

| Field | Value |
| --- | --- |
| **Id** | `CONTEXT-HELP` |
| **Version** | 0.5, draft; built in S0014 against 0.1 (2026-10-25), read through 0.4 on 2026-11-14 (S0047), the watch rows of 0.4 built the same day (S0061), 0.5 read 2026-11-17 |
| **Home** | shared contracts catalog, `in-app-help/` |
| **Owner** | shared |
| **Role here** | consumer - F1 and a `?` button on the product's screens and dialogs, a help page for each, a help map and a gate |

What this repository owes:

- **The ask (rules 1 to 3).** F1 on a connected keyboard and the `app.help` button of the top app bar open the
  same help through one resolver; F1 is never a system-wide chord. The `?` only adds to a corner and displaces no
  control. The screens whose touch must never be spent (the water flashlight, the front flashlight) wire neither,
  and the map says why (owner decision of S0014).
- **The answer (rules 5 to 13).** Pages only - the `layer` and `both` forms are not built. Bundled pages in the
  package assets, one per surface per shipped locale, shown in a full-screen dialog over the live screen
  with script off and the network blocked; the screen below keeps its lifecycle, so a running signal, torch
  or stopwatch is never stopped by asking.
- **The map (rule 17).** `phone/src/main/assets/help/help-map.json`, one row per surface, read by the resolver and
  by the gate. Prose in `docs/help/src`, generated pages and screenshots in the assets, tools in `tools/help`
  (README there). Named in `CLAUDE.md`.
- **The gate (rule 19).** `tools/help/check-help.ps1` prints one `CHECK-VERDICT` line; accepted debt lives in
  `docs/help/baseline.json`, which may only fall.
- **Ship together (rule 18).** A change to what a screen shows changes its prose and its capture in the same edit,
  in the locales the author writes; the gate fails on a capture older than the layouts or strings it shows.
- **Not owed:** a first-run tour, single-control tooltips, the site and portal structure. The product's own wording
  is its own; nothing of the contract text is restated here.

0.2 to 0.4 in one reading (S0047, 2026-11-14), from the code and the map, nothing run:

- **0.2, held.** Items A and B: the `inherit` rows (`counter.start`, `stopwatch.music`) carry the button and answer F1
  through the one resolver, and `ask: off` keeps the water and front flashlights (and the water flashlight's start
  dialog) free of both. Item C and rung 2 in its static form (item D) are the gate's: each capture record hashes the
  layouts and strings it showed. Item E: a dialog's button sits in its title row (`HelpUi.dialogTitle`). Items F to H
  concern a help page published on a site: the site carries none (S0057 is the ticket that would publish them).
  Items I and J concern `reference/help.css`: the bundled `help.css` is the catalog's copy of 2026-10-25 with its
  trailing chevron, which item I accepts as a defect owed a catalog revision; the product takes the revised file
  when it lands and draws no layer of its own meanwhile.
- **0.3, closed in code (S0060, 2026-11-14).** Item K: the button opens the top of the help, and F1 pressed while the
  help button has the focus now opens the same place: `HelpResolver.resolveHost` skips the button's own view entries
  (`e-help` stays on the page), so the focused button resolves like its tap. The unit case runs at the release.
- **0.4, closed in code (S0061, 2026-11-14).** Items L and M: a Wear OS app screen is a surface. Phone and watch share
  the application id, so each watch screen has a row in the same map, marked `app: wear`, that is `inherit` from the phone
  surface of the same program (a confirmation dialog is `none` with its reason), and that surface's page names the
  screen in an `e-watch` entry with the watch's own string, in en, ru and uk. The watch shows no page, carries no button and
  answers no key; the screens whose touch must never be spent (the water flashlight, SOS, the dashboard lock) keep
  `ask: off` with their reason. The gate enumerates the watch surfaces from the wear source, so a watch screen without a
  row fails it, and it fails a page entry that lacks the watch string of its row. The earlier line "not owed: the
  watch" followed the 0.1 wording and no longer holds. Item N (DeviceInfo joins the consumers) and item O (the id is
  `CONTEXT-HELP`; this pointer already cites it so) owe nothing.

0.5 read 2026-11-17, from the map and the resolver, nothing run. Item P lets a surface whose help is organised per page
(a `pages` row in the map) open the anchor of the page on screen from the button and from F1 alike. Nothing is owed:
`phone/src/main/assets/help/help-map.json` holds no `pages` row, so every surface is unchanged by it, and the resolver
keeps opening the top of the surface's help, which item P keeps within item K.

Adoption state is recorded in the catalog registry (row `CONTEXT-HELP`, Tourist Android): the row read `partial 0.4`
while S0061 and S0060 were open; both are closed in code, and the product's own sync ticket (S0078, 2026-11-15) moved
the row to `0.4` with a fresh verification date. The release rungs (the resolver unit case and the device F1 walk) and
a person's walk stay open and are named in the row.
