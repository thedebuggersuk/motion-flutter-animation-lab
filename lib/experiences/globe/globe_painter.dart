import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'globe_projection.dart';

class Destination {
  const Destination(this.name, this.country, this.lat, this.lon);

  final String name;
  final String country;
  final double lat;
  final double lon;

  double get latRad => lat * math.pi / 180;
  double get lonRad => lon * math.pi / 180;
}

const destinations = [
  Destination('Marrakesh', 'Morocco', 31.63, -8.01),
  Destination('Hanoi', 'Vietnam', 21.03, 105.85),
  Destination('Tromsø', 'Norway', 69.65, 18.96),
  Destination('Valparaíso', 'Chile', -33.05, -71.62),
  Destination('Tbilisi', 'Georgia', 41.72, 44.79),
  Destination('Oaxaca', 'Mexico', 17.07, -96.73),
  Destination('Hobart', 'Australia', -42.88, 147.33),
];

/// Paints land dots, graticule, ocean silhouette, atmosphere and pins
/// through one [GlobeProjection], so every element morphs together.
class GlobePainter extends CustomPainter {
  GlobePainter({
    required this.t,
    required this.centerLon,
    required this.tilt,
    required this.selected,
    required this.pulse,
    required this.flatWidth,
    required this.globeRadius,
    this.arcFrom,
    this.arcProgress = 0,
  });

  /// Index of the destination a fly-to started from, if one is in progress.
  final int? arcFrom;

  /// Progress of the fly-to, 0–1.
  final double arcProgress;

  final double t;
  final double centerLon;
  final double tilt;
  final int selected;
  final double pulse;
  final double flatWidth;
  final double globeRadius;

  static const _light = (-0.42, -0.52, 0.74);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final radius = GlobeProjection.radiusFor(t, flatWidth, globeRadius);
    final proj = GlobeProjection(t: t, radius: radius, centerLon: centerLon, tilt: tilt);
    final rho = radius / t.clamp(0.0005, 1.0);
    final globeness = smoothstep(0.35, 1, t);

