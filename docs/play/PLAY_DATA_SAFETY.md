# Play Console - Data safety, App content and the content rating (S0027 P2)

Source of truth for the **App content answers** of Tourist on Google Play: Data safety, the health, ads, government,
financial and sign-in declarations, the target audience and the IARC questionnaire, for the two Play apps
`com.sza.tourist` (the phone app and the Wear OS app, one application id) and `com.sza.tourist.watchface` (the watch
face). The forms live only in the web console: the Play Developer API has no endpoint for them. Decide **here**, then
answer in the console; never decide inside the console.

Reconciled on 2026-11-13 against the tree of that day, the `store` variant of `phone` and `wear` and the `watchface`
module: the source manifests (`phone/src/main/AndroidManifest.xml`, `wear/src/main/AndroidManifest.xml`,
`wear/src/store/AndroidManifest.xml`, `watchface/src/main/AndroidManifest.xml`), the network code
(`phone/.../data/weather/OpenMeteoWeatherProvider.kt`) and `gradle/libs.versions.toml`. The merged release manifests are
read again at the release (S0027 P1). When a later ticket changes what the build stores or sends, this file, the
privacy pages `site/privacy*.html` and the permission list change in the same edit (canon invariant 14). Re-read on
2026-11-14 for S0064: the `store` watch carries the Tourist dashboard with the location pair and `ACTIVITY_RECOGNITION`
from `wear/src/main/AndroidManifest.xml`, and `wear/src/store/AndroidManifest.xml` removes `BODY_SENSORS` and
`health.READ_HEART_RATE` (owner, 2026-11-14: the dashboard without its heart-rate and body-temperature readings).

## The set that must say the same thing

- the privacy pages `site/privacy.html`, `site/privacy-ru.html`, `site/privacy-uk.html`
  (`https://serzhyale.github.io/Tourist_Android/privacy.html`), hand-written, section 5 the permission table;
- the store manifests named above;
- the listing texts [PLAY_LISTING.md](PLAY_LISTING.md) and their translations.

## What leaves the device, to whom, and the decision

The reading of Google's definitions (`https://support.google.com/googleplay/android-developer/answer/10787469`, re-read
on the day the form is answered): "collect" means transmitting data from the app off the user's device; "sharing" means
transferring user data to a third party, except to a service provider that processes it on the developer's behalf and
except a transfer the user starts by a specific action; data processed only on the device is not disclosed.

| Flow | What leaves the device | To whom | Decision |
| --- | --- | --- | --- |
| Weather at the current fix (phone) | the fix's latitude and longitude (precise with the fine grant, approximate with an approximate-only grant), temperature unit, time-zone mode | Open-Meteo `api.open-meteo.com` | **Declared**: Location, Precise location and Approximate location - collected, not shared (Open-Meteo answers the app's request as its weather provider), processed ephemerally, optional, App functionality |
| Place search for the weather (phone) | the typed place name and the app language | Open-Meteo `geocoding-api.open-meteo.com` | **Declared**: App activity, In-app search history - collected, not shared, processed ephemerally, optional, App functionality |
| Map, Share coordinates (phone) | the coordinates as an intent to the maps app or the share sheet | the app the user picks | Not declared: a transfer on a specific user-initiated action |
| Weather for the watch dashboard | the watch's latitude and longitude, as a Data Layer item to the paired phone, which sends the "Weather at the current fix" request for it | the user's own paired phone, then Open-Meteo | **Declared** under the weather row: the same Precise location and Approximate location answer; the watch-to-phone leg is between the user's own devices |
| SOS start and stop, shared settings | Data Layer messages and data items under `/tourist/` | the user's own paired watch or phone, through Google Play services | Not declared: between the user's own devices; nothing reaches the developer |
| Steps and cadence (phone and watch `ACTIVITY_RECOGNITION`), compass, barometer, gyroscope | nothing: read and shown on the device; the store watch reads no heart rate and no body temperature | nobody | Nothing to declare |
| Camera (`CAMERA`) | nothing: the torch is switched, no frame is read | nobody | Nothing to declare |
| Stopwatch track (`READ_MEDIA_AUDIO`) | nothing: the file is played on the device | nobody | Nothing to declare |
| Diagnostic ZIP (Settings, About) | build and platform values, written to a place the user picks in the system file picker | wherever the user saves it | Not declared: user-initiated, no location or user text in it |
| Analytics, crash reports, advertising | nothing: none in the build, no `AD_ID`, no Firebase | nobody | Nothing to declare |
| Saved spots (name, coordinates, altitude, time) | Data Layer items between the phone and the watch; an intent only when the user opens or shares a spot | the user's own paired watch or phone | Not declared: between the user's own devices or user-initiated; nothing reaches the developer |
| Hike log and watch walk summaries (no coordinates) | a watch walk is passed to the paired phone; a share or file export only on the user's action | the user's own paired phone, or the app the user picks | Not declared: same reading |
| Watch app (store) and watch face | the watch has no `INTERNET` and reads no body sensor; its location leaves as the watch weather request and inside saved spots sent to the paired phone; the face has no code | nobody | Nothing beyond the weather row |

