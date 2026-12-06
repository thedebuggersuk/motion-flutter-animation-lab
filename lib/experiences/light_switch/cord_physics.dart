import 'dart:math' as math;
import 'dart:ui';

/// A 2D damped spring holding the cord's handle at rest.
///
/// The handle is displaced by the finger while dragging; when released the
/// spring integrates with semi-implicit Euler at a fixed sub-step so the
/// motion is frame-rate independent (60, 90 and 120 Hz behave identically).
class CordSpring {
  CordSpring({this.stiffness = 210, this.damping = 8.5});

  final double stiffness;
  final double damping;

  Offset displacement = Offset.zero;
  Offset velocity = Offset.zero;

  bool get atRest => displacement.distance < 0.15 && velocity.distance < 2;

  void step(double dt) {
    const h = 1 / 240;
    var remaining = dt.clamp(0, 1 / 20).toDouble();
    while (remaining > 1e-6) {
      final s = math.min(h, remaining);
      final acc = displacement * -stiffness - velocity * damping;
      velocity += acc * s;
      displacement += velocity * s;
      remaining -= s;
    }
    if (atRest) {
      displacement = Offset.zero;
      velocity = Offset.zero;
    }
  }
}

/// Rubber-band mapping from raw finger travel to handle displacement.
/// Pulling down is generous but asymptotic; pushing up barely moves.
Offset cordRubberBand(Offset raw, {double maxPull = 150, double maxSway = 46}) {
  final y = raw.dy >= 0 ? maxPull * (1 - math.exp(-raw.dy / maxPull)) : raw.dy * 0.12;
  final x = maxSway * (2 / math.pi) * math.atan(raw.dx / (maxSway * 1.6));
  return Offset(x, y);
}

/// Points along a quadratic Bézier, evenly spaced in parameter.
List<Offset> quadraticPoints(Offset a, Offset c, Offset b, int count) {
  final pts = <Offset>[];
  for (var i = 0; i <= count; i++) {
    final t = i / count;
    final u = 1 - t;
    pts.add(a * (u * u) + c * (2 * u * t) + b * (t * t));
  }
  return pts;
}
