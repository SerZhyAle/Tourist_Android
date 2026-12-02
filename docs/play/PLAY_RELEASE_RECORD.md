# Google Play release record (`GOOGLE-PLAY` 0.1 section 4 rung 1)

The product's release document for Google Play, per console app: the signing choice with both fingerprints, the
countries, the internal-testing join link of the first publication, each review batch with its change count and date, and
each verdict with its claims and one carrier ticket per claim. Written by S0079 on 2026-11-15 from the console record of
2026-11-13 (`PLAY_DATA_SAFETY.md` "Console record", `PLAY_LISTING.md` "Console fields") and the owner decisions in
`CLAUDE.md` section 3; kept current by the release that changes any of it (S0027). The machine-read half - the codes used,
the release before, the declared foreground-service types, the target-API floors - is `tools/release/play-history.json`
(rung 2, `tools/release/README.md`). Every console act here is the owner's; the console holds a copy, this file the record.

State on 2026-12-02: `2.61.2021.513` is in review on production (phone `261202151`, Wear OS `261202156`) and on the face's Wear OS production (`261202151`), sent the same day (TOURST-0094). State on 2026-11-17: both console apps exist as drafts; `com.sza.tourist` holds `2.61.1171.702` on its two internal
tracks (phone `261117170`, Wear OS `261117176`, both with the auto-generated license testers list), the watch face holds
`261117170` (`2.61.1171.702`) on its Wear OS internal track, and nothing is
sent for review or released to production; the
release keys exist in `P:\ANDROID\Tourist_credentials` since 2026-11-17 (S0010 Q1): app signing `tourist-app-signing.jks`
alias `tourist`, SHA-256 `3D:95:92:5B:0B:58:C5:CE:D4:5B:84:33:D8:BC:18:8A:84:D5:54:30:E4:74:CE:88:22:20:30:7F:22:77:B3:7A`;
upload `tourist-upload.jks` alias `tourist-upload`, SHA-256
`A9:7E:00:E7:02:59:D4:2D:83:54:B5:F8:3A:DD:30:10:C3:B0:4A:B5:99:72:37:E8:13:6B:1A:8B:7B:A3:4E:CB`. Both are in the console of
both apps since 2026-11-17 (S0054 pass record 8): App signing > Change key replaced the Google-generated keys while nothing
was uploaded, and the console fingerprints equal these two character for character.

## Both apps

| Item | Record |
| --- | --- |
| Account | personal developer account `8446656778368889827`, the account that also publishes FastMediaSorter and DeviceInfo; production opened there without a closed test (rule 14, DeviceInfo 2026-11-15) - re-read in the console before the first production release |
| Signing choice (rules 2, 3) | owner decision 4.2 of 2026-10-02: Play App Signing with this product's **own** key (`tourist-app-signing.jks`, the layout of `tools/release/new-release-keys.ps1`) imported as the app signing key, and a separate upload key (`tourist-upload.jks`) registered in the same save; the same pair for both console apps; noLegal sideload packages carry the app signing key, so Play and sideload builds share one signature |
| Google-generated key (rule 2) | each console app held a Google-generated app signing key from its creation on 2026-11-13; replaced on 2026-11-17 through App signing (now under Protected with Play > Play Store protection > Manage Play app signing) > Change key, with install base 0.0% and every track empty. Replaced keys: `com.sza.tourist` `5E:14:50:00:9A:62:64:16:50:FF:4E:6F:35:F3:B3:17:43:D8:91:53:DC:2D:00:21:21:EC:25:1F:23:38:BB:69`, `com.sza.tourist.watchface` `A2:1B:E3:C2:7C:E0:5A:A4:30:2B:04:B8:EE:62:A0:65:87:8D:83:88:3F:8A:7C:F8:1E:9F:FA:0C:22:BE:B4:8D` |
| Key export (rule 4) | `pepk.jar` on an OpenJDK, or with a signed `bcprov-jdk18on` jar first on the classpath and main class `com.google.wireless.android.vending.developer.signing.tools.extern.export.ExportEncryptedPrivateKeyTool`, flags `--include-cert --rsa-aes-encryption --encryption-key-path=<the console's encryption public key>`; passwords from `keystore.properties`, never printed; attaching the zip and the upload certificate PEM (`keytool -export -rfc`) is the owner's step. Observed 2026-11-17: the console's encryption public key is per app (`com.sza.tourist` SHA-256 `886AFC7B..71B8`, the watch face `70767A72..D1CC`, neither the `0935D8..` key of DeviceInfo), so each app gets its own zip of the same `tourist` key (Oracle JDK 21 with signed BouncyCastle 1.79 first, exit 0, 4370 bytes each); the browser tool attaches the zip and refuses the `.pem`, which the owner attached |
| Target-API floors (rule 8) | read 2026-11-15 at `https://developer.android.com/google/play/requirements/target-sdk`: phone 36, Wear OS 35 (from 2026-08-31); the build targets 36 for phone, watch app and watch face (`gradle/libs.versions.toml`) |
| First-release versionCode (rule 7) | each track's first release of a `PACKAGE-VERSIONING` code shows "significantly higher than your previous version code"; Proceed anyway clears it for that release |
| Bundles kept (rule 5) | the mapping row of the App bundle explorer is never deleted; a released bundle is read back from its "Original file" by its versionCode |
| Release notes (rule 26) | console codes `en-US`, `ru-RU`, `uk` (never `uk-UA`), one block each, 500 characters at most |
| Countries (rule 14) | all countries and regions the console offers for a free app (decided 2026-11-13, S0054 item 7), never narrowed later (canon invariant 2); the production track starts with none, so the selection is made and read back at the first production release; Wear OS production inherits it |

