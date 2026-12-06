<p align="center">
  <img src="assets/branding/app_icon_1024.png" alt="MOTION app icon" width="96">
</p>

<h1 align="center">MOTION</h1>

<p align="center">
  An open-source Flutter animation lab by
  <a href="https://www.thedebuggers.uk">The Debuggers LTD</a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-c9361a" alt="MIT licence"></a>
  <img src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter" alt="Flutter 3.47">
  <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS-555" alt="Android and iOS">
  <img src="https://img.shields.io/badge/packages-0-555" alt="No third-party packages">
</p>

<p align="center">
  <img src="screenshots/banner.png" alt="Six MOTION experiences side by side" width="100%">
</p>

> [!IMPORTANT]
> **MOTION is an animation demonstration, not production software.** Every
> brand, order and amount in it is fictional. Payments are simulated, the
> voice orb uses no microphone or AI service, and nothing is sent over the
> network.

## Overview

MOTION is ten gesture-driven interface animations built in Flutter. Each one
is a working screen you can touch, small enough to read in an afternoon:
a pull-cord light switch, a receipt printer, a coin jar, an instant camera,
a ticket tear, a sticker peel, a shader voice orb, a safe dial, an order
timer with a real iOS Live Activity, and a map that rolls into a globe.

Everything is drawn with `CustomPainter`, physics, or a fragment shader,
using only the Flutter SDK. There are no animation packages and no bitmap
artwork.

## Screenshots

| Gallery | Light switch | Receipt print | Coin jar |
| --- | --- | --- | --- |
| <img src="screenshots/00_gallery.png" width="200" alt="Gallery"> | <img src="screenshots/01_light_switch.png" width="200" alt="Light switch"> | <img src="screenshots/02_receipt.png" width="200" alt="Receipt print"> | <img src="screenshots/03_coin_jar.png" width="200" alt="Coin jar"> |

| Polaroid | Ticket tear | Sticker peel | Voice orb |
| --- | --- | --- | --- |
| <img src="screenshots/04_polaroid.png" width="200" alt="Polaroid"> | <img src="screenshots/05_ticket.png" width="200" alt="Ticket tear"> | <img src="screenshots/06_sticker.png" width="200" alt="Sticker peel"> | <img src="screenshots/07_voice_orb.png" width="200" alt="Voice orb"> |

| Safe dial | Island timer | Map to globe |
| --- | --- | --- |
| <img src="screenshots/08_safe_dial.png" width="200" alt="Safe dial"> | <img src="screenshots/09_island_timer.png" width="200" alt="Island timer"> | <img src="screenshots/10_globe.png" width="200" alt="Map to globe"> |

## Features

| # | Experience | Try this | How it works |
| --- | --- | --- | --- |
| 01 | **Light Switch** | Pull the cord down and let go. | A 2D spring chain integrated in sub-steps each frame; the theme changes through a feathered radial `ShaderMask` centred on the cord, with additive warm light. |
| 02 | **Receipt Print** | Tap *Pay £7.65*. | A morphing button, a stepped thermal feed `t − s·sin(2πnt)/(2πn)`, a perspective curl at the printer slot and a damped settle. |
| 03 | **Coin Jar** | Tap *Drop £5* a few times. | Rigid-disc physics in a vertically squashed space, so coins stack as true ellipses; refraction through the glass walls; an odometer balance. |
| 04 | **Polaroid** | Press the shutter, then shake the print. | A seven-blade iris, a spring eject and a single colour matrix that develops the print, faster when shaken. |
| 05 | **Ticket Tear** | Drag along the perforation. | Both halves share one seeded torn edge; the stub flaps in 3D and falls. |
| 06 | **Sticker Peel** | Peel the badge from any edge. | A cylindrical page-curl mesh drawn with `drawVertices`, with a lit adhesive underside and a flip-and-fly release. |
| 07 | **Voice Orb** | Tap the orb. | A GLSL fragment shader (domain-warped noise, Fresnel rim) driven by a scripted amplitude envelope. |
| 08 | **Safe Dial** | Turn to 24, 08 and 61, letting go on each. | 100 click-stop detents with haptics, a combination state machine, retracting bolts and a swinging door. |
| 09 | **Island Timer** | Start the Live Activity, then go home. | A real ActivityKit Live Activity (iOS 16.2+) plus an in-app preview that is labelled as a preview. |
| 10 | **Map to Globe** | Pinch out, drag to spin, tap a place. | One continuous projection from flat map to globe, with inertia and great-circle fly-to arcs. |

Every screen has back and replay buttons and haptic feedback. The gallery
cards are live miniatures that expand into each experience with a Hero
transition.

## Technology stack

