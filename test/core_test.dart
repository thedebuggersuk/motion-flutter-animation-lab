import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:motion/core/money.dart';
import 'package:motion/core/motion_math.dart';
import 'package:motion/experiences/receipt/receipt_model.dart';

void main() {
  group('formatGbp', () {
    test('formats pence with grouping', () {
      expect(formatGbp(0), '£0.00');
      expect(formatGbp(5), '£0.05');
      expect(formatGbp(765), '£7.65');
      expect(formatGbp(126000), '£1,260.00');
      expect(formatGbp(123456789), '£1,234,567.89');
      expect(formatGbp(-250), '-£2.50');
      expect(formatGbp(126000, showPence: false), '£1,260');
    });

    test('VAT contained in a 20% inclusive total', () {
      expect(vatIncluded(600), 100);
      expect(vatIncluded(765), 128);
      expect(vatIncluded(0), 0);
    });
  });

  group('CoffeeOrder', () {
    test('sample order totals', () {
      expect(CoffeeOrder.sample.totalPence, 765);
      expect(CoffeeOrder.sample.total, '£7.65');
      expect(CoffeeOrder.sample.vat, '£1.28');
    });
  });

  group('steppedFeed', () {
    test('is monotonic and pinned at both ends', () {
      expect(steppedFeed(0), closeTo(0, 1e-9));
      expect(steppedFeed(1), closeTo(1, 1e-9));
      var last = -1.0;
      for (var i = 0; i <= 2000; i++) {
        final v = steppedFeed(i / 2000);
        expect(v, greaterThanOrEqualTo(last - 1e-12));
        last = v;
      }
    });
  });

  group('motion math', () {
    test('wrapAngle stays within (-pi, pi]', () {
      for (var a = -20.0; a < 20; a += 0.37) {
        final w = wrapAngle(a);
        expect(w, inInclusiveRange(-math.pi, math.pi));
        expect(math.sin(w), closeTo(math.sin(a), 1e-9));
        expect(math.cos(w), closeTo(math.cos(a), 1e-9));
      }
    });

    test('dampedStep starts at 0 and settles at 1', () {
      expect(dampedStep(0), closeTo(0, 1e-9));
      expect(dampedStep(3), closeTo(1, 1e-3));
    });

    test('Seeded is deterministic and in [0, 1)', () {
      final a = Seeded(42), b = Seeded(42);
      for (var i = 0; i < 500; i++) {
        final x = a.next();
        expect(x, b.next());
        expect(x, inInclusiveRange(0, 1));
        expect(x, lessThan(1));
      }
      expect(Seeded(1).next(), isNot(Seeded(2).next()));
    });

    test('smoothstep and interval clamp', () {
      expect(smoothstep(0, 1, -1), 0);
      expect(smoothstep(0, 1, 2), 1);
      expect(smoothstep(0, 1, 0.5), closeTo(0.5, 1e-9));
      expect(interval(5, 0, 10), 0.5);
    });
  });
}
