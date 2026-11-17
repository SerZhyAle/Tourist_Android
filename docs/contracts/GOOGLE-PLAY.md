# GOOGLE-PLAY - pointer

| Field | Value |
| --- | --- |
| **Id** | `GOOGLE-PLAY` |
| **Version** | 0.1, draft (registry, 2026-11-15) |
| **Home** | shared contracts catalog, `google-play/` |
| **Owner** | FastMediaSorter Android |
| **Role here** | producer (P): hands Google Play the signed bundles, the signing key, the track releases, the listings, the App content declarations and the review batches of two console apps - `com.sza.tourist` (phone and Wear OS app, one id) and `com.sza.tourist.watchface` |
| **Read** | 2026-11-15, all 27 rules, against the records, the release tooling and the console record of 2026-11-13 (S0079); no console session, no build, no upload |

What this repository owes:

- **Rung 1, the record:** `docs/play/PLAY_RELEASE_RECORD.md` holds, per console app, the signing choice and both
  fingerprints (rules 2, 3), the countries (14), the internal-testing join link of the first publication (13), every review
  batch with its change count and date (16) and every verdict with its claims and one carrier ticket per claim (21).
- **Rung 2, before a bundle is offered:** the pre-flight's `play-*` rows (`tools/release/check-play-upload.ps1` on the
  universal APK of each bundle, against `tools/release/play-history.json`): versionCode above every used code, phone and
  watch together (6), target API at the floor read that release (8), no reach regression of the required-feature set,
  minSdk or ABIs (9), no undeclared or new foreground-service type (22). The release that uploads updates the history
  file in the same change that records the batch.
- **Rung 3, the read-back:** with no Play Developer API publisher here, the track per versionCode and the review mode are
  read from the console and written to the record (12, 15, 18); the public page after approval is
  `tools/release/read-play-public.ps1` (20).
- **The first publication** follows rules 2-4 (the Google-generated key replaced by the product's own while nothing is
  uploaded, the separate upload key in the same save, `pepk` on an OpenJDK or with a signed BouncyCastle), 7 (Proceed
  anyway), 12 (Wear OS track and opt-in last), 13 (internal testing first, for phone and for Wear OS), 14 (countries
  explicit), 16 (the watch face is its own batch), 22 (the `mediaPlayback` declaration before the first upload), 24 (the
  watch shapes on the store build) and 25 (the watch face's icons from a capture of the face). Carried by S0027, with S0054
  (console steps), S0064 (rule 24 on the store watch) and S0080 (rule 25).
- **Not applicable here:** rule 10's symbol upload (no native code of this product; a library's native code is a
  warning), rule 11 until a first upload shows a recommendation, rule 27 (no API listing publisher: the console's own
  image controls are used).
- A Play refusal no rule predicted, or a rule found wrong, is a proposal beside the contract in the catalog, never a
  workaround in a script here. Open items and their dated exceptions are in the registry (sections 2 and 3).