## `com.sza.tourist` - phone and Wear OS app (app `4975092571968022444`, "Tourist: Hiking Kit")

| Item | Record |
| --- | --- |
| App signing key SHA-256 | `3D:95:92:5B:0B:58:C5:CE:D4:5B:84:33:D8:BC:18:8A:84:D5:54:30:E4:74:CE:88:22:20:30:7F:22:77:B3:7A` (console, 2026-11-17, Change key > Export and upload a key from Java keystore); equal to `tourist-app-signing.jks` |
| Upload key SHA-256 | `A9:7E:00:E7:02:59:D4:2D:83:54:B5:F8:3A:DD:30:10:C3:B0:4A:B5:99:72:37:E8:13:6B:1A:8B:7B:A3:4E:CB` (console, registered in the same save, 2026-11-17); equal to `tourist-upload.jks`; still to equal `apksigner verify --print-certs` of the uploaded store APK. The new key showed on the page only at the second reload, about 25 s after Save |
| Foreground-service types (rule 22) | the store phone build declares `mediaPlayback` (the SOS signal, `SosService`) and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` in its source manifest; App content > Foreground service permissions declared `mediaPlayback` on 2026-11-17 (read back same day after `261117170` reached the phone internal testing track: `Media playback` checked, video link `https://drive.google.com/file/d/1hqC-JOmkENcxb5_LEXpl0qD6QOjvjtR_/view?usp=drivesdk`, 83 chars; no Use case / Description / Impact fields offered by the console form); the watch app declares no type |
| Form factors (rule 12) | phone bundle to the phone tracks, watch bundle to the Wear OS tracks (`wear:internal`, `wear:production`); the Wear OS opt-in comes last: Wear OS screenshots in every listing language (uploaded 2026-11-13), a Wear OS bundle on a testing track, then "Opt-in to Wear OS and agree to the review policy" |
| Watch review (rule 24) | proven on the store build at 192 dp and 227 dp round, mid-gesture, before the watch bundle is sent for review (S0064 owner test, S0027 P6) |
| Internal-testing join link (rule 13) | phone: `https://play.google.com/apps/internaltest/4700706941240387025` (recorded 2026-11-17); Wear OS: `https://play.google.com/apps/internaltest/4699010072331038576` (recorded 2026-11-17). Testers: both tracks select "License testers (auto-generated)", 1 address, the owner's account, no address typed (saved and read back 2026-11-17 on the owner's "Сначала тестеры"); after the save the phone track reads "Active", the Wear OS track still "Inactive" |
| Review batches (rule 16) | 2026-12-02, 20 changes (see Review batches) |
| Verdicts (rule 21) | pending |

## `com.sza.tourist.watchface` - watch face (app `4973503680609248842`, "Tourist Watch Face")

| Item | Record |
| --- | --- |
| App signing key SHA-256 | `3D:95:92:5B:0B:58:C5:CE:D4:5B:84:33:D8:BC:18:8A:84:D5:54:30:E4:74:CE:88:22:20:30:7F:22:77:B3:7A` (console, 2026-11-17), the same key as `com.sza.tourist`. The dialog offered "Use the same key as another app in this developer account" with `com.sza.tourist` in its list, but that option has no upload-certificate field, so its save would make the app signing key the upload key (rule 3); on the owner's choice the face took "Export and upload a key from Java keystore" with its own encryption key and the same `upload_certificate.pem` |
| Upload key SHA-256 | `A9:7E:00:E7:02:59:D4:2D:83:54:B5:F8:3A:DD:30:10:C3:B0:4A:B5:99:72:37:E8:13:6B:1A:8B:7B:A3:4E:CB` (console, same save, 2026-11-17); the face's release build is signed with this upload key (`preflight.ps1:327-328`) |
| Foreground-service types | none: the package has no code (`android:hasCode="false"`) |
| Form factor | Wear OS only; its bundle goes to the Wear OS tracks |
| Icons (rule 25) | met (S0080, 2026-11-15): one capture of the real face - the store build, round `Wear_OS_XL_Round` emulator at 480 x 480, interactive mode, clock at the face's `PREVIEW_TIME`, battery unplugged, no user notifications - is the source of every icon: the store icon `docs/play/watchface/icon-512.png`, `docs/play/watchface/feature-graphic-1024x500.png`, the launcher icon `watchface/src/main/res/mipmap-*/ic_watch_face_launcher.png` and the picker preview `watchface/src/main/res/drawable/preview.png` (the capture itself); all four are re-captured and re-rendered together whenever the face changes (`tools/store/render-store-assets.ps1`) |
| Internal-testing join link (rule 13) | Wear OS: `https://play.google.com/apps/internaltest/4698332067225062940` (recorded 2026-11-17). Testers: "License testers (auto-generated)", 1 address, the owner's account, no address typed; after the publish the track reads "Inactive", like the Wear OS track of `com.sza.tourist` |
| Review batches (rule 16) | 2026-12-02, 20 changes, its own batch (rule 1; see Review batches) |
| Verdicts (rule 21) | pending |

