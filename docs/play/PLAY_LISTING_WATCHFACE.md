# Play listing - watch face, English

The text of the three store fields of `com.sza.tourist.watchface` on Google Play. The Russian text is
[PLAY_LISTING_WATCHFACE-ru.md](PLAY_LISTING_WATCHFACE-ru.md) and the Ukrainian
[PLAY_LISTING_WATCHFACE-uk.md](PLAY_LISTING_WATCHFACE-uk.md); the headings are the console's field names in all three.
Limits: title 30 characters, short description 80, full description 4000 (read in the console on 2026-11-13). Written
from the face itself (`watchface/src/main/res/raw/watchface.xml`, `watchface/src/main/AndroidManifest.xml`, `gradle/libs.versions.toml`
`min-sdk-watchface`) and the over-claim rules of S0012 section 2.1: only what the face draws and does in the package
that ships is said; the face has no code, no permission and no network access; what the buttons and the clock style do
with the Tourist app is promised only as far as this text says. Store name "Tourist Watch Face": owner decision of
2026-11-13. Updated 2026-12-07 (TOURST-0154).

## Title

Tourist Watch Face

## Short description

Big digital time, waves that move with your wrist, six slots and a battery bar

## Full description

Tourist Watch Face is a digital watch face for Wear OS 6 and newer, the companion of the Tourist hiking kit: a large time in the middle, the date beneath it, and a dark blue sea of waves and drifting dots behind them.

Time and date
Big digits that fill the face, with the weekday, the day and the month beneath them.

Waves and dots
Four lines of waves sweep slowly across the face and a field of small dots drifts over them. Tilt your wrist and the dots shift, each layer by its own amount, so the face has depth. The direction of the drift changes every hour.

Always-on
In the always-on mode the face dims to the outline of the time and the date and one thin wave line, to spare the battery.

Battery bar
A thin bar above the time shows the charge of your watch: white, amber at 25 percent and below, red at 10 percent and below, and green with a bright contour while the watch charges. A matching thin bar beneath the time shows the charge of your paired phone when connected to the Tourist app on your phone.

Six buttons
Six round slots, two above the time and four along the lower arc, work as buttons. With the Tourist app on your watch, a new face starts with the battery slot, the date and your next alarm in three of them and Screen off in the top right one. When assigned to Battery, the slot shows your watch and paired phone battery percentages stacked (or -- when phone data is unavailable) and opens the battery runtime screen on tap. Choose what each button shows in Tourist Settings on your phone - a Tourist program, a live hiking reading (sunset or sunrise, barometer, altitude or trip distance), a system value or a system screen, or nothing - or pick providers yourself in the watch face editor of your watch. A slot with nothing chosen draws nothing.

Clock style
In Tourist Settings on your phone choose the typeface of the time from 20 fonts, show the seconds and set the color family of the waves. The Tourist app on your watch repeats the wave colors behind its own screens.

Opens Tourist
A tap on the time and the date opens the Tourist app on the watch, when it is installed.

Privacy
The watch face contains no code, asks for no permission, and collects and sends nothing.

## Console fields (entered 2026-11-17)

Entered 2026-11-17 (S0054 DO 1, browser session on the owner's order): the default listing en-US had the App name only;
short and full description entered, ru-RU and uk added through Manage languages and filled. Read back after the save,
counters and SHA-256 of each field equal to the trimmed section bodies of the three files: 18 / 78 / 1341 (en-US),
18 / 73 / 1312 (ru-RU), 18 / 77 / 1310 (uk). The ru and uk full descriptions measure one character less than the 1313 and
1311 recorded on 2026-11-14; the files were last written 2026-11-14 05:29, and the console counts the files as they are.
Graphics: `watchface/icon-512.png` and `watchface/feature-graphic-1024x500.png` (S0080 captures), one upload each. Wear
OS screenshots: `01_watch_face.png`, `02_watch_face_ambient.png`, in that order, 2 of 8, in the Wear OS section (no phone
screenshot); ru-RU and uk show the en-US graphics and screenshots greyed, the console's fallback for a language without
its own graphics. AI asset declaration: "Don't label assets" (the owner's answer of 2026-11-17: all four images are
captures of the face). Saved through the Review step; the listing reads "Ready to send for review". Nothing was sent.

For `com.sza.tourist.watchface` (app `4973503680609248842`): App name, short and full description in en-US (default),
ru-RU and uk from this file and its two translations. Store settings are already saved: category Personalization,
contact email `sza@ukr.net`, website `https://serzhyale.github.io/Tourist_Android/` (entered and saved on 2026-11-15 in the owner's signed-in session, S0054 item 4 / DO 3; nothing sent for review). Graphics: `watchface/icon-512.png` and `watchface/feature-graphic-1024x500.png` of this folder, the face's own pair - render targets of
the watch-face half of `tools/store/render-store-assets.ps1`, made from one capture of the real face (S0080,
`GOOGLE-PLAY` rule 25: never the main app's compass pair, which the review would reject as not representing the face);
the feature graphic carries the product name only, so one file serves every listing language. Screenshots: Wear OS, 1:1,
`docs/play/screenshots/watchface/01_watch_face.png` (454 x 454, the interactive face) and `02_watch_face_ambient.png`
(454 x 454, the always-on face), the same two for every language. The App content answers are in
[PLAY_DATA_SAFETY.md](PLAY_DATA_SAFETY.md), "Console record"; the console holds a copy of this text, never the master. The full description above was edited on 2026-12-02
(TOURST-0133); the console still holds the text entered on 2026-11-17 until the next listing entry, and the counters above
describe that earlier entry.
