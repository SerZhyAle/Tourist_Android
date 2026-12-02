# tools/promotion - the free-promotion sources and their checks (S0012)

The promotion of Tourist is written from one source, [docs/POSITIONING.md](../../docs/POSITIONING.md), and checked here: no other
product's name and no over-claim in any published text, the Play listings inside their limits and in agreement with the source,
honest topics, one contact, no analytics or advertising SDK in a build file. Nothing in this folder sends anything anywhere; the
checkpoint script only reads what a stranger (or the owner's own token) could read.

| What | Where |
| --- | --- |
| The forbidden terms, three scopes, each with a reason | `tools/promotion/forbidden-terms.json` |
| The positioning source: sentence, worksheet, derived fields | `docs/POSITIONING.md` |
| The Play listing sources: title, short and full description across 13 locales | `docs/play/PLAY_LISTING.md` (`-<loc>.md` for `ar`, `bn`, `de`, `es`, `fr`, `hi`, `it`, `pt`, `ru`, `uk`, `ur`, `zh-Hans`); the watch face's 13 in `PLAY_LISTING_WATCHFACE*.md` |
| The research notes (product names allowed here only) and the go ledger | `PLAN/TOURST-0012_free-promotion-campaign/` |

| Script | When | What it holds | Verdict line |
| --- | --- | --- | --- |
| `assert-promotion.ps1` | any edit of the README, a string table, the copy deck, the help prose, a listing, the positioning source or the list; `fast-check.ps1 -Area promo`; the release pre-flight | forbidden terms in published sources and discoverability fields, the listing limits (30, 80, 4000), the GitHub description limit (350), at most twenty valid topics, the one contact `sza@ukr.net`, the Play title, short description and opening sentence agreeing with `docs/POSITIONING.md`, every backticked path of it existing, no analytics or advertising SDK in a build file or manifest | `assert-promotion: PASS (..)` |
| `test-promotion-gate.ps1 [-Group terms\|fields\|build]` | release; after editing the gate or the list | a seeded copy of the real sources with one defect per case (a name in the README, in a page and as a topic, the "alternative to" phrasing, each over-claim and its disclaimer, a ranking word, a promotion word, the limits, the topics, a foreign contact, a disagreeing title, a changed opening sentence, a missing pointer, an SDK, a missing listing, three defects of the list itself); each must be named exactly | `promotion-gate-selftest: PASS (n cases, group ..)` |
| `write-checkpoint.ps1 [-Baseline]` | the first outward step, then at most fourteen days apart while outreach is active | the counters of S0012 section 6 read now into `PLAN/TOURST-0012_free-promotion-campaign/metrics/<date>-checkpoint.md` (`-Baseline`: `-baseline.md`), and the live GitHub description and topics against `docs/POSITIONING.md`; a counter that cannot exist is `not applicable`, a failed read `unreadable (..)`, an owner-held one `unknown (owner-held..)` | `write-checkpoint: wrote .. (n unreadable)` |

`_promotion.ps1` is the shared logic (dot-sourced by the three scripts). Every script exits `0` passed, `1` inspected and defective,
`2` could not verify (`CHECK-VERDICT`), except the checkpoint script, which exits `0` once the file is written; the verdict line is last
on stdout.

## The three scopes of the list

- `published` entries bind every published source: the README, `docs/README.md`, the positioning source, the copy deck, the help
  prose, the pages of `site/`, every string table of phone, wear and watchface, and the three fields of every listing file.
- `fields` entries bind only the discoverability fields: the Play title and short description, the GitHub description, a topic and a
  search phrase. The promotion and price words live here: a plain sentence may say "free weather service", a keyword may not.
- `build` entries bind the build files and manifests: the analytics, crash-reporting and advertising SDKs of S0012 acceptance 9.

An over-claim entry (emergency service, SMS or call, waterproof, certified) carries an `unless` pattern: a match is excused when its
own sentence holds a negation, so "does not replace calling the emergency services" and "not a certified instrument" pass and the
claim itself does not. The disclaimers are the product's own wording (S0012 section 2.1) and must stay writable.

## Retiring a word or a name

Add an entry to `forbidden-terms.json` with its scope, a pattern and a reason of at least four words, and fix every hit in the same
edit. A name read in a later research pass goes into the research notes first, then into the list. The list is the one place in the
tracked tree where other products' names are written besides those notes; it is a gate fixture and never a published source.

## Adding a source or a language

A published source the gate does not list is a hole: add its path rule to `Get-PromotionPublishedPaths` in `_promotion.ps1` in the same
edit that creates it, and a case to `test-promotion-gate.ps1` if it is a new kind of source. An additional interface language adds its
listing file to `Get-PromotionListings` and its row to sections 1.1 and 3.1 of `docs/POSITIONING.md`.