Re-read on 2026-12-17 for TOURST-0218 (saved spots, daylight countdown, hike log, tile customisation, live hiking
complications): `android:allowBackup="false"` in the phone and watch manifests, so saved places stay on the user's
devices; the uncommitted manifest changes add only the `BIND_COMPLICATION_PROVIDER` service guard, no
`uses-permission`; the Data safety answers below do not change. The 13 privacy pages gained a "saved spots and walks"
item in section 3 (dated 2026-12-17) and reach the public site with the next Pages deploy. The merged release manifests
are still read at the release.

Owner decision of 2026-11-13: declare by the facts ("strictly by the facts"), not the FastMediaSorter production answer
("no data collected"), because Tourist sends the exact fix while FastMediaSorter sends a coordinate quantized to a map
tile.

## The answers - `com.sza.tourist`

| Item | Answer |
| --- | --- |
| Privacy policy | `https://serzhyale.github.io/Tourist_Android/privacy.html` |
| Sign in details | No - no part of the app is restricted (owner decision of 2026-11-13, the answer FastMediaSorter gives in production) |
| Ads | No |
| Advertising ID | No - no `AD_ID`, ads, Firebase or analytics in the manifests or `gradle/libs.versions.toml` |
| Government apps | No |
| Financial features | My app doesn't provide any financial features |
| Health apps | Activity and fitness - the steps and cadence tiles of the phone and watch dashboards (`ACTIVITY_RECOGNITION`; phone in both variants, owner decision 4.3 of 2026-10-23; store watch since S0064, owner 2026-11-14); the store watch declares no body-sensor permission (`BODY_SENSORS` and `health.READ_HEART_RATE` removed) and reads no heart rate |
| Target audience | 18 and over (owner decision of 2026-11-13) |
| Data safety - collects or shares | Yes |
| Data safety - encrypted in transit | Yes (HTTPS to Open-Meteo) |
| Data safety - account creation | My app does not allow users to create an account |
| Data safety - deletion request | No: nothing is stored off the device by the developer; the request is processed ephemerally by Open-Meteo |
| Data safety - data types | Location: Precise location and Approximate location; App activity: In-app search history - each collected, not shared, processed ephemerally, optional (the user can deny location and need not search), purpose App functionality |
| Content rating | fresh IARC questionnaire, category All Other App Types, contact `sza@ukr.net`, every answer No (below) |

Updated 2026-11-16 (S0085, the approximate-location port): with an approximate-only grant the dashboard now
works and its weather request sends approximate coordinates, so the Data safety location answer is "Precise
location and Approximate location" in this record. Entered in the console on 2026-11-19 (S0054 pass 14, below):
Approximate location added beside Precise location with the same answer, saved, not yet sent for review.

## The answers - `com.sza.tourist.watchface`

| Item | Answer |
| --- | --- |
| Privacy policy | the same page |
| Sign in details | No |
| Ads, Advertising ID, Government, Financial, Health | No / none - the package has no code (`android:hasCode="false"`), no permission and no network access |
| Target audience | 13-15, 16-17, 18 and over (owner decision of 2026-11-13) |
| Data safety | No data collected, no data shared |
| Content rating | fresh IARC questionnaire, category All Other App Types, every answer No |

## IARC answers, both apps

Answered by the facts (owner decision of 2026-11-13); a fresh questionnaire per app, never a copied rating id (canon
invariant 15).

| Section | Answer and the fact behind it |
| --- | --- |
| Downloaded app | ratings-relevant content in the package: No - instruments, lights, a signal and a stopwatch |
| User content sharing | users interact or exchange content: No - SOS and the Data Layer reach only the user's own paired device |
| Online content | content outside the package: No - the app fetches weather numbers, not media or third-party content |
| Age-restricted products | No |
| Miscellaneous | location sharing with other users: No (Share hands text to an app the user picks; the app shares nothing with other users itself); digital purchases: No; cash rewards or NFTs: No; web browser or search engine: No (the place search finds weather places only); news or educational: No |

## Fine location declaration - `com.sza.tourist` (S0036 A1, deadline 2027-01-27)

