# Open source

Православен календар is free software. This page says what is covered by which
licence, where to get the source, and how to build the app from the public
source.

## What is GPLv3

The program code: everything under `lib/`, `test/`, `tool/`, `ios/` and
`android/`, the build files, and the app's own artwork (`assets/app-icons`,
`assets/images`). It is licensed under the GNU General Public License, version
3 or (at your option) any later version, **with an additional permission under
section 7** that allows distribution through Apple's App Store. See `LICENSE`
and `LICENSE_APPLE_APP_STORE.md`.

Copyright (C) 2026 Todor Todorovski.

The reason for the licence: the release build bundles the RHVoice speech
engine (GPL-2.0-or-later, with its own App Store permission) and links it into
the app, which makes the whole app a GPL work and obliges us to publish the
source of the app.

## What is not GPLv3

| What | Licence or status |
| --- | --- |
| Bible text (`assets/db/mk_bible.dat`) | © Macedonian Bible Association, used by permission. **Not in the public source.** |
| Calendar, commemorations, saints' lives and troparia (`assets/data/saints.json`) | By permission of the Macedonian Orthodox Church – Ohrid Archbishopric (MPC) and others. **Not in the public source.** |
| Lectionary (`assets/data/orthocal_lectionary_slavic.json`) | OrthoCal data, MIT. **Not in the public source.** |
| Prayer texts (`lib/data/prayers_data.dart`) and the Macedonian feast-name table (`lib/data/mk_feast_names.dart`, the `_names` map) | Origin to be confirmed. **Not in the public source.** |
| Saint and feast icons (`assets/icons/saints`) | Public domain images from Wikimedia Commons; credits in `docs/ICON_CREDITS.md`. |
| Church and monastery locations (`lib/data/holy_sites_*.dart`) | Names and coordinates from Wikidata, CC0. |
| Map of the border (`lib/data/macedonia_outline.dart`) | Natural Earth, public domain. |
| Map tiles shown at run time | © OpenStreetMap contributors, ODbL. |
| Fonts Lora and Manrope (`assets/fonts`) | SIL Open Font License 1.1, texts beside them. |
| Offline lectionary engine (`lib/data/orthocal_engine`) | Ported from orthocal-python, MIT. The notices in the files stay. |
| Libraries from pub.dev | Their own licences (BSD, MIT, Apache-2.0, MPL-2.0), all compatible with GPLv3. |
| RHVoice speech engine | GPL-2.0-or-later with the App Store permission in its `LICENSE_APPLE_APP_STORE.md`. |
| Suze Macedonian voice, © UNICEF | CC BY-NC-ND 4.0. See below. |

The GPL covers the program. It does not give anyone rights to the restricted
content above, which stays with its owners even when it ships inside the
app. If you distribute a build of your own, you must not include it unless you
have your own permission.

## Getting the source

The public source is published at: <https://github.com/todorx/orthx-public>. A release's source is the tag of that release.

To make the public tree from the private repository (maintainer only), run
`tool/make_public_source.sh TARGET_DIR`. It exports `HEAD` without history,
removes the restricted files, puts the placeholders in their place, and checks
that no sampled phrase of the real content is left.

## Building a working app from the public source

```
flutter pub get
flutter analyze
flutter test
flutter run
```

The public tree builds and runs, but it shows **sample content only**. These
files are replaced by placeholders:

| File | The placeholder holds |
| --- | --- |
| `assets/db/mk_bible.dat` | Genesis 1:1-5 and John 1:1-5 in English (King James Version, public domain), in the real database's schema, scrambled with `tool/bible_cipher.dart`. Source: `tool/stub_bible.sql`. |
| `assets/data/saints.json` | Two placeholder saints on 1 and 2 January, no feasts, no lectionary names. |
| `assets/data/orthocal_lectionary_slavic.json` | An empty lectionary: days show no readings. |
| `lib/data/prayers_data.dart` | Four placeholder prayers, one per category. |
| `lib/data/mk_feast_names.dart` | The `_names` table cut to one entry; feasts show their English names. |

Also left out: the source data and scripts that build `saints.json`
(`tool/data/sources`, `tool/build_saints.py`, `tool/update_mpc_data.py`,
`tool/lives_progress.py`), the review notes, and the tests that assert on the
real content (saints, lives, lectionary readings, prayers). The tests that
remain pass against the placeholders.

To have the real content you need your own licensed copy of it, in the same
formats: a Bible database with the schema in `tool/stub_bible.sql`, scrambled
with `dart run tool/bible_cipher.dart <in> <out>`; a `saints.json` of the
shape `SaintRepository.fromJson` reads; a lectionary bundle of the shape
`LectionaryData.parse` reads; and a `PrayersData` table.

The Bible is shown with the protection its licence requires (the screen
capture protection in `lib/services/screen_protection.dart`). Keep it when you
put a real Bible in.

## The Suze voice is non-commercial and unmodifiable

The Macedonian voice Suze (RHVoice, © UNICEF) is licensed CC BY-NC-ND 4.0:

- **Non-commercial:** the app that carries it must stay free of charge, with no
  paid version, no in-app purchases and no advertising. If that ever changes,
  the voice must come out first.
- **No derivatives:** the voice is shipped exactly as released. Do not retrain,
  convert or edit it. Compiling it into the format RHVoice reads is part of
  the engine's normal use.
- **Attribution:** credit UNICEF and link the licence where the voice is
  credited in the app.
- The voice is a separate work bundled alongside the program. The GPL does not
  apply to it and it does not change the licence of the program.

## Source file headers (suggestion)

New files may carry this header; existing files need none, since `LICENSE`
covers the tree.

```dart
// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Todor Todorovski
```

SPDX has no identifier for the App Store permission, so keep the line as
above and let `LICENSE_APPLE_APP_STORE.md` carry it. Files that come from others keep their own notice (for example
`// SPDX-License-Identifier: MIT` in the orthocal engine, with its copyright
line). Data files carry no header.
