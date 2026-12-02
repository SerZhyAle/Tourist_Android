# Product positioning - the source

Every discoverability field of Tourist is written from this file: the Play listing in 13 portfolio languages
(`docs/play/PLAY_LISTING.md` for English and `-<loc>.md` for `ar`, `bn`, `de`, `es`, `fr`, `hi`, `it`, `pt`, `ru`, `uk`, `ur`, `zh-Hans`),
the repository description and topics, the README's first paragraph and the landing's head. No field is written from another field; where two disagree, this file decides which one is wrong.
`tools/promotion/assert-promotion.ps1` holds the agreement that a script can read (section 3). The campaign that keeps it
is S0012 (canon PROMOTION.md section 2).

This file names no other product: the alternatives below are generic, and the sources behind them are in the research
notes of S0012, kept with the ticket in the local ticket store, outside the published tree.

## 1. What the product is

One sentence, the opening of every full description. One name for the thing everywhere: **Tourist** (the store name is
"Tourist: Hiking Kit", the watch face's "Tourist Watch Face", owner decision of 2026-11-13).

| en | ru | uk |
| --- | --- | --- |
| Tourist puts the tools of a day hike in one app on your phone and your Wear OS watch: a compass dashboard, an SOS signal, a flashlight that stays on in the rain, and a stopwatch for the whole group. | Tourist собирает инструменты для однодневного похода в одном приложении на телефоне и часах Wear OS: панель с компасом, сигнал SOS, фонарик, который не гаснет под дождём, и секундомер на всю группу. | Tourist збирає інструменти для одноденного походу в одному застосунку на телефоні й годиннику Wear OS: панель із компасом, сигнал SOS, ліхтарик, який не гасне під дощем, і секундомір на всю групу. |

### 1.1 Additional Play locales

| Locale | Product sentence |
| --- | --- |
| ar | يجمع Tourist أدوات رحلة المشي في تطبيق واحد على هاتفك وساعة Wear OS: لوحة بوصلة، وإشارة SOS، ومصباح يبقى مضاءً تحت المطر، وساعة إيقاف للمجموعة كلها. |
| bn | Tourist আপনার ফোন ও Wear OS ঘড়িতে দিনের হাইকিংয়ের সরঞ্জামগুলো এক অ্যাপে আনে: কম্পাস ড্যাশবোর্ড, SOS সংকেত, বৃষ্টিতেও জ্বলে থাকা টর্চ ও দলের স্টপওয়াচ। |
| de | Tourist vereint die Werkzeuge für eine Tagestour in einer App auf Telefon und Wear-OS-Uhr: Kompass-Dashboard, SOS-Signal, eine Lampe gegen Regen und eine Gruppenstoppuhr. |
| es | Tourist reúne las herramientas de una ruta en una sola app para tu teléfono y reloj Wear OS: panel con brújula, señal SOS, linterna bloqueada bajo la lluvia y cronómetro grupal. |
| fr | Tourist réunit les outils d'une randonnée dans une seule app sur téléphone et montre Wear OS : tableau de bord boussole, signal SOS, lampe bloquée sous la pluie et chronomètre de groupe. |
| hi | Tourist आपके फ़ोन और Wear OS घड़ी पर एक दिन की यात्रा के उपकरण एक ही ऐप में लाता है: कंपास डैशबोर्ड, SOS संकेत, बारिश में भी चालू रहने वाली टॉर्च और समूह स्टॉपवॉच। |
| it | Tourist riunisce gli strumenti per un'escursione in una sola app su telefono e orologio Wear OS: pannello bussola, segnale SOS, torcia bloccata sotto la pioggia e cronometro di gruppo. |
| pt | Tourist reúne as ferramentas de uma trilha em um só app no celular e relógio Wear OS: painel com bússola, sinal SOS, lanterna que segue acesa na chuva e cronômetro de grupo. |
| ur | Tourist آپ کے فون اور Wear OS گھڑی پر ایک دن کی ہائیک کے آلات ایک ہی ایپ میں جمع کرتا ہے: کمپاس ڈیش بورڈ، SOS اشارہ، بارش میں جلتی رہنے والی ٹارچ اور گروپ اسٹاپ واچ۔ |
| zh-Hans | Tourist 将一日徒步所需的工具集于手机与 Wear OS 手表的同一个应用中：指南针仪表盘、SOS 信号、雨中也能保持点亮的电筒以及分组秒表。 |

## 2. The worksheet

Canon PROMOTION.md section 2, in its order. Researched 2026-11-14 (notes in the research folder named above).

### 2.1 Competitive alternatives

What a walker does today without Tourist, each line read from a store listing, a forum thread or a published guide:

1. An all-in-one phone app that bundles a compass, a level, a flashlight and an SOS light and whistle; it exists as a
   survival-kit app, with no watch half in the listing read.
2. A single-purpose watch app: a compass, an altimeter or a coordinate screen on the wrist, standing alone, with no
   flashlight or stopwatch beside it in the listings read.
3. The phone's own flashlight tile, compass and clock stopwatch, with a spare torch in the pack.
4. Nothing: the walker keeps the phone in a pocket and the watch on a plain face.

A line the research could not find a source for was cut: no thread was found that states the wet-touch problem of the
water flashlight in so many words (one 2024 forum thread describes a phone reacting while rain is on its screen, and
does not settle the cause), so that attribute rests on its code pointer and on the product decision, not on a quoted need.

### 2.2 Unique attributes

Each has a pointer that exists in the tree; the gate reads every backticked path of this table. An attribute without a
pointer is cut.

| # | Attribute | Pointer |
| --- | --- | --- |
| A1 | One kit for phone and watch under one application id; an SOS started on either device starts on the other | `phone/src/main/java/com/sza/tourist/ui/sos/SosCommandFromWatchHandler.kt`, `wear/src/main/java/com/sza/tourist/wear/domain/usecase/SendSosCommandToPhoneUseCase.kt` |
| A2 | A water flashlight that no wet touch can switch off; it is a touch lock, not waterproofing | `phone/src/main/java/com/sza/tourist/ui/flashlight/helpers/WaterFlashlightLockdownManager.kt`, `wear/src/main/java/com/sza/tourist/wear/ui/apps/waterflashlight/WaterFlashlightExitGate.kt` |
| A3 | A dashboard with a compass hero tile, speed, altitude, coordinates, satellites, sunrise and sunset and the trip distance | `phone/src/main/java/com/sza/tourist/domain/usecase/tourist/ObserveTouristDashboardUseCase.kt`, `phone/src/main/java/com/sza/tourist/ui/tourist/helpers/TouristHeroTileManager.kt` |
| A4 | A stopwatch for several participants, with an ongoing activity on the watch | `phone/src/main/java/com/sza/tourist/ui/stopwatch/StopwatchActivity.kt`, `wear/src/main/java/com/sza/tourist/wear/ui/apps/stopwatch/WearStopwatchOngoingNotificationManager.kt` |
| A5 | Location is read only while a screen is open, with no Google Play services dependency for it, and the developer receives none of the user's data | `phone/src/main/AndroidManifest.xml`, `docs/play/PLAY_DATA_SAFETY.md` |
| A6 | Help on every screen of the phone app, offline, across all 13 portfolio languages (en, ar, bn, de, es, fr, hi, it, pt, ru, uk, ur, zh-Hans) | `phone/src/main/assets/help/help-map.json` |

### 2.3 Value

In the walker's words (jobs to be done):

- When I am on a trail in rain, or with a wet or gloved hand, I want a light that stays on, so I can keep walking (A2).
- When someone in the group needs attention, I want a loud, bright signal from the phone or from the wrist, so I can be
  found nearby (A1).
- When I plan the rest of the day, I want heading, altitude, sunset and distance at a glance, so I can turn back in
  time (A3).
- When a group runs a section against the clock, I want one stopwatch for every participant, so nobody keeps a second
  device (A4).

### 2.4 Target persona

A day hiker or casual walker with an Android phone, often with a Wear OS watch, not technical. The phone is the first
device and the watch the second half of the kit, so every surface leads with the kit and names the watch as the other
half (the order of the full description). Decided without asking on 2026-11-14 (S0012, "Assumed (unattended)"): the
Play listing the owner entered on 2026-11-13 already speaks to all hikers with a phone and presents the watch as an
extension; the alternative, watch owners as the primary segment, is smaller and more crowded with single-purpose watch
apps, and the owner may overrule.

### 2.5 Market category

An existing, searched category: a **hiking app** (store: Travel & Local, set in the console on 2026-11-13). The phrase of
the name is "hiking kit"; the search phrases people type are the ones of section 3 ("hiking app", "hiking compass", in
Russian and Ukrainian "приложение для походов", "додаток для походів"). Autocomplete read on 2026-11-14 returned the
phrases of section 3 and no product name for any of them.

Internal positioning statement (never published verbatim): *For day hikers with an Android phone and watch who want their
trail tools in one place, Tourist is a hiking kit that keeps light, signal, time and the dashboard on both devices. Unlike
a drawer of single-purpose apps, it pairs phone and watch, and its water flashlight cannot be switched off by a wet
touch.*

## 3. Derived fields

Rows are read by `tools/promotion/assert-promotion.ps1`: the Play title and short description must equal the listing
files, the limits and the topic rules must hold, and no cell may carry a forbidden term. The GitHub description and
topics are checked against the live repository by `tools/promotion/write-checkpoint.ps1`, not by the gate (it reads no
network).

| Field | en | ru | uk |
| --- | --- | --- | --- |
| Play title | Tourist: Hiking Kit | Tourist: набор для похода | Tourist: набір для походу |
| Play short description | Compass dashboard, SOS, flashlights and a stopwatch for hikes, phone and watch | Компас, SOS, фонарики и секундомер для похода на телефоне и часах | Компас, SOS, ліхтарики й секундомір для походу на телефоні та годиннику |
| Search phrases | hiking app, hiking compass, hiking kit, Wear OS hiking, SOS flashlight | приложение для походов, компас для похода, часы Wear OS для похода, фонарик SOS | додаток для походів, компас для походу, годинник Wear OS для походу, ліхтарик SOS |

Play has no keyword field: the search phrases are the words the listing, the README and the landing use in plain
sentences, never a list and never repeated for ranking.

### 3.1 Additional Play locales

| Locale | Play title | Play short description | Search phrases |
| --- | --- | --- | --- |
| ar | Tourist: عدة رحلات ومشي | لوحة بوصلة وSOS ومصباح وساعة إيقاف للرحلات على الهاتف والساعة | تطبيق رحلات، بوصلة للمشي، عدة رحلات، Wear OS للرحلات، مصباح SOS |
| bn | Tourist: হাইকিং কিট | হাইকের জন্য কম্পাস ড্যাশবোর্ড, SOS, টর্চ এবং স্টপওয়াচ, ফোন ও ঘড়িতে | হাইকিং অ্যাপ, হাইকিং কম্পাস, হাইকিং কিট, Wear OS হাইকিং, SOS টর্চ |
| de | Tourist: Wanderausrüstung | Kompass-Dashboard, SOS, Lampen und Stoppuhr für Touren auf Telefon und Uhr | Wander-App, Wanderkompass, Wanderausrüstung, Wear OS Wandern, SOS-Lampe |
| es | Tourist: Kit de senderismo | Brújula, SOS, linternas y cronómetro para rutas en teléfono y reloj | app de senderismo, brújula de ruta, kit de senderismo, Wear OS senderismo, linterna SOS |
| fr | Tourist : Kit de randonnée | Boussole, SOS, lampes et chronomètre de randonnée sur téléphone et montre | app randonnée, boussole randonnée, kit randonnée, Wear OS randonnée, lampe SOS |
| hi | Tourist: हाइकिंग किट | हाइक के लिए कंपास डैशबोर्ड, SOS, टॉर्च और स्टॉपवॉच, फ़ोन और घड़ी पर | हाइकिंग ऐप, हाइकिंग कंपास, हाइकिंग किट, Wear OS हाइकिंग, SOS टॉर्च |
| it | Tourist: Kit escursionismo | Bussola, SOS, torce e cronometro per escursioni su telefono e orologio | app escursionismo, bussola trekking, kit escursionismo, Wear OS trekking, torcia SOS |
| pt | Tourist: Kit de trilha | Bússola, SOS, lanternas e cronômetro para trilhas no celular e relógio | app de trilha, bússola para trilha, kit de trilha, Wear OS trilha, lanterna SOS |
| ur | Tourist: ہائیکنگ کٹ | ہائیک کے لیے کمپاس ڈیش بورڈ، SOS، ٹارچ اور اسٹاپ واچ، فون اور گھڑی پر | ہائیکنگ ایپ، ہائیکنگ کمپاس، ہائیکنگ کٹ، Wear OS ہائیکنگ، SOS ٹارچ |
| zh-Hans | Tourist：徒步工具包 | 手机与手表的徒步指南针仪表盘、SOS 信号、手电筒和秒表 | 徒步应用, 徒步指南针, 徒步工具包, Wear OS 徒步, SOS 手电 |

| Field | Value |
| --- | --- |
| GitHub description | Hiking kit for Android phones and Wear OS watches: compass dashboard, SOS signal, water flashlight, flashlights and a group stopwatch |
| GitHub topics | altimeter, android, barometer, compass, flashlight, gps, hiking, jetpack-compose, kotlin, offline, outdoor, sos, stopwatch, wear-os |
| README first paragraph | the opening of the repository README, which names the dashboard, the SOS signal, the water flashlight, the flashlights, the stopwatch and the watch |
