# INPUT-PARITY - pointer

| Field | Value |
| --- | --- |
| **Id** | `INPUT-PARITY` |
| **Version** | 0.8, draft; read through 0.8 on 2026-11-17 (0.4 in S0016, 2026-10-26; section 3.3 in S0046; 0.5 and 0.6 in S0047; 0.7 on 2026-11-14) |
| **Home** | shared contracts catalog, `input-controls/` |
| **Owner** | shared (column stewards) |
| **Role here** | adopter - touch, hardware keys, gamepad and TV remote |

What this repository owes:

- Every user action reachable by touch, hardware keys, gamepad and TV remote, as the contract's table states,
  from the first screen (S0004) onward - on the phone and on the watch.
- The water flashlight's rule that no wet touch can switch it off is the product's signature and is ported
  exactly (handoff section 3); the hardware-key exit and the touch lock of the watch stay inside the same table.
- 0.3 to 0.4 in one reading (S0016). The amendment adds the shared media-viewer action vocabulary (zoom,
  rotate, frame-step, speed, slideshow, destination-move, thumbnail-panel, random-file, jump-number,
  first/last, step-ten, step-hundred) and the `VIEWER-KEYBOARD` defaults, plus - in `INPUT-CHORD` - physical
  trigger names to the canonical set. This product draws no media viewer and stores no chord: the viewer
  actions name no surface here, and `INPUT-CHORD` is not adopted (the stopwatch's volume-key participant
  switch is an in-window platform shortcut, `INPUT-PARITY` section 1, with its touch equivalent beside it).
  The sections 3.1 vocabulary and the device table this product conforms its screens to are unchanged by 0.4,
  so the shipped bindings carry over; the registry row moves to Reads 0.4 on that audit, and the
  per-screen parity walk stays with the screens' own tickets.
- 0.4 to 0.6 in one reading (S0047, 2026-11-14), from the code, nothing run. Nothing new is owed:
  - 0.5 adds the `help` action, bound to `F1` (item H), and settles which text wins for a viewer (items F and G).
    The phone answers a plain F1 on each window its help map lets ask (`HelpUi.isPlainF1`, `CONTEXT-HELP.md`); the
    two screens whose touch must never be spent wire neither key nor button by design. No media viewer is drawn,
    so the viewer rows bind nothing, and `INPUT-CHORD` stays not adopted.
  - 0.6 adds the rotary crown column and item J (a turn does one thing at a time and is never the only route). The
    watch uses the crown to scroll (`rotaryActionScroll` in `WearListColumn` and `WearActionCloud`) and swallows it
    on the water flashlight, the SOS screen, the stopwatch and the dashboard lock overlay (`rotaryActionSwallow`);
    nothing binds `volume`, `move` or `confirm` to it, and every scrolling list also scrolls by touch.
- 0.7, section 3.3 and items K and L, read 2026-11-14 (S0046; the catalog accepted this product's proposal
  `PROPOSAL-2026-11-13-touch-locked-screens` on 2026-11-13, with rule 3 read the same way for the one screen).
  The water flashlight, on the phone and on the watch, is this product's one touch-locked screen: a permanent
  supported variant of section 3.3, not an exception, with no `until` date, and its exit is the one action exempt
  from section 3.2 rule 1. Read from the code, nothing run:
  - **Watch, held.** `WaterFlashlightExitGate` carries the three pinned constants (`EXIT_HOLD_MS` 1500,
    `STREAK_WINDOW_MS` 2000, `STREAK_PRESSES_TO_LEAVE` 3); the ported `WaterFlashlightExitGateTest` is the
    conformance material the catalog names, and the gate and its test are rows of `docs/port-ledger.jsonl` (see
    `PORT-LEDGER.md`). The boundary vectors of item K.3 are the steward's to generate; none exists yet.
  - **Phone, held (S0058, 2026-11-15).** `WaterFlashlightActivity` routes every event of the six exit keys
    (volume up, down and mute, camera, headset hook, media play/pause) through the ported `WaterFlashlightExitGate`
    (`HOLD_MS` 1500, `STREAK_WINDOW_MS` 2000, `STREAK_EVENTS` 3), the class FastMediaSorter's S4599 introduced: a
    hold of at least 1500 ms, or three presses with the third at most 2000 ms after the first; one release never
    leaves, and `KEYCODE_BACK` is swallowed. This is the first clause of item K.3, which the phone can always offer
    because its volume keys reach the product. The gate and its ported `WaterFlashlightExitGateTest` are rows of
    `docs/port-ledger.jsonl`; the boundary vectors stay the steward's. Read from the code, not built and not run
    until the release. The earlier one-release exit is gone, so the catalog's dated exception can close; the
    catalog's own session closes it, never this repository.
  - **Help, site and Play listing, held (S0059, 2026-11-15).** The help row `water-flashlight` carries `ask: off`;
    the lights help page, the site and the listing copy call it a touch lock and never claim that it protects the
    phone from water. The listing sentence carries "touch lock, not waterproofing" in en, ru and uk
    (S0059, 2026-11-14) and was re-entered in the Play Console as a draft on 2026-11-15, nothing sent for review.
  - **SOS is not a touch-locked screen.** The catalog did not take it in 0.7 and asks for a proposal with its own
    evidence; the SOS screens stay under section 3.2 rule 1.
  - **The registry row (S0047, 2026-11-14; S0058, 2026-11-15).** The consumer row names the water flashlight as a
    permanent variant of section 3.3, not an exception, and recorded the one real difference - the phone's
    single-release exit - as an exception, which carries no end date and no renewal (the catalog's no-deadlines
    rule, 2026-11-16; S0084). S0058 moved the phone to the gate, so nothing remains to except; the catalog's
    session closes the row's exception with this reading as its evidence.
- 0.8, items M and N of the amendment of 2026-11-15, read 2026-11-17 from the code, nothing run. Nothing is owed:
  - Item M reads `INPUT-CHORD` rule 6 for a window that hands its keys to a text control; `INPUT-CHORD` is not
    adopted here, so it binds nothing.
  - Item N (section 3.2 rule 6) binds an action only to a product that offers its function. This product offers no
    search: no screen of the phone or the watch has a search field, and `WeatherRepository.search` has no caller in the
    UI. So `search` is not applicable and owes no `Ctrl+F` and no counterpart on another device; the per-screen parity
    result (section 6, rung 3), when the screens' own tickets write it into the registry row, names `search` that way.
