# PACKAGE-VERSIONING - pointer

| Field | Value |
| --- | --- |
| **Id** | `PACKAGE-VERSIONING` |
| **Version** | 0.8, draft (registry, 2026-11-13) |
| **Home** | shared contracts catalog, `package-versioning/` |
| **Owner** | FastMediaSorter Android |
| **Role here** | consumer, Android profile - versionName and versionCode of every package |

What this repository owes:

- Derive versionName and versionCode as the contract says, mechanically, from the product's registered families;
  never hand-bump.
- Rule 3 registers the Tourist families since 0.6 (2026-10-29): phone `com.sza.tourist` band 0..5, watch
  app with the shared id in band 6..9, and watch face `com.sza.tourist.watchface` in its own 0..5 namespace.
  The noLegal edition shares its family's band.
- The registry's product verification row remains pending until the release build and artifact read-back are
  proven. Later amendments through 0.8 register other products and do not change the Tourist bands.