For the `store` package, phone and watch: both declare `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION` and no
background location (S0036 section 2.2; the watch since S0064, owner 2026-11-14); the watch face has none. The text
below is what the console's fine location declaration says, written 2026-11-14 from the S0036 A1 draft with the sentence
S0054 item 6 requires: the fix's latitude and longitude go to Open-Meteo. It agrees with the "Weather at the current fix"
row above, the Data safety answer (precise and approximate location, collected, not shared, ephemeral, App functionality) and section 5
of the privacy pages. The restricted-permission change announced 2026-10-29 (Play Console Help answers 18100766 and
16909972; canon SECURITY_AND_PRIVACY section 3; verified for this tree 2026-11-16 by S0083) requires, from 2027-01-27,
a declaration that coarse location and the Android location button are insufficient for the fine location the dashboard's
precise-only readings need: the sentence below is that declaration, written for the phone and the store watch, and no other restricted
permission is declared anywhere in this tree (S0083 acceptance 2 and 3). Entered by the owner or on the owner's order
in the console; the console holds a copy, never the master. Updated in the repository 2026-11-16 (S0085, the
approximate-location port): the dashboard now works with approximate location, so the declaration no longer claims
approximate location cannot provide the dashboard as a whole, only its precise-only readings; the console holds the
2026-11-14 text until the owner re-enters this one before the next submission (S0054).

> Tourist shows a hiker's live position, speed, altitude and the satellites the phone or the watch receives while a Tourist screen is open. Approximate location and the one-time location button keep the dashboard working for a single approximate fix; the satellites, the sun times and the sharp continuous position, speed and altitude readings cannot be provided by them and need a continuous precise fix. Location is read only while a Tourist screen is open and never in the background. The latitude and longitude of the fix (on the watch, handed to the paired phone first) are sent over HTTPS to the Open-Meteo weather service to fetch the forecast for the place, and nowhere else; the developer receives no location data.

## Foreground service declaration - `com.sza.tourist` (`GOOGLE-PLAY` rule 22)

App content > Foreground service permissions. The `store` phone package declares one foreground-service type,
`mediaPlayback`, on `SosService` (`phone/src/main/AndroidManifest.xml`, with `FOREGROUND_SERVICE_MEDIA_PLAYBACK`): the SOS
signal - a siren on the alarm stream, the torch strobe, or both - keeps sounding when the screen goes off or the app leaves the
screen, shows an ongoing notification with a Stop action, and stops itself after 30 minutes. The store watch app and the
watch face declare no type. Before an API upload, compare the merged release manifest with the previous release and save and
confirm required declarations in App content outside any edit (`GOOGLE-PLAY` 0.4 section 8C). Record the saved types and date
in `tools/release/play-history.json` for the `play-fgs` check. If the declaration form is unavailable or the save fails, stop before
API upload. The historical Console observation below concerns the accepted 2026-11-17 phone artifact.

