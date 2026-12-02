# The product identity folder

`PRODUCT-IDENTITY` 0.6 (TOURST-0097, 2026-11-23). The one picture of Tourist - the same on the phone's home screen, on the
watch, in the status bar, in the Play listing, on the site, in the help and on the family map.

- **The mark** is anchored to the `ICON-SET` glyph `feature.tourist` (the twin-peak mountain with its inner valley cut and
  the sun), over the plate `#2E7D32` (`launcher_background` of the phone and the watch module; the day tone of
  FastMediaSorter's program green, S0096). The base glyph is the shared library's: `glyphs/feature.tourist.svg` is a byte
  copy of the catalog file (`iconography/glyphs/`), pinned by SHA-256 in the generator; it is never redrawn here.
- **Master (`master.svg`):** `master/tourist-mark.svg` - the rich multi-faceted vector master on the 24-unit grid (rule 33:
  defined as code and written by the generator, never edited by hand; `TOURST-0112`), decomposing the exact outer and inner
  contours of `feature.tourist` into 3D shaded/sunlit mountain facets, snow-capped summits, a beveled foundation plinth with
  drop shadow, an inner alpine valley with foreground foothills and a winding golden trail, and a warm layered golden sun
  with corona rings. Every full rendition takes its path data from it: the launcher foregrounds (`main` and `debug`), the
  help and favicon SVG (rule 37), the PNGs (through `tools/identity/svg-path.ps1`) and the splash
  (`tools/ui/generate-splash-brand.ps1` reads it).
- **Small / mono master (`master.small`, `master.mono`):** `master/tourist-mark-small.svg` - the flat 24-unit white
  silhouette of `glyphs/feature.tourist.svg`, written by the generator (`PRODUCT-IDENTITY` section 2, `TOURST-0112`) and
  used for the 24 dp status-bar notification icons (`app.notification`) and the 108 dp adaptive monochrome layers
  (`ic_launcher_monochrome.xml` in `main` and `debug`).
- **Generator:** `pwsh -NoProfile -File tools/identity/build-identity.ps1` - the one command that writes the master, every
  rendition and `identity-manifest.json`; `-Check` proves a rerun changes no byte (rung 3, about 3 s). It runs the store
  renderer and the splash generator itself.
- **Glyphs:** `glyphs/<vocabulary id>.svg` - the other vendored catalog drawings, the glyphs the help pages show before an
  element's name (`CONTEXT-HELP` 0.6 item R; the element's `"glyph"` in `phone/src/main/assets/help/help-map.json`). A glyph is
  vocabulary artwork, not a rendition of the master. A new one is copied by file and pinned in the generator in one edit.
- **Wordmark font:** `font/Manrope-ExtraBold.ttf` - the TrueType the splash slogan contours are baked with
  (`tools/ui/generate-splash-brand.ps1`, TOURST-0117), vendored byte copy with its SIL OFL licence
  (`font/OFL.txt`); no other tree is read.
- **Manifest:** `identity-manifest.json` - written by the generator, never by hand; the reference checker reads it:
  `pwsh -NoProfile -File P:\Contracts\product-identity\reference\Test-ProductIdentity.ps1 -RepoRoot .` (`-Sheet <file.html>`
  lays every rendition side by side).

Surfaces and where they live: the launcher foregrounds (`app.launcher`, `app.wear`), the debug launcher foregrounds
and badged monochrome layers (`phone/src/debug/res/` and `wear/src/debug/res/`, keeping the master mark and plate
unchanged and adding the orange `#F3821D` corner badge disc at `(36.5, 36.5)` dp, radius `4` dp, `TOURST-0113`), the
status-bar icons of both modules (`app.notification`), the splash in each locale (`app.splash`), the Play icon and
feature graphic, the GitHub social preview, the site's identity icon, share image and favicon, the help pages' head
picture and favicon (`help.head`, `web.favicon-svg`, the site copy a row of its own, rule 36) and the family-map card
(`hub.card`, the Play icon). The product has no README picture and no web app manifest; those surfaces are absent.

Not renditions: the watch's `ic_tourist` (the `feature.tourist` glyph on the watch's program list, a ported `ICON-SET`
drawable) and every other in-app glyph (`ICON-SET`). The watch face keeps `GOOGLE-PLAY` rule 25 and `PRODUCT-IDENTITY` rule
4: its icons are captures of the face, listed as `other.watchface-*` rows with their source. The Play screenshots and their
site copies are hand captures of 2026-11-13, listed as `other.*-screenshot` rows (rule 16) until a script takes them
(TOURST-0104, rule 7). The help screenshots are captured by `tools/help/capture-help.ps1` and are on record by that script.

The product has no diagram: README, `docs/`, `site/`, the help sources and the site deck hold none (2026-11-23).

Licence for every picture here: MIT, the owner's own work.
