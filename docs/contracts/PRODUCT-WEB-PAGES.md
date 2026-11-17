# Product web pages family - pointer

| Field | Value |
| --- | --- |
| **Ids** | `PAGE-CONTENT` 1.5, `PAGE-STYLE` 3.10, `SITE-FAMILY-MAP` 1.12 (registry, 2026-11-13) |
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
and every URL of the map answers 200 (S0026). The pages went live 2026-11-14 (commit `ce78efe`); the hub card, the
map row and the links from the other products are S0028, and the product's own row in the catalog map is accepted
and deferred by the decision of 2026-11-15 until the first install channel answers. The product's catalog rows were
normalised 2026-11-15 (S0078): `PAGE-CONTENT` and `PAGE-STYLE` at their current versions, `SITE-FAMILY-MAP` 1.12 with
the deferral recorded.