    // Atmosphere: a thin scattering shell hugging the limb, brighter on the
    // sun side, falling off quickly into space.
    if (globeness > 0) {
      final shell = rho * 1.16;
      const edge = 1 / 1.16;
      canvas.drawCircle(
        c,
        shell,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            shell,
            [
              const Color(0xFF3E7BFF).withValues(alpha: 0),
              const Color(0xFF4F8BFF).withValues(alpha: 0.30 * globeness),
              const Color(0xFF2F64E0).withValues(alpha: 0.10 * globeness),
              const Color(0xFF2F64E0).withValues(alpha: 0),
            ],
            [edge - 0.06, edge + 0.004, edge + 0.04, 1],
          ),
      );
      // Sun-side scattering, offset towards the light.
      final sun = c + Offset(_light.$1, _light.$2) * rho * 0.22;
      canvas.drawCircle(
        sun,
        shell,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            sun,
            shell,
            [
              const Color(0xFF7FB2FF).withValues(alpha: 0),
              const Color(0xFF7FB2FF).withValues(alpha: 0.16 * globeness),
              const Color(0xFF7FB2FF).withValues(alpha: 0),
            ],
            [edge - 0.03, edge + 0.01, edge + 0.07],
          ),
      );
    }

    // Ocean: the projected outline of the whole map rectangle.
    final ocean = _oceanPath(proj, c, rho);
    final bounds = ocean.getBounds();
    // Once the map wraps past a hemisphere, the visible ocean is limited to
    // the sphere's limb; clipping is more robust than a boolean path op.
    final limb = Path()..addOval(Rect.fromCircle(center: c, radius: rho));
    final clipToLimb = t > 0.45;
    // The map outline stops at ±80°; once the sphere is nearly closed, fill
    // the disc underneath so the polar caps read as ocean.
    final oceanShader = ui.Gradient.radial(
      c + Offset(-rho * 0.35 * globeness, -rho * 0.4 * globeness),
      math.max(bounds.width, bounds.height) * 0.75,
      [
        Color.lerp(const Color(0xFF0D1B3D), const Color(0xFF1B3F8A), globeness)!,
        Color.lerp(const Color(0xFF0A1530), const Color(0xFF081430), globeness)!,
      ],
    );
    final closed = smoothstep(0.8, 1, t);
    if (closed > 0) {
      canvas.drawCircle(
        c,
        rho,
        Paint()
          ..shader = oceanShader
          ..color = Colors.black.withValues(alpha: closed),
      );
    }
    canvas.save();
    if (clipToLimb) canvas.clipPath(limb);
    canvas.drawPath(ocean, Paint()..shader = oceanShader);
    canvas.restore();

    // Graticule.
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0xFF9DB8FF).withValues(alpha: 0.09);
    for (var lon = -180; lon < 180; lon += 30) {
      canvas.drawPath(_line(proj, c, (i) => ((-80 + i * 160 / 48) * math.pi / 180, lon * math.pi / 180), 48), grid);
    }
    for (var lat = -60; lat <= 60; lat += 30) {
      canvas.drawPath(_line(proj, c, (i) => (lat * math.pi / 180, (-180 + i * 360 / 96) * math.pi / 180), 96), grid);
    }

    // Land dots, bucketed by brightness so lighting costs a few draw calls.
    final dots = LandDots.instance;
    const buckets = 7;
    final lists = List.generate(buckets, (_) => <double>[]);
    for (var i = 0; i < dots.length; i++) {
      final p = proj.project(dots.lat[i], dots.lon[i]);
      if (p.facing <= 0.02 && t > 0.3) continue;
      final lambert = math.max(0.0, p.nx * _light.$1 + p.ny * _light.$2 + p.facing * _light.$3);
      final lit = 0.22 + 0.78 * lambert;
      final edge = t > 0.3 ? smoothstep(0.02, 0.3, p.facing) : 1.0;
      final b = lerp(0.95, lit, globeness) * lerp(1, edge, globeness);
      final k = (b * (buckets - 1)).round().clamp(0, buckets - 1);
      lists[k]
        ..add(c.dx + p.dx)
        ..add(c.dy + p.dy);
    }
    final dotSize = lerp(flatWidth / 140, 2.4, t).clamp(1.6, 3.2);
    for (var k = 0; k < buckets; k++) {
      if (lists[k].isEmpty) continue;
      final b = k / (buckets - 1);
      // On the globe, dots near the limb are foreshortened; dimmer buckets
      // sit closer to the edge, so they are drawn smaller.
      final sizeK = lerp(1, 0.6 + 0.45 * b, globeness);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(lists[k]),
        Paint()
          ..strokeWidth = dotSize * sizeK
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(const Color(0xFF1E3266), const Color(0xFFD7E4FF), b)!,
      );
    }

    // Terminator shading over the globe.
    if (globeness > 0) {
      canvas.save();
      if (closed > 0.5) {
        // Nearly closed: shade the whole disc, poles included.
        canvas.clipPath(limb);
      } else {
        canvas.clipPath(ocean);
        if (clipToLimb) canvas.clipPath(limb);
      }
      canvas.drawCircle(
        c,
        rho,
        Paint()
          ..shader = ui.Gradient.radial(
            c + Offset(-rho * 0.45, -rho * 0.5),
            rho * 1.7,
            [
              Colors.white.withValues(alpha: 0.10 * globeness),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.45 * globeness),
            ],
            const [0, 0.45, 1],
          ),
      );
      canvas.restore();
      // Clipped to the limb only, so the poles beyond the map outline get it too.
      canvas.save();
      canvas.clipPath(limb);
      // Inner-limb haze: looking through more atmosphere near the edge.
      canvas.drawCircle(
        c,
        rho,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            rho,
            [const Color(0xFF5C8DFF).withValues(alpha: 0), const Color(0xFF5C8DFF).withValues(alpha: 0.20 * globeness)],
            const [0.82, 1],
          ),
      );
      canvas.restore();
      // Limb line, lit on the sun side and fading on the night side.
      canvas.drawCircle(
        c,
        rho,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = ui.Gradient.linear(
            c + Offset(_light.$1, _light.$2) * rho,
            c - Offset(_light.$1, _light.$2) * rho,
            [
              const Color(0xFFBFD6FF).withValues(alpha: 0.6 * globeness),
              const Color(0xFF8FB4FF).withValues(alpha: 0.05 * globeness),
            ],
          ),
      );
    }

    // Flight arc between the previous and the newly selected destination.
    if (arcFrom != null && arcFrom != selected && arcProgress > 0 && arcProgress < 1) {
      _flightArc(canvas, proj, c, destinations[arcFrom!], destinations[selected]);
    }

    // Destinations.
    for (var i = 0; i < destinations.length; i++) {
      final d = destinations[i];
      final p = proj.project(d.latRad, d.lonRad);
      if (p.facing <= 0.05 && t > 0.3) continue;
      final pos = c + Offset(p.dx, p.dy);
      final isSel = i == selected;
      final vis = t > 0.3 ? smoothstep(0.05, 0.3, p.facing) : 1.0;
      if (isSel) {
        final ring = (pulse % 1.0);
        canvas.drawCircle(
          pos,
          6 + ring * 22,
          Paint()..color = const Color(0xFFFF9F5A).withValues(alpha: (1 - ring) * 0.5 * vis),
        );
      }
      canvas.drawCircle(pos, isSel ? 6.5 : 4.2, Paint()..color = Colors.white.withValues(alpha: vis));
      canvas.drawCircle(
        pos,
        isSel ? 4.5 : 2.6,
        Paint()..color = (isSel ? const Color(0xFFFF7A3D) : const Color(0xFF6FA8FF)).withValues(alpha: vis),
      );
      if (isSel || t < 0.5) {
        final tp = TextPainter(
          text: TextSpan(
            text: d.name,
            style: Typeface.sans.style(
              size: isSel ? 12.5 : 10,
              weight: isSel ? FontWeight.w700 : FontWeight.w500,
              color: Colors.white.withValues(alpha: (isSel ? 1.0 : 0.7) * vis),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final off = pos + Offset(isSel ? 10 : 7, -tp.height / 2 - (isSel ? 10 : 0));
        if (isSel) {
          final bg = RRect.fromRectAndRadius(
            Rect.fromLTWH(off.dx - 6, off.dy - 3, tp.width + 12, tp.height + 6),
            const Radius.circular(8),
          );
          canvas.drawRRect(bg, Paint()..color = const Color(0xFF0B1530).withValues(alpha: 0.85 * vis));
        }
        tp.paint(canvas, off);
      }
    }
  }

  /// Draws the great-circle route as a lifted arc: the head advances with the
  /// fly-to and the tail fades out behind it.
  void _flightArc(Canvas canvas, GlobeProjection proj, Offset c, Destination a, Destination b) {
    final va = _unit(a.latRad, a.lonRad);
    final vb = _unit(b.latRad, b.lonRad);
    final omega = math.acos((va.$1 * vb.$1 + va.$2 * vb.$2 + va.$3 * vb.$3).clamp(-1.0, 1.0));
    if (omega < 1e-3) return;
    const n = 48;
    final head = Curves.easeInOutCubic.transform(arcProgress);
    final tail = Curves.easeInCubic.transform(arcProgress);
    final fade = 1 - smoothstep(0.75, 1, arcProgress);
    final path = Path();
    var pen = false;
    Offset? tip;
    for (var i = 0; i <= n; i++) {
      final f = lerp(tail, head, i / n);
      final v = _slerp(va, vb, omega, f);
      final lat = math.asin(v.$3.clamp(-1.0, 1.0));
      final lon = math.atan2(v.$2, v.$1);
      final p = proj.project(lat, lon);
      if (p.facing <= 0.02 && t > 0.3) {
        pen = false;
        continue;
      }
      // Lift the route off the surface, highest mid-flight.
      final lift = 1 + 0.12 * math.sin(math.pi * f) * omega / math.pi;
      final q = c + Offset(p.dx, p.dy) * lift;
      if (pen) {
        path.lineTo(q.dx, q.dy);
      } else {
        path.moveTo(q.dx, q.dy);
        pen = true;
      }
      tip = q;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFB07A).withValues(alpha: 0.85 * fade),
    );
    if (tip != null) {
      canvas.drawCircle(tip, 3, Paint()..color = Colors.white.withValues(alpha: fade));
    }
  }

  static (double, double, double) _unit(double lat, double lon) =>
      (math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat));

  static (double, double, double) _slerp(
    (double, double, double) a,
    (double, double, double) b,
    double omega,
    double f,
  ) {
    final s = math.sin(omega);
    final ka = math.sin((1 - f) * omega) / s;
    final kb = math.sin(f * omega) / s;
    return (a.$1 * ka + b.$1 * kb, a.$2 * ka + b.$2 * kb, a.$3 * ka + b.$3 * kb);
  }

  Path _line(GlobeProjection proj, Offset c, (double, double) Function(int) at, int n) {
    final path = Path();
    var pen = false;
    for (var i = 0; i <= n; i++) {
      final (la, lo) = at(i);
      final p = proj.project(la, lo);
      if (p.facing <= 0 && t > 0.3) {
        pen = false;
        continue;
      }
      final q = c + Offset(p.dx, p.dy);
      // Avoid drawing across the seam when the flat map wraps.
      if (pen) {
        path.lineTo(q.dx, q.dy);
      } else {
        path.moveTo(q.dx, q.dy);
        pen = true;
      }
    }
    return path;
  }

  Path _oceanPath(GlobeProjection proj, Offset c, double rho) {
    const top = 80 * math.pi / 180;
    const steps = 72;
    final pts = <Offset>[];
    void add(double la, double lo) {
      final p = proj.project(la, lo);
      var q = Offset(p.dx, p.dy);
      if (p.facing < 0) {
        // Hidden boundary points are pushed onto the limb.
        final d = q.distance;
        q = d < 1e-6 ? Offset(0, -rho) : q / d * rho;
      }
      pts.add(c + q);
    }

    final left = centerLon - math.pi + 1e-4;
    final right = centerLon + math.pi - 1e-4;
    for (var i = 0; i <= steps; i++) {
      add(top, lerp(left, right, i / steps));
    }
    for (var i = 0; i <= steps ~/ 2; i++) {
      add(lerp(top, -top, i / (steps / 2)), right);
    }
    for (var i = 0; i <= steps; i++) {
      add(-top, lerp(right, left, i / steps));
    }
    for (var i = 0; i <= steps ~/ 2; i++) {
      add(lerp(-top, top, i / (steps / 2)), left);
    }
    return Path()..addPolygon(pts, true);
  }

  @override
  bool shouldRepaint(GlobePainter old) => true;
}
