import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';

/// An original, procedurally painted landscape — a still alpine lake at
/// sunrise. It is the deterministic "camera feed" for the Polaroid
/// experience, so the demo needs no camera hardware or photo licensing.
///
/// [time] gently animates clouds and water shimmer for a live viewfinder;
/// a captured photograph freezes it.
class LakeScenePainter extends CustomPainter {
  const LakeScenePainter({this.time = 0});

  final double time;

  static final Map<Size, _SceneGeometry> _cache = {};

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final g = _cache[size] ??= _SceneGeometry(size);
    if (_cache.length > 8) _cache.remove(_cache.keys.first);
    final w = size.width;
    final h = size.height;
    final horizon = g.horizon;
    final sun = Offset(w * 0.66, horizon - h * 0.075);

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Sky: deep blue overhead through violet to a warm horizon.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, horizon + 2),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, horizon),
          const [Color(0xFF1B2547), Color(0xFF3E4672), Color(0xFF8C7193), Color(0xFFE59A7E), Color(0xFFF8D19B)],
          const [0, 0.3, 0.58, 0.84, 1],
        ),
    );
    // Sun with a wide bloom.
    canvas.drawCircle(
      sun,
      w * 0.75,
      Paint()
        ..shader = ui.Gradient.radial(
          sun,
          w * 0.75,
          const [Color(0x99FFE4B0), Color(0x33FFC58C), Color(0x00FFC58C)],
          const [0, 0.25, 1],
        ),
    );
    canvas.drawCircle(sun, w * 0.038, Paint()..color = const Color(0xFFFFF6DE));

    // High cirrus, lit from below, drifting slowly.
    for (var i = 0; i < g.clouds.length; i++) {
      final (cx, cy, cw, ch, a) = g.clouds[i];
      final x = ((cx + time * 0.004 * (1 + i * 0.15)) % 1.4 - 0.2) * w;
      final r = Rect.fromCenter(center: Offset(x, cy * h), width: cw * w, height: ch * h);
      canvas.drawOval(
        r,
        Paint()
          ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [
            const Color(0xFFB9A3C2).withValues(alpha: 0),
            const Color(0xFFFFC4A2).withValues(alpha: a),
          ]),
      );
    }

    // Mountain layers, far to near: each lit on its sun-facing slopes and
    // fading into haze at its base (aerial perspective).
    for (var i = 0; i < g.ridges.length; i++) {
      final path = g.ridges[i];
      final (top, base) = _ridgeColors[i];
      canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(0, h * 0.18), Offset(0, horizon), [top, base]));
      canvas.save();
      canvas.clipPath(path);
      // Sun-side light falls off across the range.
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, horizon),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(sun, w * 0.7, [
            const Color(0xFFFFB98A).withValues(alpha: 0.22 - i * 0.06),
            const Color(0x00FFB98A),
          ]),
      );
      // Rock striation and snow on the far range.
      if (i == 0) {
        canvas.drawPath(g.snow, Paint()..color = const Color(0xFFF3E1E4).withValues(alpha: 0.75));
      }
      canvas.drawPath(
        g.striations[i],
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = Colors.black.withValues(alpha: 0.10 + i * 0.03),
      );
      canvas.restore();
      // Haze between layers.
      canvas.drawRect(
        Rect.fromLTWH(0, horizon - h * (0.16 - i * 0.04), w, h * (0.16 - i * 0.04)),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, horizon - h * (0.16 - i * 0.04)), Offset(0, horizon), [
            const Color(0x00E6A58C),
            const Color(0xFFE6A58C).withValues(alpha: 0.28 - i * 0.07),
          ]),
      );
    }

    // Forested shore.
    canvas.drawPath(g.forest, Paint()..color = const Color(0xFF141B2C));

    // Lake: sky gradient, then a mirrored, ripple-broken reflection.
    final water = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.save();
    canvas.clipRect(water);
    canvas.drawRect(
      water,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, horizon),
          Offset(0, h),
          const [Color(0xFFE7A585), Color(0xFF7A6488), Color(0xFF26294A), Color(0xFF10142A)],
          const [0, 0.22, 0.6, 1],
        ),
    );
    const strips = 28;
    final depth = h - horizon;
    for (var k = 0; k < strips; k++) {
      final y0 = horizon + depth * k / strips;
      final y1 = horizon + depth * (k + 1) / strips;
      final dx = math.sin(k * 1.9 + time * 1.6) * (0.4 + k * 0.12);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, y0, w, y1 + 0.5));
      canvas.translate(dx, horizon * 2);
      canvas.scale(1, -1);
      for (var i = 0; i < g.ridges.length; i++) {
        final (top, base) = _ridgeColors[i];
        canvas.drawPath(
          g.ridges[i],
          Paint()..color = Color.lerp(Color.lerp(top, base, 0.5), const Color(0xFF151A30), 0.35 + i * 0.1)!,
        );
      }
      canvas.drawPath(g.forest, Paint()..color = const Color(0xFF0E1322));
      canvas.restore();
    }
    // Reflection loses contrast with depth.
    canvas.drawRect(
      water,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, horizon), Offset(0, h), [
          const Color(0xFF2B2A4C).withValues(alpha: 0.15),
          const Color(0xFF10142A).withValues(alpha: 0.55),
        ]),
    );
    // Sun glitter: a column of short highlights below the sun.
    final glint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < g.glints.length; i++) {
      final (fy, fx, len) = g.glints[i];
      final y = horizon + depth * fy;
      final twinkle = 0.5 + 0.5 * math.sin(time * 3 + i * 2.3);
      final spread = 0.04 + fy * 0.22;
      final x = sun.dx + (fx - 0.5) * w * spread * 2;
      glint
        ..strokeWidth = 0.8 + fy * 1.4
        ..color = const Color(0xFFFFE9C4).withValues(alpha: (0.75 - fy * 0.6) * twinkle);
      canvas.drawLine(Offset(x - len * w / 2, y), Offset(x + len * w / 2, y), glint);
    }
    canvas.restore();

    // Low mist lying on the water at the shore.
    final mistY = horizon - h * 0.012;
    canvas.drawRect(
      Rect.fromLTWH(0, mistY - h * 0.03, w, h * 0.07),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, mistY - h * 0.03),
          Offset(0, mistY + h * 0.04),
          [
            const Color(0x00F2C7AE),
            const Color(0xFFF2C7AE).withValues(alpha: 0.35 + 0.05 * math.sin(time * 0.5)),
            const Color(0x00F2C7AE),
          ],
          const [0, 0.5, 1],
        ),
    );

    // Jetty receding into the lake, with its reflection.
    canvas.drawPath(g.jetty, Paint()..color = const Color(0xFF0C0F1C));
    canvas.save();
    canvas.translate(0, g.jettyWaterline * 2);
    canvas.scale(1, -1);
    canvas.drawPath(g.jetty, Paint()..color = const Color(0xFF0C0F1C).withValues(alpha: 0.45));
    canvas.restore();

    // Lens vignette and film grain.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          size.center(Offset.zero),
          w * 0.9,
          const [Color(0x00000000), Color(0x66000000)],
          const [0.55, 1],
        ),
    );
    canvas.drawRawPoints(
      ui.PointMode.points,
      g.grainLight,
      Paint()
        ..strokeWidth = 1
        ..color = const Color(0x14FFFFFF),
    );
    canvas.drawRawPoints(
      ui.PointMode.points,
      g.grainDark,
      Paint()
        ..strokeWidth = 1
        ..color = const Color(0x1A000000),
    );
    canvas.restore();
  }

  static const _ridgeColors = [
    (Color(0xFF9A87A8), Color(0xFFC89A9A)),
    (Color(0xFF66638A), Color(0xFF9A7C92)),
    (Color(0xFF3A4064), Color(0xFF5B5675)),
  ];

  @override
  bool shouldRepaint(LakeScenePainter old) => old.time != time;
}

