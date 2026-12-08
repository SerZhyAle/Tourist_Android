# Changelog

All notable changes to Tourist for Android will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to the `PACKAGE-VERSIONING` contract.

## [Unreleased]

## [2.61.2082.327] - 2026-12-08

### Added
- Stacked watch and paired phone battery percentages on the watch-face Battery slot (showing `--` when phone data is missing or stale), tap-to-open watch battery runtime screen (`WearBatteryStatusScreen`), bidirectional Wear Data Layer battery telemetry with the paired phone battery bar active on the dial, and phone `Battery & runtime` dialog under `Settings > Watch face`.
- Phone launch screen with the product mark on Android 12 and newer, and the launcher icon on the watch's launch screen.

### Changed
- The SOS signal opens idle and starts only on an explicit Start, or on a start made on the watch.
- A phone stopwatch result is saved as a dated text file in Documents, with Download as the fallback.

### Fixed
- Watch, round screens: the athlete mode title and Lock button are no longer cut off by the screen edges; the unlock hint stays whole in the longer languages; dashboard readings with a long name are readable on small watches.
- Watch: the unlock and exit hints of the locked screens in ten languages named a back swipe that does not unlock; they now name the watch button.

## [2.61.2021.513] - 2026-12-02

### Added
- Tourist dashboard on Android phone and Wear OS watch: compass hero tile, speed, altitude, coordinates, satellites, sunrise and sunset, steps and cadence, trip distance, barometer air pressure and 3D gyroscope tile where sensors exist, and weather at your position via Open-Meteo.
- SOS signal with a loud siren and Morse strobe synced with the paired watch (sends no SMS and makes no call).
- Water flashlight full-screen light locked against wet touches (a touch lock, not waterproofing), plus screen and camera flashlights, home-screen widgets and notification shortcut.
- Multi-participant stopwatch with laps, shareable results and optional music playback.
- Standalone Wear OS app and separate Tourist Watch Face package configured from phone Settings.
- Built-in offline context help and 13 interface languages (`en`, `ar`, `bn`, `de`, `es`, `fr`, `hi`, `it`, `pt`, `ru`, `uk`, `ur`, `zh-Hans`), with no account, no analytics and no ads.
- Signed `noLegal` sideload APKs for phone and Wear OS on GitHub Releases with `.sha256` checksum files.
