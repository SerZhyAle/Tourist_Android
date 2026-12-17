# Play listing - English

The text of the three store fields of `com.sza.tourist` on Google Play. The Russian text is
[PLAY_LISTING-ru.md](PLAY_LISTING-ru.md) and the Ukrainian [PLAY_LISTING-uk.md](PLAY_LISTING-uk.md); the headings are the
console's field names in all three. Limits: title 30 characters, short description 80, full description 4000 (read in
the console on 2026-11-13). Written from the README paragraph and the over-claim rules of S0012 section 2.1: the
listing describes the `store` variant only; SOS sends no SMS and makes no call; the water flashlight is a touch lock, not
waterproofing; the readings are sensor and GNSS readings, not a certified instrument; no other app is named. Store name
"Tourist: Hiking Kit": owner decision of 2026-11-13.

## Title

Tourist: Hiking Kit

## Short description

Compass dashboard, SOS, flashlights and a stopwatch for hikes, phone and watch

## Full description

Tourist puts the tools of a day hike in one app on your phone and your Wear OS watch: a compass dashboard, an SOS signal, a flashlight that stays on in the rain, and a stopwatch for the whole group.

Dashboard
Tourist opens on the dashboard, with quick access to lights, SOS, the stopwatch and settings. A compass hero tile with your heading, then speed, altitude, coordinates, satellites, sunrise and sunset, steps and cadence, the trip distance with the climb and descent, and the weather at your position. With a barometer, the magnetic-field tile shows the air pressure in millibars, and the gyroscope tile draws a 3D phone that turns with yours.

Saved spots, daylight and hike log
Save where you are in one tap - the car, the camp, the trailhead - and follow an arrow back with the distance, on the phone or the watch. The sun tile counts down the daylight left and, during a trip, estimates when to turn back. Keep finished walks in the hike log, and hide or reorder the dashboard tiles.

SOS
One button starts a loud siren and a bright Morse strobe. Started on the phone, the signal also starts on your paired watch, and the other way round, so the people near you can find you. It sends no SMS and makes no call.

Water flashlight
A full-screen light that is a touch lock, not waterproofing: no wet touch can switch it off, so rain, snow or a wet glove leave it on. You switch it off with a deliberate key press.

Screen and camera flashlights
A screen light in any colour, the camera flash as a torch, home screen widgets and a shortcut in the notification shade.

Stopwatch
A stopwatch for several participants with laps and results, music of your choice while it runs, and a home screen widget. On the watch it keeps running as an ongoing activity.

On your watch
The Wear OS app brings the Tourist dashboard with the compass, speed, the trip, steps and the weather from your phone, SOS, the water flashlight and the stopwatch to your wrist, with or without the phone nearby. It includes a Programs Wear OS tile with a shortcut grid to launch Tourist, the water flashlight, SOS and the stopwatch, plus watch face complications: shortcuts for Tourist, the water flashlight, SOS, the stopwatch and Screen off, six configurable watch-face button slots (a kit shortcut, a live hiking reading - sunset/sunrise, barometer, altitude or trip distance - or watch battery, date or next alarm), four standalone live hiking complications for any watch face (sunset/sunrise, barometer, altitude and trip distance), and a clock style data source for the Tourist watch face. The Tourist watch face is a separate package for the watch.

Privacy
The developer receives none of your data: no account, no analytics, no advertising, no tracking. Location is read only while a Tourist screen is open. What you save stays on your phone and your own watch; on its own, only the weather request to the Open-Meteo weather service leaves your devices.

Help is built into every screen of the phone app, offline. Interface languages: English, Arabic, Bengali, Chinese (Simplified), French, German, Hindi, Italian, Portuguese, Russian, Spanish, Ukrainian and Urdu.

## Console fields (2026-11-13)

Entered in the Play Console for `com.sza.tourist` from this file and its two translations: App name, short and full
description in en-US (default), ru-RU and uk. Store settings: category Travel & Local, contact email `sza@ukr.net`,
website `https://serzhyale.github.io/Tourist_Android/` (entered and saved on 2026-11-15 in the owner's signed-in session, S0054 item 4 / DO 3; nothing sent for review). Graphics: `icon-512.png` and `feature-graphic-1024x500.png` beside this file, render targets of
`tools/store/render-store-assets.ps1`; the other languages fall back to them. Screenshots (uploaded the same day): phone 6 and Wear OS 4 per language, en-US,
ru-RU and uk each with its own set from `docs/play/screenshots/` in the order of the file numbers. Form factors:
Wear OS added (of its three steps the Wear screenshots are done; a Wear bundle on a testing track and the
review-policy opt-in wait for the release); Android XR stays Active by Google's default. The watch face app `com.sza.tourist.watchface` has category
Personalization, the same contact and the Wear OS form factor; the source of its listing is
[PLAY_LISTING_WATCHFACE.md](PLAY_LISTING_WATCHFACE.md) and its translations (written 2026-11-14, entered 2026-11-17, see
that file). The App content answers are in [PLAY_DATA_SAFETY.md](PLAY_DATA_SAFETY.md), "Console record". Re-entered
2026-11-15 (S0059): the water flashlight sentence of the full description was replaced with the touch-lock wording of
this file and its two translations in en-US (default), ru-RU and uk, each saved as draft, nothing sent for review.
The rest of the entered full description still reads as entered on 2026-11-13; the uncommitted "On your watch"
paragraph of this file reaches the console only at its next entry.

Compared and re-entered 2026-11-17 (S0054 pass record 8, browser session): App name and short description equalled the
files byte for byte in all three languages, and so did the water flashlight paragraph. The full descriptions differed in
one line each, the "On your watch" paragraph (the Tourist dashboard with the compass, speed, the trip, steps and the
weather), at 1868 / 1906 / 1908 characters. The full description of en-US, ru-RU and uk was replaced from these files.
Read back after the save, the counters are 19 / 78 / 1964 (en-US), 25 / 65 / 1983 (ru-RU) and 25 / 71 / 1988 (uk), and
each field's SHA-256 equals the trimmed section body. Saved through the Review step with the AI asset declaration of
2026-11-17 kept (icon and feature graphic labelled); the listing reads "Ready to send for review". Nothing was sent.
