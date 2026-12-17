# Tourist for Android

Tourist is a kit for a hike, on the phone and on the watch: the phone app opens on the dashboard with quick access to Lights, SOS, Stopwatch and Settings, showing speed,
altitude, heading, coordinates, satellites, sunrise and sunset, steps and trip distance. The magnetic-field tile
shows live ambient pressure in millibars when the phone has a barometer, and the gyroscope tile draws a 3D phone
that turns with yours in real time, with the turning speed in degrees per second. An SOS signal
sounds and blinks and reaches the paired device; a "water" flashlight that no wet touch can switch off; the
screen and camera flashlights; and a multi-participant stopwatch. Two installable packages share one
application id - the phone app and the Wear OS app - plus a watch face.

It is an independent product: it shares no application code with the other products of the family, only
the published contracts.

Website, with a guide, What's new, install trust guide and support, in 13 languages (`en`, `ar`, `bn`, `de`, `es`, `fr`, `hi`, `it`, `pt`, `ru`, `uk`, `ur`, `zh-Hans`):
[serzhyale.github.io/Tourist_Android](https://serzhyale.github.io/Tourist_Android/).

## Demo

![Tourist silent demo on an Android phone and a Wear OS watch](docs/demo/tourist-demo.gif)

## Install and changelog

Signed `noLegal` sideload APKs for phone and Wear OS ship with `.sha256` checksums on
[GitHub Releases](https://github.com/SerZhyAle/Tourist_Android/releases/latest). For Android unknown-apps and Play
Protect prompts when installing outside Google Play, see the
[sideload install trust guide](https://serzhyale.github.io/Tourist_Android/trust.html). Per-version release notes live
in [CHANGELOG.md](CHANGELOG.md) and on [What's new](https://serzhyale.github.io/Tourist_Android/whats-new.html).

## Status

The phone, Wear OS and watch-face modules build with Gradle. The ticket store and release plan are in
`PLAN/`. Where the product came from: [docs/BOOTSTRAP_HANDOFF.md](docs/BOOTSTRAP_HANDOFF.md).

## Settings

Open Settings from the dashboard to choose one of nine color themes (Auto, Light, Dark, and Dark/Light
Green, Blue or Red), language, measurement units and whether instrument screens stay awake. Language,
units and screen-awake apply immediately; changing the color theme prompts to restart the app and returns
to Settings. The page menu stays visible on wide
screens and opens from the Pages button on phones. About contains the running version, license, privacy,
offline help, related products and an explicit diagnostic ZIP export. The ZIP contains build and platform
values; it excludes location, history, music paths and user text, and is never uploaded automatically.

Boolean settings use a switch row. Tap anywhere on the row to toggle it.
Command rows wrap at narrow widths and large text sizes. Stopwatch settings keep their Apply/Cancel model.

## Help in the app

Every screen of the phone app has a `?` button in its top-right corner, and F1 does the same on a connected
keyboard - except the two full-screen lights, which no touch may end, and whose help is the Lights page. Each
opens a page about that screen, with a picture and the usual order of use, in all 13 portfolio languages (English,
Arabic, Bengali, Chinese (Simplified), French, German, Hindi, Italian, Portuguese, Russian, Spanish, Ukrainian and Urdu).
The pages are inside the app and need no network. The watch app has no help button and answers no
key; the page of the matching phone screen describes the watch's screen of the same program in an entry marked
"On the watch". Where they come from and how to rebuild them:
[tools/help/README.md](tools/help/README.md); the prose lives in `docs/help/src`.

## Privacy

The developer receives none of your data: no account, no analytics, no advertising, no tracking. Location is read
only while a Tourist screen is open, and the only network requests are the weather requests to Open-Meteo. The full
policy, in 13 languages: [privacy policy](https://serzhyale.github.io/Tourist_Android/privacy.html).

## Contact

Email [sza@ukr.net](mailto:sza@ukr.net), GitHub [SerZhyAle](https://github.com/SerZhyAle). Questions and bug reports are
welcome as [GitHub issues](https://github.com/SerZhyAle/Tourist_Android/issues).

This project is developed with heavy AI assistance; the author reviews every change.

## License

MIT - see [LICENSE](LICENSE).
