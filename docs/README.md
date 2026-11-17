# docs - index

- [BOOTSTRAP_HANDOFF.md](BOOTSTRAP_HANDOFF.md) - the starting brief of 2026-10-02: product definition, owner
  decisions, extraction source map, section 6a (staying in step with FastMediaSorter). Written by the
  FastMediaSorter session of its ticket S4070 before this repository's first commit; not edited from this
  repository's sessions. Its open items now live as tickets in `PLAN/`.
- [contracts/](contracts/README.md) - one pointer per shared contract this product produces, consumes or adopts.

- [kit-parity.jsonl](kit-parity.jsonl) - the kit parity map (S0051): one row per FastMediaSorter feature record inside the
  kit scope - present, absent-by-design or gap - with [kit-parity-scope.json](kit-parity-scope.json) saying which
  records need a row and why each exclusion stands; read and written by [tools/parity](../tools/parity/README.md).
- [port-scope.json](port-scope.json) - the port scope (S0052): the FastMediaSorter source the kit draws from, as include globs
  and exclusions with a reason each, so that `tools/port-ledger/check-drift.ps1` reports a file added there after the port
  (`NEW SOURCE`); read by [tools/port-ledger](../tools/port-ledger/README.md), exclusions written by `exclude-source.ps1`.
- [POSITIONING.md](POSITIONING.md) - the positioning source (S0012): what the product is in one sentence, the worksheet of
  canon PROMOTION.md section 2, and the derived fields (Play title and short description, GitHub description and topics,
  search phrases) that the listing, the repository and the landing are written from; held by
  [tools/promotion](../tools/promotion/README.md).
- [UI design](ui/UNIFIED_UI.md) - product profiles, command/boolean/group choices, settings and resources.
- [play/](play/PLAY_LISTING.md) - Google Play: the listing texts ([en](play/PLAY_LISTING.md),
  [ru](play/PLAY_LISTING-ru.md), [uk](play/PLAY_LISTING-uk.md)), the App content, Data safety and IARC answers with the
  console record ([PLAY_DATA_SAFETY.md](play/PLAY_DATA_SAFETY.md)), and the graphics `play/icon-512.png` and
  `play/feature-graphic-1024x500.png`, render targets of `tools/store/render-store-assets.ps1`. The watch face's
  [listing source](play/PLAY_LISTING_WATCHFACE.md) has its own graphics `play/watchface/icon-512.png` and
  `play/watchface/feature-graphic-1024x500.png`, rendered by the same script's watch-face half from one capture of the
  face `watchface/src/main/res/drawable/preview.png` (`GOOGLE-PLAY` rule 25, S0080).
- `play/screenshots/` - the Play screenshots: `phone/<locale>/` (1080x1920) and `wear/<locale>/` (454x454) for en, ru
  and uk, and `watchface/` (454x454, locale-free). Emulator captures of the store variant of 2026-11-13 with a London
  geo fix and no account; not render targets, so a changed screen is captured again.
- `github/social-preview-1280x640.png` - the repository's social preview, a render target of the same script, uploaded
  in the repository settings by the owner.
- The hosted privacy pages are hand-written HTML in `site/` (`privacy.html`, `privacy-ru.html`, `privacy-uk.html`),
  checked by `tools/site/check-site.ps1` and published by `.github/workflows/pages.yml`.

Tickets and the release package plan live in `PLAN/` (overlay B spec home), not under `docs/`.
