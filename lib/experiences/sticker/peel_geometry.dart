import 'dart:math' as math;
import 'dart:ui';

/// A deformed mesh vertex.
class PeelVertex {
  const PeelVertex(this.position, this.z, this.angle);

  /// Projected 2D position.
  final Offset position;

  /// Height above the surface.
  final double z;

  /// Bend angle: 0 = stuck flat, pi/2 = vertical, pi = flipped over.
  final double angle;

  bool get isBack => angle > math.pi / 2;
  bool get isLifted => angle > 1e-4;
}

/// Cylindrical page-curl deformation used for the sticker peel.
///
/// The user grabs the sticker at [corner] (a point on its edge) and drags
/// it to [finger]. The fold line is placed so that, after wrapping the
/// paper around a cylinder of radius [curlRadius], the corner lands exactly
/// under the finger. Points beyond the fold roll over the cylinder and then
/// lie flat, upside down, on top of the sticker.
class PeelDeformer {
  PeelDeformer({
    required this.corner,
    required this.finger,
    double curlRadius = 16,
    this.perspective = 900,
    this.perspectiveCenter = Offset.zero,
  }) {
    final v = finger - corner;
    length = v.distance;
    if (length < 0.01) {
      normal = const Offset(0, -1);
      radius = curlRadius;
      foldDepth = 0;
      active = false;
      return;
    }
    active = true;
    normal = -v / length; // points from the finger back towards the corner
    // Keep the cylinder small enough for the corner to reach the finger.
    radius = math.min(curlRadius, length / math.pi);
    foldDepth = (length + math.pi * radius) / 2;
  }

  final Offset corner;
  final Offset finger;
  final double perspective;
  final Offset perspectiveCenter;

  late final double length;
  late final Offset normal;
  late final double radius;

  /// Distance from the corner back to the fold line, along [normal].
  late final double foldDepth;
  late final bool active;

  Offset get foldPoint => corner - normal * foldDepth;

  /// Signed distance of [p] past the fold line (positive = peeled side).
  double depthOf(Offset p) {
    final d = p - foldPoint;
    return d.dx * normal.dx + d.dy * normal.dy;
  }

  PeelVertex deform(Offset p) {
    if (!active) return PeelVertex(p, 0, 0);
    final s = depthOf(p);
    if (s <= 0) return PeelVertex(p, 0, 0);
    final onFold = p - normal * s;
    final r = radius;
    double along;
    double z;
    double angle;
    if (s < math.pi * r) {
      angle = s / r;
      along = r * math.sin(angle);
      z = r * (1 - math.cos(angle));
    } else {
      angle = math.pi;
      along = -(s - math.pi * r);
      z = 2 * r;
    }
    var pos = onFold + normal * along;
    // Simple perspective: lifted paper is closer to the viewer.
    final k = perspective / (perspective - z);
    pos = perspectiveCenter + (pos - perspectiveCenter) * k;
    return PeelVertex(pos, z, angle);
  }

  /// Fraction of the sticker (a disc of [radius] around [center]) that has
  /// been lifted, estimated by sampling.
  double liftedFraction(Offset center, double discRadius) {
    if (!active) return 0;
    var lifted = 0;
    var total = 0;
    for (var y = -1.0; y <= 1.0; y += 0.1) {
      for (var x = -1.0; x <= 1.0; x += 0.1) {
        if (x * x + y * y > 1) continue;
        total++;
        if (depthOf(center + Offset(x, y) * discRadius) > 0) lifted++;
      }
    }
    return total == 0 ? 0 : lifted / total;
  }
}

/// Adhesive resistance: the first few pixels barely move the sticker, then
/// it lets go and tracks the finger with slight drag.
Offset peelResistance(Offset raw, {double grip = 16}) {
  final d = raw.distance;
  if (d < 1e-6) return Offset.zero;
  final eff = d < grip ? d * 0.3 : grip * 0.3 + (d - grip) * 0.94;
  return raw * (eff / d);
}
