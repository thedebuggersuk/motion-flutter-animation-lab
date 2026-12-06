enum OrderPhase { preparing, onTheWay, arriving, delivered }

/// A compressed, deterministic demo order that runs in real time so the
/// in-app countdown and the native Live Activity show identical values.
class OrderTimeline {
  const OrderTimeline({
    this.total = const Duration(seconds: 60),
    this.preparing = const Duration(seconds: 15),
    this.arriving = const Duration(seconds: 8),
  });

  final Duration total;
  final Duration preparing;
  final Duration arriving;

  OrderPhase phaseAt(Duration elapsed) {
    if (elapsed >= total) return OrderPhase.delivered;
    if (elapsed < preparing) return OrderPhase.preparing;
    if (elapsed >= total - arriving) return OrderPhase.arriving;
    return OrderPhase.onTheWay;
  }

  Duration remaining(Duration elapsed) {
    final r = total - elapsed;
    return r.isNegative ? Duration.zero : r;
  }

  double progress(Duration elapsed) => (elapsed.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

  /// Countdown text, rounded up so it reads 1:00 → 0:01 → 0:00.
  static String format(Duration d) {
    final secs = (d.inMilliseconds / 1000).ceil();
    final m = secs ~/ 60;
    final s = secs % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String label(OrderPhase p) => switch (p) {
    OrderPhase.preparing => 'Order in',
    OrderPhase.onTheWay => 'In the wok',
    OrderPhase.arriving => 'Packing',
    OrderPhase.delivered => 'Ready to collect',
  };

  /// Identifier shared with the native Live Activity widget.
  static String wireName(OrderPhase p) => switch (p) {
    OrderPhase.preparing => 'preparing',
    OrderPhase.onTheWay => 'onTheWay',
    OrderPhase.arriving => 'arriving',
    OrderPhase.delivered => 'delivered',
  };
}
