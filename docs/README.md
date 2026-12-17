# docs - index

- [BOOTSTRAP_HANDOFF.md](BOOTSTRAP_HANDOFF.md) - the starting brief of 2026-10-02: product definition, owner
  decisions, extraction source map, section 6a (staying in step with FastMediaSorter). Written by the
  FastMediaSorter session of its ticket S4070 before this repository's first commit; not edited from this
  repository's sessions. Its open items now live as tickets in `PLAN/`.
- `contracts/` - one pointer per shared contract this product produces, consumes or adopts. Local only
  (`REPO-LAYOUT` 0.12 rule 8, TOURST-0111): a fresh clone carries no copy; the contracts live in the shared
  catalog, cited by id and section.
- `releases/` - the release ledger (`RELEASE-LEDGER` 0.1, S0091): `channels.json` (packages and channels), `builds.json` (last builds per package, flavor and kind), `history.jsonl` (publication events) and rendered `RELEASES.md`, maintained by `tools/harness.ps1 releases/release-ledger`. Local only (`REPO-LAYOUT` 0.12 rule 8, TOURST-0111).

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
  `play/feature-graphic-1024x500.png`, render targets of `tools/store/render-store-assets.ps1`, which
  `tools/identity/build-identity.ps1` runs: the one generator of the product's mark (`PRODUCT-IDENTITY`, TOURST-0097),
  which writes the master and every rendition and lists them in `../assets/identity/identity-manifest.json`
  (`../assets/identity/README.md`). The watch face's
  [listing source](play/PLAY_LISTING_WATCHFACE.md) has its own graphics `play/watchface/icon-512.png` and
  `play/watchface/feature-graphic-1024x500.png`, rendered by the same script's watch-face half from one capture of the
  face `watchface/src/main/res/drawable/preview.png` (`GOOGLE-PLAY` rule 25, S0080).
- `play/screenshots/` - the Play screenshots: `phone/<locale>/` (1080x1920) and `wear/<locale>/` (454x454) currently captured for `en`, `ru`
  and `uk` (plus `watchface/`, 454x454, locale-free), while the 13 Play listing texts (`PLAY_LISTING*.md`, `PLAY_LISTING_WATCHFACE*.md`) cover all 13 portfolio locales and the site falls back to `en` shots until localized release capture. Taken from the release build of the store variant on emulators by
  `tools/store/capture-play-screenshots.ps1` (what it takes: `tools/store/play-shots.json`; synthetic geo fix, no
  account, dark theme) and never edited by hand; a changed screen is captured again at the release. The set of
  2026-11-13 was captured by hand, so the identity manifest keeps its `other.*-screenshot` rows until the script's first
  run replaces it (TOURST-0104).
- `github/social-preview-1280x640.png` - the repository's social preview, a render target of the same script, uploaded
  in the repository settings by the owner.
- `demo/` - the silent product demo (`tourist-demo.mp4`, `tourist-demo-poster.png`, `tourist-demo.gif`), captured from
  the released phone and Wear OS APKs on emulators (TOURST-0012 P7): the MP4 and poster are copied into
  `site/assets/demo/` by `tools/site/build-site.ps1`, and the GIF is linked from `README.md`.
- The hosted privacy pages are hand-written HTML in `site/` (`privacy.html` and `privacy-{ar,bn,de,es,fr,hi,it,pt,ru,uk,ur,zh-Hans}.html`),
  checked by `tools/site/check-site.ps1` and published by `.github/workflows/pages.yml`.

Tickets and the release package plan live in `PLAN/` (overlay B spec home), not under `docs/`.