/// Static geometry of the scene for one size, built once.
class _SceneGeometry {
  _SceneGeometry(Size size) : horizon = size.height * 0.6 {
    final w = size.width;
    final h = size.height;
    ridges = [_ridge(w, h, 0.33, 0.21, 3), _ridge(w, h, 0.42, 0.15, 11), _ridge(w, h, 0.5, 0.1, 23)];
    striations = [for (var i = 0; i < 3; i++) _striation(w, h, 31 + i * 7, 0.2 + i * 0.08)];
    snow = _snow(w, h);
    forest = _forest(w, h);
    final jw = w * 0.012;
    jettyWaterline = h * 0.86;
    jetty = Path()
      // Deck: a trapezoid narrowing as it recedes towards the middle.
      ..moveTo(-w * 0.02, h * 0.95)
      ..lineTo(w * 0.24, h * 0.95)
      ..lineTo(w * 0.36, h * 0.83)
      ..lineTo(w * 0.3, h * 0.83)
      ..close();
    for (var i = 0; i < 5; i++) {
      final t = i / 4;
      final x = lerp(w * 0.03, w * 0.33, t);
      final y = lerp(h * 0.955, h * 0.834, t);
      final ph = lerp(h * 0.05, h * 0.022, t);
      jetty.addRect(Rect.fromLTWH(x, y, jw * (1 - t * 0.6), ph));
    }
    final rng = Seeded(17);
    clouds = [
      for (var i = 0; i < 6; i++)
        (rng.next(), 0.08 + i * 0.05, rng.range(0.25, 0.5), rng.range(0.012, 0.025), rng.range(0.25, 0.5)),
    ];
    glints = [for (var i = 0; i < 40; i++) (math.pow(rng.next(), 1.6).toDouble(), rng.next(), rng.range(0.01, 0.05))];
    final light = <double>[], dark = <double>[];
    final count = (w * h / 90).round().clamp(200, 2600);
    for (var i = 0; i < count; i++) {
      (rng.next() > 0.5 ? light : dark)
        ..add(rng.next() * w)
        ..add(rng.next() * h);
    }
    grainLight = Float32List.fromList(light);
    grainDark = Float32List.fromList(dark);
  }

