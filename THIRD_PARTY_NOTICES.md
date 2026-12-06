# Third-party notices

MOTION's own source code is MIT licensed (see [LICENSE](LICENSE)). It
includes or depends on the third-party components below, each under its
own licence.

## Bundled data and assets

| Component | Files | Licence | Source |
| --- | --- | --- | --- |
| Natural Earth 1:110m Land | `lib/experiences/globe/land_grid.dart` (a 2° land/ocean grid rasterised from the dataset) | Public domain. No permission is needed; attribution is given here: *Made with Natural Earth.* | https://www.naturalearthdata.com |
| Material Icons | Shipped by the Flutter SDK (`uses-material-design: true`) | Apache License 2.0 | https://github.com/google/material-design-icons |

No font files are bundled. Text uses the platform's system typefaces, so
appearance differs slightly between iOS and Android.

## Original artwork

All imagery in the app is drawn procedurally in Dart (`CustomPainter`) or
GLSL (`shaders/voice_orb.frag`) and was made for this project. That
includes the book page, latte cup, coins and jar, lake scene, concert
poster, sticker, run map, safe, ramen bowl and globe styling. There are no
bitmap images, icon packs or third-party illustrations in the app.

The MOTION app icon (`assets/branding/app_icon_1024.png`, the iOS and
Android launcher icons and the launch marks) and the images in
`screenshots` were also made for this project and are covered by the MIT
Licence. They contain no logos of The Debuggers LTD.

## Names and data

Every brand, venue, person, product and price shown in the app (Folio, Velvet Static,
Hearth, Stash, Grain, Admit, Halcyon Hall, Stride, Murmur, Keystone, Umami
Street, Meridian and so on) is fictional and exists only to demonstrate the
animations. QR codes and barcodes are decorative patterns that encode
nothing.

## Dart and Flutter packages

Direct runtime dependencies:

| Package | Licence |
| --- | --- |
| [flutter](https://github.com/flutter/flutter) (SDK) | BSD 3-Clause |

MOTION uses no third-party animation, state-management or UI packages.

Transitive runtime dependencies (resolved in `pubspec.lock`):

| Package | Licence |
| --- | --- |
| characters, collection, meta, vector_math | BSD 3-Clause |
| sky_engine | BSD 3-Clause (Flutter authors) and the licences of the Flutter engine's own components |
| material_color_utilities | Apache License 2.0 |

Development-only dependencies (not shipped in the app): `flutter_test`,
`flutter_driver` and `integration_test` (BSD 3-Clause, part of the Flutter
SDK), `flutter_lints` and `lints` (BSD 3-Clause), and their test-tooling
dependencies (BSD 3-Clause).

Flutter collects the full licence text of every package in a build. You
can see it in the running app through Flutter's `LicenseRegistry`, or run
`flutter pub deps` to list the exact resolved versions.

This list was checked against `pubspec.lock` for MOTION 1.0.0. If you
change dependencies, check their licences again.
