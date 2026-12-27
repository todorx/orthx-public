> **Public source.** This is the program code of Православен календар,
> released under the GNU GPLv3 with an additional permission for the Apple App
> Store (see `LICENSE` and `LICENSE_APPLE_APP_STORE.md`). The Bible text, the
> calendar and saints data, the saints' lives, the lectionary and the prayer
> texts are **not** included: they belong to others and are replaced here by
> small placeholders, so the app builds and runs but shows sample content
> only. Read `docs/OPEN_SOURCE.md` before building.

# Кандило (Православен календар)

Flutter Orthodox calendar for Macedonia. Slavic Julian reckoning, saints' lives,
a prayer book and the Bible — all computed and read on-device. The only network
calls are the OpenFreeMap tiles (data © OpenStreetMap contributors) behind the map of
monasteries and churches.

**App ID:** `com.pravoslaven_kalendar` (Android) · `com.todorx.orthx` (iOS)
· **Platforms:** Android and iOS

Five tabs: Денес, Календар, Библија, Молитви, Откриј (saints, holy sites,
settings, legal and credits). The prayers, troparia, lives and Bible can be
read aloud with the bundled RHVoice engine and the Macedonian voice Suze,
entirely on the device (`lib/services/read_aloud.dart`;
`ios/Runner/ReadAloudChannel.swift` on iOS,
`android/app/src/main/kotlin/com/pravoslaven/pravoslaven/ReadAloudChannel.kt`
and the C++ in `android/app/src/main/cpp` on Android). The engine is vendored
in `ios/ThirdParty/RHVoice-spm` by `tool/vendor_rhvoice.sh`, and both builds
compile those same sources; the voice data in `ios/Runner/RHVoiceData` is
bundled by both (on Android, Gradle copies it into the APK's assets, and the
app copies it to its files folder on first use).

iOS ships first. The `ios/` folder was generated on 17 September 2026; it
builds and runs on the simulator, has a signing team with automatic signing,
and its launch screen is the logo on the logo's red. Archiving and uploading
still happen by hand in Xcode.
The logo, a кандило with the Вељуса cross on its cup, is
`assets/app-icons/logo.png` (a 1024 px export of `tool/icons/app_icon.svg`);
`tool/generate_app_icons.sh` renders from it the iOS icons, the launch image
and the Android icons (macOS, with sips). Android follows
the iOS release, and its `applicationId` is deliberately
left as `com.pravoslaven_kalendar` — only iOS uses `com.todorx.orthx`.

## Running it

```
flutter pub get
flutter run
```

Building for iOS needs Xcode:

```
flutter build ios --simulator --debug
```

Both checks must be clean before a release build:

```
flutter analyze
flutter test
```

## Releasing

```
./tool/generate_keystore.ps1      # once — creates the upload key
./tool/build_release.ps1          # runs the checks, then builds the .aab
```

`generate_keystore.ps1` also accepts a keystore you already have:

```
./tool/generate_keystore.ps1 -ExistingKeystore "C:/path/to/upload-keystore.jks"
```

The keystore and `android/key.properties` are both gitignored and must stay
that way: whoever holds the upload key controls updates to the Play listing.
Without `key.properties`, Gradle falls back to the debug key so
`flutter run --release` still works — but `build_release.ps1` refuses to
produce an artifact that way, because Play would reject it.

## Layout

| Path | What |
| --- | --- |
| `lib/data/orthocal_engine/` | The liturgical engine, ported from orthocal-python |
| `lib/data/mk_feast_names.dart` | The MPC's names for the day's feasts |
| `lib/data/saint_repository.dart` | Reads `assets/data/saints.json`; saints are found by id |
| `assets/data/saints.json` | Every saint, with a stable id, life and troparion; the MPC calendar by Julian day. Built by `tool/build_saints.py`, never edited by hand |
| `tool/data/sources/` | What `tool/build_saints.py` builds it from, kept out of the app: `mpc_commemorations.json`, `mpc_lives.json`, `orthocal_saints_mk.json`, `mk_local_saints.json` |
| `docs/` | Privacy policy and terms of service (also bundled as in-app assets), icon credits, review tracking |
| `tool/` | Release and maintenance scripts |
| `tool/icons/` | The app's own icons as SVG; `tool/build_icon_font.py` turns them into `assets/fonts/KandiloIcons.ttf` (names in `lib/theme/app_icons.dart`) |
| `ios/` | iOS platform folder — signing team set, automatic signing; ships first |
| `lib/theme/` | The Киновар design: tokens, colours, cards; Manrope (UI) and Lora (headings, scripture) |
| `assets/app-icons/` | The logo, `logo.png` (1024px): every launcher icon and the launch image are rendered from it by `tool/generate_app_icons.sh` |

## Saints' lives review

Reviewed житија are listed in `docs/reviewed_lives.txt`, one name per line.
Progress:

```
python tool/lives_progress.py
python tool/lives_progress.py --todo 30
```

## Documents

- [Privacy policy](docs/PRIVACY_POLICY.md) — shown in the app (Откриј → За
  апликацијата) from this same file, which is bundled as an asset. It must also
  be hosted at a public URL for the App Store Connect listing, not only Play.
- [Terms of service](docs/TERMS_OF_SERVICE.md) — shown in the app the same way.
- [Icon credits](docs/ICON_CREDITS.md)

## Attribution

The calendar, the commemorations and the житија are published by permission of
the Macedonian Orthodox Church — Ohrid Archbishopric ([mpc.org.mk](http://www.mpc.org.mk/Kalendar)).
Some saint data comes from OrthoCal; the liturgical engine is a port
of [orthocal-python](https://github.com/brianglass/orthocal-python) (MIT).

The text of the Holy Scripture is © the Macedonian Bible Association, used with its
permission; the notice is `kBibleCopyrightNotice` in `lib/screens/bible_notice.dart`.

The map is © OpenMapTiles, with data © OpenStreetMap contributors, tiles by
[OpenFreeMap](https://openfreemap.org). Fonts are Manrope and Lora (SIL OFL 1.1,
licences beside them in `assets/fonts`).

Read-aloud uses [RHVoice](https://github.com/RHVoice/RHVoice) (GPL), built
into both apps from the sources vendored for RHVoice-spm, and the Macedonian voice
[Suze](https://github.com/RHVoice/suze-mkd), © UNICEF, under
[CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/): it is
bundled unmodified, and the app must stay free of charge.

All of this is shown in the app, in Откриј → За апликацијата → Заслуги
(`lib/screens/credits_screen.dart`); keep that screen in step with this section.
Per-file attribution for the bundled saint icons is in `docs/ICON_CREDITS.md`.

## Open source

The app's code is free software under the GNU GPL version 3 or later, with an
additional permission for distribution through Apple's App Store (`LICENSE`,
`LICENSE_APPLE_APP_STORE.md`); bundling RHVoice requires it. The Bible text,
the calendar and saints' lives, the lectionary and the prayer texts belong to
others and are not part of the public source: `tool/make_public_source.sh`
exports the code without history, puts small placeholders in their place, and
checks that none of the real content is left. See `docs/OPEN_SOURCE.md`. The
public source URL goes in `kPublicSourceUrl` (`lib/screens/credits_screen.dart`)
and `docs/OPEN_SOURCE.md` before the App Store build ships.