| Field | Answer |
| --- | --- |
| Type | Media playback |
| Use case | audio playback that continues when the app is not on screen (pick the console's closest entry) |
| Description | Tourist plays an SOS distress signal - a siren, the camera torch flashing, or both - started by the user on the SOS screen or from the paired watch. It keeps sounding when the screen turns off or the phone is put away, so that someone nearby can find the user. An ongoing notification shows while it plays and its Stop action ends it; the signal also stops by itself after 30 minutes. |
| Impact if interrupted | The distress signal stops while the user may still need to be found; the user starts it again from the SOS screen. |
| Video | start SOS on the phone, turn the screen off, the signal continues; open the notification, Stop ends it (recorded by the owner if the console asks for one) |

## Console record (2026-11-13)

Filled in the owner's personal developer account (8446656778368889827) on the owner's order, with the owner's yes of the
same day for each one-way step (the package names, Free, the Developer Program Policies, the US export laws, the IARC
terms of use). Nothing is uploaded, nothing is sent for review.

### `com.sza.tourist` (app 4975092571968022444, "Tourist: Hiking Kit")

| Item | State | Answer |
| --- | --- | --- |
| Privacy policy | saved | `https://serzhyale.github.io/Tourist_Android/privacy.html` (answered 200 the same day) |
| Sign in details | saved | No - no part restricted |
| Ads | saved | No |
| Advertising ID | saved | No |
| Government apps | saved | No |
| Financial features | saved | My app doesn't provide any financial features |
| Health apps | saved | Activity and fitness; no regional requirement asked |
| Target audience | saved | 18 and over |
| Data safety | saved | collects or shares: Yes; encrypted in transit: Yes; account creation: "My app does not allow users to create an account", login with outside accounts: No; deletion request: No. Location - Precise location and App activity - In-app search history: collected, not shared, processed ephemerally, users can choose, App functionality. The store preview reads "No data collection declared / No data shared with third parties": Play does not show ephemerally processed data on the listing |
| Content rating | saved, fresh IARC questionnaire | category All Other App Types, contact `sza@ukr.net`, every answer No (the table above). Ratings: ESRB Everyone, PEGI 3, USK all ages, ClassInd all ages, IARC generic 3+, Google Play Russia and South Korea 3+ |

Overview after these: "You're all caught up" (re-checked 2026-11-15: Need attention was empty, Actioned held the 10 declarations above, and the location and foreground-service forms were absent).

Console record (2026-11-17, after saving `261117170` / `2.61.1171.702` to the phone internal testing track):
- **Foreground service permissions** (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`): surfaced in Need attention, filled, saved, and read back under Actioned (`Last edited: Nov 17, 2026`). Task checked: `Media playback` (`Show picture in picture` and `Other` unchecked). Video link: `https://drive.google.com/file/d/1hqC-JOmkENcxb5_LEXpl0qD6QOjvjtR_/view?usp=drivesdk` (`83` chars). The console form offered no Use case, Description, or Impact if interrupted fields for `Media playback`.
- **Location permissions** (`ACCESS_FINE_LOCATION`, S0036 A1, deadline `2027-01-27`): checked after reload of App content (`10` Actioned, `1` Need attention: `Health apps` untouched): `Location permissions` did not appear in either Need attention or Actioned. The `722`-char text above remains ready in this file if Play Console surfaces it later. Re-read the same day at about 18:00: still absent from App content, and Policy status shows nothing until the app has been reviewed. No other console page offers the fine location form yet, so the declaration stays open, with its Play deadline of `2027-01-27`.
- **Health apps** (`ACTIVITY_RECOGNITION`): the 2026-11-13 answer no longer covered the uploaded bundle, and the item came back in Need attention. The form has three steps:
  - Health features in your app: Activity and fitness.
  - Health data permissions: one item, Activity recognition, which asks for a description of the permission's use. The text below was entered and saved; the read-back shows 648 of 10000 characters, SHA-256 `8774e478..51b6de`, equal to the text below, and "1/1 permission completed".
  - Regional requirements: "Currently, you're not required to provide any regional requirements".

  Saved on 2026-11-17 at the owner's explicit go ("Разреши явно"). Nothing was sent for review: the "Go to Publishing overview?" dialog was answered "Not now". App content now reads "You're all caught up".

  > Tourist is a hiking kit. Its dashboard, on the phone and on the paired Wear OS watch, shows a step count and the walking cadence (steps per minute) among its tiles. Both come from the device's built-in step counter sensor (TYPE_STEP_COUNTER), which Android delivers only to an app that holds the ACTIVITY_RECOGNITION permission. The sensor is read only while a dashboard screen is open. The readings are shown on the same device and stay on it: they are not sent to the developer or to any third party, and the app has no account, no analytics and no server of its own. Tourist does not use Health Connect and reads no other health or fitness data.

Console record (2026-11-19, S0054 pass 14, on the owner's order "произведи всё сам в хроме"):
- **Data safety:** Data types > Location now holds Approximate location and Precise location. Approximate location answered as
  Precise location is: collected, not shared, processed ephemerally, users can choose, App functionality; both rows read
  "Completed", App activity unchanged (In-app search history). Saved; the Publishing overview lists it under "Changes not yet
  submitted for review" ("Submit 1 change for review"). Not sent: the owner chose to send nothing in this session. The
  store preview still reads "No data collection declared / No data shared with third parties" (ephemeral data is not shown).
- **Location permissions:** still absent from App content (Need attention empty, 11 Actioned, none of them location) and Policy
  status reads "No issues found"; the 722-character text above stays ready, deadline `2027-01-27`.

Console record (2026-12-05, S0054, entered in the owner's Chrome on the owner's go of the same day):
- **Location permissions:** surfaced in Need attention (`ACCESS_FINE_LOCATION`; the console shows the compliance deadline as
  Jan 28, 2027). Use case ticked: `Live tracking` alone (Play Help answer 17033915: continuous real-time monitoring and display
  of location). Precise location reason: the 722-character text above, field value SHA-256 prefix `921e2d06268ce527`, equal to
  the block above. Saved; App content then read "You're all caught up". Nothing was sent for review: the "Go to Publishing
  overview?" dialog was answered "Not now", and the change sits under "Changes not yet submitted for review".
- **Review state:** the Publishing overview of both apps still lists the production batch of 2026-12-02 under "Changes in
  review" (managed publishing on).

### `com.sza.tourist.watchface` (app 4973503680609248842, "Tourist Watch Face")

Every App content item saved ("You're all caught up"): privacy policy as above; Sign in details No; ads No; advertising
ID No; government No; financial none; health none; target audience 13-15, 16-17, 18 and over; Data safety "no data
collected, no data shared"; IARC All Other App Types, every answer No: ESRB Everyone, ClassInd all ages (the same
authority set as the main app).

- **IARC Live Rating Notice (2026-12-11, 19:57 UTC):** Global Rating ID (IARC Certificate ID) `8cddbbc1-170a-8b9b-86e0-3fd7caf4ec90`, Product Title "Tourist Watch Face", Company "S.Z.A.", Storefront Google Play; ratings generated from the questionnaire are now live.
