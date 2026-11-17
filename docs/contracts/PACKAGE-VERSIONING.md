# PACKAGE-VERSIONING - pointer

| Field | Value |
| --- | --- |
| **Id** | `PACKAGE-VERSIONING` |
| **Version** | 0.9, draft (registry, 2026-11-15; read 2026-11-17) |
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
- 0.9 read 2026-11-17, from the code, nothing run: section 9 adds the offset family of rule 3, three FastMediaSorter
  Android rows and the edition label `-<Edition>` of rule 2. Nothing is owed here: every Tourist family has its band,
  so none is an offset family, and neither variant appends a label - `store` and `noLegal` set no `versionNameSuffix`
  (`build-logic/convention/src/main/kotlin/com/sza/tourist/buildlogic/DistributionVariantsConventionPlugin.kt`), so
  the whole versionName is the stamped part that rules 1, 4 and 8 compare.
