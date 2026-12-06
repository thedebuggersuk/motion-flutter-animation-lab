import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion/gallery/experiences.dart';
import 'package:motion/gallery/gallery_page.dart';
import 'package:motion/main.dart';

/// Phone sizes from a compact handset to a large one, plus a tablet.
const _sizes = <String, Size>{'small phone': Size(320, 568), 'large phone': Size(440, 956), 'tablet': Size(820, 1180)};

void _setSize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  test('registry lists ten uniquely identified experiences', () {
    expect(experiences, hasLength(10));
    expect(experiences.map((e) => e.id).toSet(), hasLength(10));
    expect(experiences.map((e) => e.number), List.generate(10, (i) => i + 1));
  });

  for (final entry in _sizes.entries) {
    testWidgets('gallery renders every card on a ${entry.key}', (tester) async {
      _setSize(tester, entry.value);
      await tester.pumpWidget(const MotionApp());
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(GalleryPage), findsOneWidget);
      for (final e in experiences) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('card-${e.id}')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(ValueKey('card-${e.id}')), findsOneWidget);
      }
    });
  }

  for (final e in experiences) {
    for (final entry in _sizes.entries) {
      testWidgets('${e.numberLabel} ${e.title} builds without overflow on a ${entry.key}', (tester) async {
        _setSize(tester, entry.value);
        await tester.pumpWidget(
          MaterialApp(debugShowCheckedModeBanner: false, home: Builder(builder: (context) => e.builder(context))),
        );
        // Pages run continuous tickers, so advance time rather than settle.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byKey(const ValueKey('shell-back')), findsOneWidget);
        expect(find.byKey(const ValueKey('shell-replay')), findsOneWidget);

        // Replay must be safe at any point.
        await tester.tap(find.byKey(const ValueKey('shell-replay')));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
