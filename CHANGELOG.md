# Changelog

All notable changes to Tourist for Android will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to the `PACKAGE-VERSIONING` contract.

## [Unreleased]

### Added
- Saved spots, phone and watch: save your position in one tap and follow a return arrow with the distance; the list is shared between your phone and paired watch.
- Sun tile: daylight countdown, last light and, during a trip, a turn-back time estimate.
- Hike log: save a walk when you reset the trip and keep, review or share it.
- Dashboard tiles can be hidden, reordered and set from presets.
- Live hiking readings (sunset or sunrise, barometer, altitude, trip distance) as watch face complications.
- Watch face: the Tourist emblem between the top two slots.

### Changed
- Stopwatch, phone and watch: the Start/Lap and Stop/Reset buttons are as large as each participant's area allows, and both have the same height.

### Fixed
- Watch: the SOS screen shows a scroll bar while you scroll it.
- Dashboard, phone: the tiles have dark backgrounds in the dark theme, so their text is readable.
- Trip, phone and watch: a device lying still no longer gains ascent when the altitude is corrected or the weather moves the air pressure, and no longer shows a speed or adds distance from GPS noise.
- The phone no longer offers to install Tourist on a watch that already has it.

## [2.61.2101.913] - 2026-12-10

### Added
- Stacked watch and paired phone battery percentages on the watch-face Battery slot (showing `--` when phone data is missing or stale), tap-to-open watch battery runtime screen (`WearBatteryStatusScreen`), bidirectional Wear Data Layer battery telemetry with the paired phone battery bar active on the dial, and phone `Battery & runtime` dialog under `Settings > Watch face`.
- Phone launch screen with the product mark on Android 12 and newer, and the launcher icon on the watch's launch screen.
- Weather and dew-point tiles of the dashboard show their own weather icons.

### Changed
- The SOS signal opens idle and starts only on an explicit Start, or on a start made on the watch.
- A phone stopwatch result is saved as a dated text file in Documents, with Download as the fallback.
- Counter, phone and watch: a new starting number asks first and keeps the interrupted count in the history; the number field is ready for typing when the dialog opens; in landscape the main buttons use the full width.
- Dashboard: the big card's unit sits on the line of its value, the trip has one reset button, trip distance on the big card uses whole units like the other distances, north reads 0 degrees, and the stopwatch, counter and gyroscope tiles come before the weather tiles.
- Stopwatch: larger matching Lap and Start/Stop buttons, a split time for every lap beside the total, the volume slider only while music is on, a settings dialog that no longer stretches across a tablet, and a full-size Participants control.
- Lights: the colour picker names each colour and marks the current one, and keeps the current colour and its buttons in view in landscape; the front flashlight shows how to leave it; the water flashlight hint names the real 1.5-second hold.
- Settings: value rows keep a clear gap between caption and value and a 48 dp touch height.

### Fixed
- Watch, round screens: the athlete mode title and Lock button are no longer cut off by the screen edges; the unlock hint stays whole in the longer languages; dashboard readings with a long name are readable on small watches.
- Watch, round screens: on the smallest round watches the locked dashboard shows the whole unlock hint, the counter's step buttons and the labels of switches, chips and buttons no longer break in the middle of a word or a number, and the athlete readings are titled in the interface language.
- Watch: the unlock and exit hints of the locked screens in ten languages named a back swipe that does not unlock; they now name the watch button.
- Help: screenshots keep their natural width on wide screens instead of stretching across the page.

## [2.61.2021.513] - 2026-12-02

### Added
- Tourist dashboard on Android phone and Wear OS watch: compass hero tile, speed, altitude, coordinates, satellites, sunrise and sunset, steps and cadence, trip distance, barometer air pressure and 3D gyroscope tile where sensors exist, and weather at your position via Open-Meteo.
- SOS signal with a loud siren and Morse strobe synced with the paired watch (sends no SMS and makes no call).
- Water flashlight full-screen light locked against wet touches (a touch lock, not waterproofing), plus screen and camera flashlights, home-screen widgets and notification shortcut.
- Multi-participant stopwatch with laps, shareable results and optional music playback.
- Standalone Wear OS app and separate Tourist Watch Face package configured from phone Settings.
- Built-in offline context help and 13 interface languages (`en`, `ar`, `bn`, `de`, `es`, `fr`, `hi`, `it`, `pt`, `ru`, `uk`, `ur`, `zh-Hans`), with no account, no analytics and no ads.
- Signed `noLegal` sideload APKs for phone and Wear OS on GitHub Releases with `.sha256` checksum files.
