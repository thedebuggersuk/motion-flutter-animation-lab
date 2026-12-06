import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motion/gallery/experiences.dart';
import 'package:motion/main.dart';

/// Records frame build and raster times while each experience opens and
/// plays its primary interaction. Run in profile mode on a real device for
/// representative numbers:
///
///   flutter drive --profile --driver=test_driver/perf_driver.dart \
///     --target=integration_test/perf_test.dart -d DEVICE_ID
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester tester, int ms) async {
    await Future<void>.delayed(Duration(milliseconds: ms));
    await tester.pump();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    if (f.evaluate().isNotEmpty) await tester.tap(f, warnIfMissed: false);
  }

  testWidgets('frame timings per experience', (tester) async {
    await tester.pumpWidget(const MotionApp());
    await wait(tester, 1500);

    await binding.watchPerformance(() async => wait(tester, 4000), reportKey: 'gallery');

    for (final e in experiences) {
      final card = find.byKey(ValueKey('card-${e.id}'));
      await tester.scrollUntilVisible(card, 220, scrollable: find.byType(Scrollable).first);
      await wait(tester, 300);
      await binding.watchPerformance(() async {
        await tester.tap(card);
        await wait(tester, 1200);
        switch (e.id) {
          case 'receipt-print':
            await tapKey(tester, 'receipt-pay');
            await wait(tester, 5000);
          case 'coin-jar':
            for (var i = 0; i < 3; i++) {
              await tapKey(tester, 'jar-deposit');
              await wait(tester, 900);
            }
            await wait(tester, 1500);
          case 'polaroid':
            await tapKey(tester, 'polaroid-shutter');
            await wait(tester, 5000);
          case 'voice-orb':
            await tapKey(tester, 'orb');
            await wait(tester, 6000);
          case 'map-to-globe':
            await tapKey(tester, 'globe-toggle');
            await wait(tester, 2500);
            await tapKey(tester, 'destination-1');
            await wait(tester, 2000);
          default:
            await wait(tester, 3000);
        }
        await tester.tap(find.byKey(const ValueKey('shell-back')));
        await wait(tester, 900);
      }, reportKey: e.id);
    }
  });
}