| Area | Choice |
| --- | --- |
| Framework | Flutter (Material 3 base, custom visual design) |
| Language | Dart 3 |
| Rendering | `CustomPainter`, `drawVertices`, `ShaderMask` and one GLSL fragment shader |
| Physics | Hand-written springs, rigid discs and damped curves in pure Dart |
| Live Activity | Swift: ActivityKit and a WidgetKit extension, via a `MethodChannel` |
| Fonts | Platform system fonts (none bundled) |

MOTION has no runtime dependencies beyond the Flutter SDK, makes no
network requests and needs no device permissions.

## Installation

You'll need Flutter 3.47.7 (stable) or later, with Dart 3.13.5 or later.

```bash
git clone https://github.com/thedebuggersuk/motion-flutter-animation-lab.git
cd motion-flutter-animation-lab
flutter pub get
```

**iOS simulator (macOS only):**

```bash
open -a Simulator
flutter run
```

The iOS simulator only runs debug builds, so judge smoothness on a device
or an Android emulator in release mode.

**Android emulator:** start an emulator from Android Studio's Device
Manager, then run:

```bash
flutter run             # debug build
flutter run --release   # smoother animation
```

**Physical iPhone (and the Live Activity):** device builds need your own
Apple Developer team. To add it without committing it:

```bash
cp ios/Flutter/Signing.xcconfig.example ios/Flutter/Signing.xcconfig
# replace YOUR_TEAM_ID with your team ID, then:
flutter run --release -d <your-iphone-id>
```

Allow Live Activities for MOTION in Settings if iOS asks.

### Tests

```bash
flutter analyze
flutter test
```

The unit tests cover the motion models: the printer feed, coin physics, the
odometer, the globe projection, dial detents and the combination lock, the
peel geometry, the tear edge, the voice script and the order timeline. The
widget tests build every experience at small-phone, large-phone and tablet
sizes and fail on any layout overflow.

An end-to-end tour drives all ten experiences with real pointer gestures
and saves screenshots:

```bash
SHOT_DIR=/path/for/screenshots flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/tour_test.dart -d <device-id>
```

On iOS the tour saves its screenshots to `SHOT_DIR`. On Android it prints
a `MOTION_SHOT:<name>` line to the log at each step instead, so you can
capture the real screen with `adb exec-out screencap -p`.

### Project layout

```
lib/
  core/            shell, typography, haptics, maths, money
  gallery/         gallery grid, live card previews, registry
  experiences/     one folder per experience; physics and geometry
                   live in their own pure Dart files
shaders/           voice_orb.frag
ios/OrderActivity/ WidgetKit Live Activity extension
ios/Shared/        ActivityKit attributes shared by app and extension
test/              unit and widget tests
integration_test/  device tour and frame-timing test
```

## Supported platforms

| Platform | Status |
| --- | --- |
| iPhone | Tested manually by the maintainers, and with automated tests on the iOS simulator |
| Android phones | Tested manually by the maintainers, and with automated tests on an Android emulator |
| iPad and Android tablets | Layout tested at tablet size in widget tests |
| Web and desktop | Not supported |

## Limitations

- **A demonstration only.** Payments are simulated and never charge
  anyone. Orders, savings and tickets are not stored.
- **Performance figures.** Automated frame timings were measured on the
  iOS simulator only. Use a profile or release build on a real device to
  judge smoothness.
- **Live Activity.** It needs iOS 16.2 or later and a device or simulator
  that supports Live Activities. On Android and older iOS versions the
  screen shows only the in-app preview.
- **Voice orb.** The conversation is scripted. There is no microphone
  input or speech recognition.
- **Screen readers.** Cards and controls have screen-reader labels, but
  MOTION hasn't had a full VoiceOver or TalkBack review. The experiences are
  gesture-led by design.
- **Android signing.** Release builds use debug signing so they install
  locally. Set up your own signing before distributing a build.
- **Portrait only**, in English (UK) with GBP.

## Licence

MOTION's source code is released under the [MIT Licence](LICENSE).

- The land data is from public-domain [Natural Earth](https://www.naturalearthdata.com).
- Third-party components keep their own licences. See
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- The MIT Licence covers the code only. It doesn't grant rights to the
  names or logos of The Debuggers LTD, so please give your own product its
  own name and branding.

To report a security issue, see [SECURITY.md](SECURITY.md).

## About The Debuggers LTD

MOTION is built and maintained by
**[The Debuggers LTD](https://www.thedebuggers.uk)**, a UK software
development studio.

- **Flutter and app development services:** [thedebuggers.uk](https://www.thedebuggers.uk)
- **Developer resources and tools:** [thedebuggersitsolutions.com](https://thedebuggersitsolutions.com)

If you want interactions like these in your own app,
[get in touch](https://www.thedebuggers.uk).
