import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';

/// Original poster artwork for the fictional act "Velvet Static": stage
/// haze, volumetric beams and a crowd silhouette.
class ConcertArtPainter extends CustomPainter {
  const ConcertArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          const [Color(0xFF0A1440), Color(0xFF14246A), Color(0xFF0A0F2C)],
          const [0, 0.55, 1],
        ),
    );
    // Stage light source.
    final src = Offset(w * 0.5, -h * 0.05);
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.12),
      w * 0.7,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w * 0.5, h * 0.12),
          w * 0.7,
          const [Color(0xAA9AE6FF), Color(0x334B7BFF), Color(0x00000000)],
          const [0, 0.35, 1],
        ),
    );
    // Volumetric beams.
    final beams = [(-0.55, 0.11), (-0.25, 0.07), (0.0, 0.09), (0.28, 0.06), (0.52, 0.1)];
    for (final (angle, spread) in beams) {
      final a = math.pi / 2 + angle;
      final len = h * 1.25;
      final p1 = src + offsetFromAngle(a - spread, len);
      final p2 = src + offsetFromAngle(a + spread, len);
      canvas.drawPath(
        Path()
          ..moveTo(src.dx, src.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(src, src + offsetFromAngle(a, len), const [
            Color(0x55BFF0FF),
            Color(0x00BFF0FF),
          ])
          ..blendMode = BlendMode.plus,
      );
    }
    // Haze specks.
    final rng = Seeded(31);
    final speck = Paint()..color = Colors.white.withValues(alpha: 0.35);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(Offset(rng.next() * w, rng.next() * h * 0.75), rng.range(0.3, 1.1), speck);
    }
    // Crowd silhouette with raised hands.
    final crowd = Path()..moveTo(0, h);
    var x = 0.0;
    final r2 = Seeded(77);
    while (x < w) {
      final headR = r2.range(w * 0.022, w * 0.034);
      final y = h * r2.range(0.8, 0.86);
      crowd.lineTo(x, y + headR * 1.6);
      crowd.quadraticBezierTo(x + headR, y - headR * 1.2, x + headR * 2, y + headR * 1.6);
      if (r2.next() < 0.22) {
        final hx = x + headR;
        crowd.lineTo(hx + headR * 0.5, y + headR);
        crowd.lineTo(hx + headR * 0.9, y - h * 0.11);
        crowd.lineTo(hx + headR * 1.4, y - h * 0.105);
        crowd.lineTo(hx + headR * 1.2, y + headR);
      }
      x += headR * 2;
    }
    crowd
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(crowd, Paint()..color = const Color(0xFF050817));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A deterministic, *fictional* QR-style code. It carries finder patterns
/// for authenticity but encodes nothing.
class FictionalQrPainter extends CustomPainter {
  const FictionalQrPainter({this.color = const Color(0xFF111318)});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 25;
    final cell = size.shortestSide / n;
    final p = Paint()..color = color;
    final rng = Seeded(2026);
    bool finder(int x, int y) => (x < 8 && y < 8) || (x >= n - 8 && y < 8) || (x < 8 && y >= n - 8);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (finder(x, y)) continue;
        if (rng.next() < 0.48) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.3, cell + 0.3), p);
        }
      }
    }
    for (final o in [Offset.zero, Offset((n - 7) * cell, 0), Offset(0, (n - 7) * cell)]) {
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, cell * 7, cell * 7), p);
      canvas.drawRect(
        Rect.fromLTWH(o.dx + cell, o.dy + cell, cell * 5, cell * 5),
        Paint()..color = const Color(0xFFF4EEE1),
      );
      canvas.drawRect(Rect.fromLTWH(o.dx + cell * 2, o.dy + cell * 2, cell * 3, cell * 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
