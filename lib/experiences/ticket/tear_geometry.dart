import 'dart:ui';

import '../../core/motion_math.dart';

/// Geometry for a paper tear along a horizontal perforation.
///
/// Both pieces of the ticket share one deterministic irregular edge, so the
/// fibres on the stub match the fibres on the body exactly — as they do on
/// real torn paper.
class TearEdge {
  TearEdge({required this.width, required this.lineY, int seed = 9, double amplitude = 2.6})
    : _offsets = _build(width, seed, amplitude);

  final double width;
  final double lineY;
  final List<double> _offsets;

  static const double step = 3;

  static List<double> _build(double width, int seed, double amp) {
    final rng = Seeded(seed);
    final n = (width / step).ceil() + 1;
    final out = <double>[];
    var drift = 0.0;
    for (var i = 0; i < n; i++) {
      // Low-frequency wander + high-frequency fibre spikes.
      drift = drift * 0.82 + rng.range(-1, 1) * 0.55;
      final spike = rng.next() < 0.18 ? rng.range(-1, 1) * amp * 0.9 : 0.0;
      out.add((noise1(i * 0.21, seed) * amp * 0.7 + drift + spike).clamp(-amp * 1.6, amp * 1.6));
    }
    return out;
  }

  double offsetAt(double x) {
    final i = (x / step).clamp(0.0, _offsets.length - 1.001);
    final i0 = i.floor();
    return lerp(_offsets[i0], _offsets[i0 + 1], i - i0);
  }

  /// Irregular polyline from x0 to x1 (in either direction).
  void addEdge(Path path, double x0, double x1) {
    final dir = x1 >= x0 ? 1 : -1;
    var x = x0;
    while ((x1 - x) * dir > 0) {
      path.lineTo(x, lineY + offsetAt(x));
      x += step * dir;
    }
    path.lineTo(x1, lineY + offsetAt(x1));
  }
}

/// Maps a finger x position to tear progress. The tear can only advance:
/// paper does not un-tear.
double advanceTear(double current, double fingerX, double width) {
  final p = clamp01(fingerX / width);
  return p > current ? p : current;
}

/// Angle (radians, negative = left end droops) of the torn flap for tear
/// progress [p] and the finger's vertical displacement [dy].
double flapAngle(double p, double dy) {
  final droop = -0.16 * smoothstep(0, 1, p);
  final pull = -(dy / 140).clamp(-0.25, 0.35) * smoothstep(0, 0.2, p);
  return droop + pull;
}
