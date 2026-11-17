# Product web pages family - pointer

| Field | Value |
| --- | --- |
| **Ids** | `PAGE-CONTENT` 1.5, `PAGE-STYLE` 3.12, `SITE-FAMILY-MAP` 1.13 (read 2026-11-17 against the registry's 1.5, 3.13 and 1.17; the two that stay behind are rows of the README's "Version exceptions") |
| **Home** | shared contracts catalog, `product-web-pages/` |
| **Owner** | sza.od.ua hub |
| **Role here** | adopter - the owner decided on a product site (decision 4.9) |

What this repository owes:

- The privacy pages are hosted. The landing, the guide and the support page in en, ru and uk are rendered by
  `tools/site/build-site.ps1` from the copy deck `tools/site/deck.json` into `site/` (English at the root, `ru/` and
  `uk/` for the others, `PAGE-STYLE` 3.9), and held by `tools/site/check-site.ps1` (canonical, `hreflang`, JSON-LD,
  links, house style, the shipped-fact grep, the footer grid against the deck, the sitemap, the kit hash and the
  generator's staleness check). Measured 2026-11-14 against `PAGE-CONTENT` 1.5, `PAGE-STYLE` 3.10 and
`SITE-FAMILY-MAP` 1.12 in the working tree: the landing carries the seven items of "The landing always carries",
and every URL of the map answers 200 (S0026). The pages went live 2026-11-14 (commit `ce78efe`); the hub card and
the links from the other products are S0028. The product's catalog rows were normalised 2026-11-15 (S0078):
`PAGE-CONTENT` and `PAGE-STYLE` at their current versions, `SITE-FAMILY-MAP` 1.12 with the deferral of this product's
own map row recorded.

Read 2026-11-17 from the pages and the deck, nothing rendered or run:

- **`PAGE-STYLE` 3.11, held.** The amendment binds every per-locale landing: the root forwards only on an explicit
  choice. The root script of `site/index.html` forwards on a valid `lang` or `l` query or a stored `sza-lang` of `ru`
  or `ua` and never reads `navigator.language`.
- **`PAGE-STYLE` 3.12, held.** The kit revision of the header box and of forced colours: `site/assets/sza-kit.css` and
  `phone/src/main/assets/help/sza-kit.css` are the 3.12 file byte for byte (`d7eee0bc..`, re-vendored by the hub on
  2026-11-17, `site/assets/PROVENANCE.txt`), and `site/assets/policy.css` sets no `.brand` start margin to undo.
- **`PAGE-STYLE` 3.13, not met.** The kit revision of the Cyrillic font pair is not re-vendored, and the pages link no
  web font at all, so the section 11 item that Manrope and Golos Text are loaded is unmet. The README's "Version
  exceptions" row names it and its follow-up.
- **`SITE-FAMILY-MAP` 1.13 and 1.17, nothing owed.** 1.13 fills the Windows row's help-index cell and 1.17 makes the
  exchange-server page addresses permanent; no footer grid changes, and no page here links a shared page.
- **`SITE-FAMILY-MAP` 1.15, this product's own row.** The hub entered the row (landing, help index `-`), which ends the
  deferral of 2026-11-15; the footer grid omits its own product, so the row asks nothing of these pages.
- **`SITE-FAMILY-MAP` 1.14 and 1.16, not met.** Rule 1 puts every sibling row in the landing footer: the deck's
  `family` list, from which the grid is rendered, still holds the nine rows of 1.12, without DeviceInfo and
  FastMediaSorter for Web. The README's "Version exceptions" row names it and its follow-up.