## Review batches

One row per submission, per console app, from Publishing overview. Record the date, app, change count and what the batch
carried (versionCode per track, listings, declarations and the opt-in). Include the pending Console changes that an API
commit sends for review.

| Date | App | Changes | Carried |
| --- | --- | --- | --- |
| 2026-12-02 | `com.sza.tourist` | 20 | production `261202151` and `wear:production` `261202156` (`2.61.2021.513`), full rollout, all 178 countries and regions (rest of world); release notes en-US, ru-RU, uk; 10 new listing languages (ar, bn-BD, de-DE, es-419, fr-FR, hi-IN, it-IT, pt-BR, ur, zh-CN) and refreshed en-US/ru-RU/uk descriptions; the identity icon and feature graphic of TOURST-0097 replacing the compass stand-in; Wear OS opt-in and review policy (TOURST-0094, owner go 2026-12-02) |
| 2026-12-02 | `com.sza.tourist.watchface` | 20 | `wear:production` `261202151` (`2.61.2021.513`), full rollout, all 178 countries and regions; release notes en-US, ru-RU, uk; 10 new listing languages; icon, feature graphic and two Wear OS screenshots re-captured from the face (rule 25); Wear OS opt-in (TOURST-0094) |

## Verdicts

One row per verdict: date, app, routing id, the versionCodes it names, each claim, and the carrier ticket of each claim.

| Date | App | Routing id | versionCodes | Claim | Carrier |
| --- | --- | --- | --- | --- | --- |

## Read-back after each release edit (rung 3)

For API releases follow the [release runbook](../../tools/release/README.md#google-play-google-play-07) and keep the evidence
required by `GOOGLE-PLAY` 0.4 section 8E. Record prior accepted artifact evidence, the merged-manifest delta, saved declaration
evidence and authorization before upload. Before commit record the approved batch, app-wide review observation, app and edit
owner, serialization, guard, mode and result. Record a rule 18 fallback refusal and the guard on the held request when used.

After the edit ends, add one row per configured track and versionCode. Keep rollout status, notes languages and any dated API
lifecycle result with the track. Record Publishing overview and Console claims separately, and prove public serving independently
with `tools/release/read-play-public.ps1` and the served artifact. The Console rows below record the 2026-11-17 bootstrap.

| Date | App | Track | versionCode | Review mode | Public page |
| --- | --- | --- | --- | --- | --- |
| 2026-11-17 | `com.sza.tourist` | `internal` (phone) | `261117170` (`2.61.1171.702`) | `console, saved by the owner (Not reviewed)` | - |
| 2026-11-17 | `com.sza.tourist` | `wear:internal` | `261117176` (`2.61.1171.702`) | `console, saved and published on the owner's go "Да, Wear OS internal" (Not reviewed)`; "significantly higher" cleared with Proceed anyway (rule 7); warnings read: no testers, native code without debug symbols | - |
| 2026-11-17 | `com.sza.tourist.watchface` | `wear:internal` | `261117170` (`2.61.1171.702`) | `console, saved and published on the owner's go "Да, все три" (Not reviewed)`; "significantly higher" cleared with Proceed anyway (rule 7), confirmed after the owner's "Нажал Proceed"; no release notes; App content read after the publish: "You're all caught up" | - |
| 2026-12-02 | `com.sza.tourist` | `production` (phone) | `261202151` (`2.61.2021.513`) | `console, saved and sent for review (In review)`; "significantly higher" cleared with Proceed anyway (rule 7); the release dashboard flags a BOOT_COMPLETED receiver path to a restricted foreground-service type (needs attention, not blocking) | - |
| 2026-12-02 | `com.sza.tourist` | `wear:production` | `261202156` (`2.61.2021.513`) | `console, saved and sent for review (In review)`; Proceed anyway (rule 7); warning: native code without debug symbols | - |
| 2026-12-02 | `com.sza.tourist.watchface` | `wear:production` | `261202151` (`2.61.2021.513`) | `console, saved and sent for review (In review)`; Proceed anyway (rule 7) | - |