  final double horizon;
  late final List<Path> ridges;
  late final List<Path> striations;
  late final Path snow;
  late final Path forest;
  late final Path jetty;
  late final double jettyWaterline;
  late final List<(double, double, double, double, double)> clouds;
  late final List<(double, double, double)> glints;
  late final Float32List grainLight;
  late final Float32List grainDark;

  double _ridgeY(double w, double h, double x, double base, double amp, int seed) {
    final n =
        noise1(x / w * 4.2, seed) * 0.6 + noise1(x / w * 11, seed + 1) * 0.25 + noise1(x / w * 26, seed + 2) * 0.08;
    final peak = math.pow(1 - (x / w - 0.5).abs() * 0.7, 2).toDouble();
    return h * (base + 0.02) - n * h * amp * 0.6 - peak * h * amp * 0.5 + h * amp * 0.4;
  }

  Path _ridge(double w, double h, double base, double amp, int seed) {
    final p = Path()..moveTo(0, horizon + 2);
    for (var x = 0.0; x <= w + 4; x += w / 120) {
      p.lineTo(x, _ridgeY(w, h, x, base, amp, seed));
    }
    p
      ..lineTo(w, horizon + 2)
      ..close();
    return p;
  }

  /// Snow on the far range: everything above a wavy snow line.
  Path _snow(double w, double h) {
    final p = Path()..moveTo(0, 0);
    for (var x = 0.0; x <= w + 4; x += w / 80) {
      p.lineTo(x, h * (0.25 + noise1(x / w * 9, 41) * 0.025));
    }
    p
      ..lineTo(w, 0)
      ..close();
    return p;
  }

  /// Diagonal gullies that give the rock some structure.
  Path _striation(double w, double h, int seed, double top) {
    final rng = Seeded(seed);
    final p = Path();
    for (var i = 0; i < 40; i++) {
      final x = rng.next() * w;
      final y = h * rng.range(top, horizon / h);
      final len = h * rng.range(0.02, 0.06);
      final dir = rng.next() > 0.5 ? 1 : -1;
      p
        ..moveTo(x, y)
        ..lineTo(x + dir * len * 0.5, y + len);
    }
    return p;
  }

  /// Layered conifers along the shore, denser on the left.
  Path _forest(double w, double h) {
    final rng = Seeded(5);
    final p = Path()..addRect(Rect.fromLTWH(0, horizon - h * 0.006, w, h * 0.008));
    for (var x = -8.0; x < w + 8; x += w * rng.range(0.008, 0.016)) {
      final density = 1 - (x / w) * 0.55;
      final th = h * rng.range(0.025, 0.075) * (0.6 + density);
      final tw = th * rng.range(0.28, 0.36);
      final base = horizon + 0.5;
      const tiers = 4;
      for (var t = 0; t < tiers; t++) {
        final f = t / tiers;
        final ty = base - th * f * 0.85;
        final tWidth = tw * (1 - f * 0.7);
        p
          ..moveTo(x, ty - th * 0.38)
          ..lineTo(x + tWidth / 2, ty)
          ..lineTo(x - tWidth / 2, ty)
          ..close();
      }
      p
        ..moveTo(x, base - th)
        ..lineTo(x + tw * 0.08, base - th * 0.7)
        ..lineTo(x - tw * 0.08, base - th * 0.7)
        ..close();
    }
    return p;
  }
}

/// Instant-film development as a colour matrix. At 0 the exposure is a
/// flat, cool grey-green; contrast and saturation emerge, with an early
/// cyan cast that warms as the dyes finish migrating.
List<double> developMatrix(double d) {
  final t = clamp01(d);
  final contrast = lerp(0.18, 1.04, easeOutCubic(t));
  final sat = smoothstep(0.15, 1.0, t);
  // Neutral base the image emerges from.
  const base = [0.43, 0.47, 0.46];
  final cyan = math.sin(t * math.pi) * 0.06;
  final warm = smoothstep(0.7, 1, t) * 0.025;

  // Saturation matrix (Rec. 709 luma).
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final s = sat;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  final m = [
    [sr + s, sg, sb],
    [sr, sg + s, sb],
    [sr, sg, sb + s],
  ];
  final out = <double>[];
  final tints = [warm - cyan * 0.6, cyan * 0.3, cyan - warm * 0.5];
  for (var row = 0; row < 3; row++) {
    out
      ..add(m[row][0] * contrast)
      ..add(m[row][1] * contrast)
      ..add(m[row][2] * contrast)
      ..add(0)
      ..add(((1 - contrast) * base[row] + tints[row]) * 255);
  }
  out.addAll([0, 0, 0, 1, 0]);
  return out;
}
