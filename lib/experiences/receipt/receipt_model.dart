import 'dart:math' as math;

import '../../core/money.dart';

class OrderLine {
  const OrderLine(this.quantity, this.name, this.pence, {this.modifier = false});

  final int quantity;
  final String name;
  final int pence;
  final bool modifier;
}

/// The simulated order. No payment is ever processed.
class CoffeeOrder {
  const CoffeeOrder(this.lines);

  final List<OrderLine> lines;

  int get totalPence => lines.fold(0, (sum, l) => sum + l.quantity * l.pence);
  int get vatPence => vatIncluded(totalPence);

  String get total => formatGbp(totalPence);
  String get vat => formatGbp(vatPence);

  static const sample = CoffeeOrder([
    OrderLine(1, 'Flat White', 380),
    OrderLine(1, 'Oat milk', 45, modifier: true),
    OrderLine(1, 'Pistachio Bun', 340),
  ]);
}

/// Thermal printers feed in discrete line steps. This maps linear time to
/// a monotonic, stepped feed: each step accelerates then pauses, giving the
/// characteristic "tk-tk-tk" motion. Derivative is always >= 0.
double steppedFeed(double t, {int steps = 11, double strength = 0.85}) {
  if (t <= 0) return 0;
  if (t >= 1) return 1;
  const twoPi = 6.283185307179586;
  final n = steps.toDouble();
  // t - sin(2πnt)/(2πn) has zero velocity at every step boundary.
  final stepped = t - strength * math.sin(twoPi * n * t) / (twoPi * n);
  return stepped.clamp(0.0, 1.0);
}
