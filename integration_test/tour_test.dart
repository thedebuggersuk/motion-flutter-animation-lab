import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motion/experiences/safe_dial/dial_mechanics.dart';
import 'package:motion/main.dart';

/// End-to-end tour of all ten experiences on a real device or simulator.
///
/// Drives every interaction with genuine pointer events (drags, circular
/// rotation, two-finger pinch) in real time and captures screenshots at key
/// moments. Run with:
///
///   SHOT_DIR=build/screenshots flutter drive \
///     --driver=test_driver/integration_test.dart \
///     --target=integration_test/tour_test.dart -d DEVICE_ID
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  // Route drags as device events so the live test binding does not paint
  // its pointer crosshairs into the captured screenshots.
  binding.shouldPropagateDevicePointerEvents = true;

  Future<TestGesture> press(Offset at, {int pointer = 1}) async {
    final g = TestGesture(
      pointer: pointer,
      dispatcher: (event) async => binding.handlePointerEventForSource(event, source: TestBindingEventSource.device),
    );
    await g.down(at);
    return g;
  }

  // Taps also go through the device pointer path; tester.tap would make
  // the live binding paint a crosshair at the tap position.
  var tapPointer = 20;
  Future<void> tap(WidgetTester tester, Finder target) async {
    final g = await press(tester.getCenter(target), pointer: tapPointer++);
    await tester.pump(const Duration(milliseconds: 60));
    await g.up();
    await tester.pump();
  }

  Future<void> wait(WidgetTester tester, int ms) async {
    await Future<void>.delayed(Duration(milliseconds: ms));
    await tester.pump();
  }

  Future<void> shot(String name) async {
    if (Platform.isAndroid) {
      // binding.takeScreenshot can hang on Android emulators. Instead, print
      // a marker that a host-side watcher turns into `adb exec-out screencap`
      // of the real display, and keep the app live while it captures.
      // ignore: avoid_print
      print('MOTION_SHOT:$name');
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      return;
    }
    await binding.takeScreenshot(name);
  }

  Future<void> open(WidgetTester tester, String id) async {
    final card = find.byKey(ValueKey('card-$id'));
    await tester.scrollUntilVisible(card, 220, scrollable: find.byType(Scrollable).first);
    await wait(tester, 300);
    await tap(tester, card);
    await wait(tester, 1100);
  }

  Future<void> back(WidgetTester tester) async {
    await tap(tester, find.byKey(const ValueKey('shell-back')));
    await wait(tester, 900);
  }

  Future<void> smoothDrag(
    WidgetTester tester,
    Offset from,
    Offset by, {
    int steps = 30,
    int frameMs = 16,
    Future<void> Function(int step)? during,
  }) async {
    final g = await press(from);
    for (var i = 1; i <= steps; i++) {
      await g.moveBy(by / steps.toDouble());
      await wait(tester, frameMs);
      if (during != null) await during(i);
    }
    await g.up();
  }

  testWidgets('MOTION tour', (tester) async {
    await tester.pumpWidget(const MotionApp());
    await wait(tester, 2200);
    await shot('00_gallery');

    // 01 Light switch.
    await tap(tester, find.byKey(const ValueKey('card-light-switch')));
    await wait(tester, 260);
    await shot('01_hero_transition');
    await wait(tester, 900);
    await shot('01_light_day');
    final handle = tester.getCenter(find.byKey(const ValueKey('light-cord-handle')));
    await smoothDrag(
      tester,
      handle,
      const Offset(14, 170),
      steps: 26,
      during: (i) async {
        if (i == 20) await shot('01_light_pull');
      },
    );
    await wait(tester, 380);
    await shot('01_light_reveal');
    await wait(tester, 1400);
    await shot('01_light_night');
    await back(tester);

    // 02 Receipt.
    await open(tester, 'receipt-print');
    await shot('02_receipt_order');
    await tap(tester, find.byKey(const ValueKey('receipt-pay')));
    await wait(tester, 500);
    await shot('02_receipt_processing');
    await wait(tester, 1500);
    await shot('02_receipt_printing');
    await wait(tester, 1500);
    await shot('02_receipt_printing_late');
    await wait(tester, 2200);
    await shot('02_receipt_settled');
    await back(tester);

    // 03 Coin jar.
    await open(tester, 'coin-jar');
    await shot('03_jar_initial');
    await tap(tester, find.byKey(const ValueKey('jar-deposit')));
    await wait(tester, 330);
    await shot('03_jar_coin_flight');
    await wait(tester, 280);
    await shot('03_jar_coin_impact');
    await wait(tester, 1800);
    await shot('03_jar_settled');
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.byKey(const ValueKey('jar-deposit')));
      await wait(tester, 260);
    }
    await wait(tester, 2600);
    await shot('03_jar_after_four');
    await back(tester);

    // 04 Polaroid.
    await open(tester, 'polaroid');
    await shot('04_polaroid_viewfinder');
    await tap(tester, find.byKey(const ValueKey('polaroid-shutter')));
    await wait(tester, 150);
    await shot('04_polaroid_iris');
    await wait(tester, 500);
    await shot('04_polaroid_eject');
    await wait(tester, 2200);
    await shot('04_polaroid_developing');
    await wait(tester, 5500);
    await shot('04_polaroid_developed');
    await back(tester);

    // 05 Ticket.
    await open(tester, 'ticket-tear');
    await shot('05_ticket_initial');
    final perf = tester.getTopLeft(find.byKey(const ValueKey('ticket-perforation')));
    final ticketW = tester.getSize(find.byKey(const ValueKey('ticket-surface'))).width;
    await smoothDrag(
      tester,
      perf + const Offset(16, 0),
      Offset(ticketW * 0.92, 18),
      steps: 40,
      frameMs: 22,
      during: (i) async {
        if (i == 18) await shot('05_ticket_tearing');
      },
    );
    await wait(tester, 520);
    await shot('05_ticket_falling');
    await wait(tester, 1300);
    await shot('05_ticket_admitted');
    await back(tester);

    // 06 Sticker.
    await open(tester, 'sticker-peel');
    await wait(tester, 2300);
    await shot('06_sticker_stuck');
    final sc = tester.getCenter(find.byKey(const ValueKey('sticker-slot')));
    // A short peel that springs back.
    await smoothDrag(
      tester,
      sc + const Offset(42, 42),
      const Offset(-60, -50),
      steps: 16,
      during: (i) async {
        if (i == 16) await shot('06_sticker_peel_small');
      },
    );
    await wait(tester, 900);
    // A full peel.
    await smoothDrag(
      tester,
      sc + const Offset(44, 40),
      const Offset(-210, -190),
      steps: 34,
      frameMs: 20,
      during: (i) async {
        if (i == 14) await shot('06_sticker_peel_mid');
        if (i == 24) await shot('06_sticker_peel_deep');
      },
    );
    await wait(tester, 520);
    await shot('06_sticker_flying');
    await wait(tester, 1200);
    await shot('06_sticker_collected');
    await back(tester);

    // 07 Voice orb.
    await open(tester, 'voice-orb');
    await shot('07_orb_idle');
    await tap(tester, find.byKey(const ValueKey('orb')));
    await wait(tester, 1500);
    await shot('07_orb_listening');
    await wait(tester, 2600);
    await shot('07_orb_processing');
    await wait(tester, 2400);
    await shot('07_orb_speaking');
    await back(tester);

    // 08 Safe dial.
    await open(tester, 'safe-dial');
    await shot('08_safe_locked');
    final dial = find.byKey(const ValueKey('safe-dial'));
    final dc = tester.getCenter(dial);
    final dr = tester.getSize(dial).width * 0.36;
    var fingerAngle = -math.pi / 2;
    Future<void> turn(int numbers) async {
      // The dial turns 0.93x the finger, so overshoot the finger to match.
      final total = numbers * DialMechanics.step / 0.93;
      final steps = math.max(12, numbers.abs() * 2);
      final g = await press(dc + Offset(math.cos(fingerAngle), math.sin(fingerAngle)) * dr);
      for (var i = 1; i <= steps; i++) {
        fingerAngle += total / steps;
        await g.moveTo(dc + Offset(math.cos(fingerAngle), math.sin(fingerAngle)) * dr);
        await wait(tester, 14);
      }
      await g.up();
      await wait(tester, 700);
    }

    await turn(-24);
    await shot('08_safe_first');
    await turn(16);
    await turn(-53);
    await shot('08_safe_third');
    await wait(tester, 1300);
    await shot('08_safe_bolts');
    await wait(tester, 1700);
    await shot('08_safe_open');
    await back(tester);

    // 09 Island timer.
    await open(tester, 'island-timer');
    await wait(tester, 700);
    await shot('09_island_expanded');
    await wait(tester, 2800);
    await shot('09_island_compact');
    final toggle = find.byKey(const ValueKey('live-activity-toggle'));
    if (toggle.evaluate().isNotEmpty) {
      await tap(tester, toggle);
      await wait(tester, 1200);
      await shot('09_island_live_started');
      // A host-side script watches for this marker, backgrounds the app and
      // screenshots the real system Dynamic Island with `simctl`.
      // ignore: avoid_print
      print('MOTION_MARKER_LIVE_STARTED');
      await wait(tester, 16000);
    }
    await back(tester);

    // 10 Map to globe.
    await open(tester, 'map-to-globe');
    await shot('10_globe_flat');
    final gc = tester.getCenter(find.byKey(const ValueKey('globe-canvas')));
    final g1 = await press(gc - const Offset(30, 0), pointer: 6);
    final g2 = await press(gc + const Offset(30, 0), pointer: 7);
    for (var i = 1; i <= 40; i++) {
      await g1.moveBy(const Offset(-2.2, 0));
      await g2.moveBy(const Offset(2.2, 0));
      await wait(tester, 20);
      if (i == 6) await shot('10_globe_curving');
      if (i == 12) await shot('10_globe_rolling');
    }
    await g1.up();
    await g2.up();
    await wait(tester, 1200);
    await shot('10_globe_sphere');
    await smoothDrag(tester, gc + const Offset(-60, 0), const Offset(140, 30), steps: 18);
    await wait(tester, 500);
    await shot('10_globe_rotated');
    await tap(tester, find.byKey(const ValueKey('destination-1')));
    // Mid-flight: the great-circle route arc is drawn only while flying.
    await wait(tester, 450);
    await shot('10_globe_flight');
    await wait(tester, 1100);
    await shot('10_globe_flyto');
    await back(tester);
    await shot('11_gallery_end');
    if (Platform.isAndroid) {
      // Give the host-side capture time to finish the last frames.
      await wait(tester, 4000);
    }
  });
}
