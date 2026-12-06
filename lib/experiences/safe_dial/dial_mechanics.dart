import 'dart:math' as math;

/// Mechanics of a 100-position combination dial. Pure and unit-tested.
abstract final class DialMechanics {
  static const int positions = 100;
  static const double step = 2 * math.pi / positions;

  /// Number under the fixed index mark for a dial rotated by [angle]
  /// (radians, clockwise positive). Turning clockwise brings lower numbers
  /// to the top, as on a physical dial.
  static int numberAt(double angle) {
    final n = (-angle / step).round() % positions;
    return n < 0 ? n + positions : n;
  }

  /// Angle that puts [number] under the index mark, nearest to [near].
  static double angleFor(int number, {double near = 0}) {
    final base = -number * step;
    final turns = ((near - base) / (2 * math.pi)).round();
    return base + turns * 2 * math.pi;
  }

  /// Nearest detent angle to [angle].
  static double snap(double angle) => (angle / step).round() * step;

  /// Mechanical detents: the displayed dial lags the finger near each
  /// notch and then catches up, so it "clicks" into numbers. Continuous
  /// and monotonic in [raw].
  static double detent(double raw, {double stickiness = 1.9}) {
    final base = snap(raw);
    final off = raw - base;
    final x = (off / (step / 2)).clamp(-1.0, 1.0);
    final shaped = x.sign * math.pow(x.abs(), stickiness);
    return base + shaped * step / 2;
  }
}

enum ComboResult { progress, wrong, unlocked, ignored }

/// Three-number combination lock.
class ComboLock {
  ComboLock(this.code) : assert(code.isNotEmpty);

  final List<int> code;
  final List<int> entered = [];

  bool get isUnlocked => entered.length == code.length;

  ComboResult enter(int number) {
    if (isUnlocked) return ComboResult.ignored;
    if (code[entered.length] == number) {
      entered.add(number);
      return isUnlocked ? ComboResult.unlocked : ComboResult.progress;
    }
    entered.clear();
    return ComboResult.wrong;
  }

  void reset() => entered.clear();
}
