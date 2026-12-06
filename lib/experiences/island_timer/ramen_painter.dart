import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';

/// An original top-down illustration of a bowl of miso tantanmen.
class RamenBowlPainter extends CustomPainter {
  const RamenBowlPainter({this.steam = 0});

  final double steam;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c + Offset(r * 0.05, r * 0.1),
      r * 0.98,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.6)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.1),
    );
    // Ceramic bowl: dark glaze with a speckled rim.
    canvas.drawCircle(
      c,
      r * 0.98,
      Paint()
        ..shader = ui.Gradient.radial(c - Offset(r * 0.3, r * 0.35), r * 1.4, const [
          Color(0xFF3A3330),
          Color(0xFF1B1715),
        ]),
    );
    final speck = Paint()..color = const Color(0xFFCDBFAF).withValues(alpha: 0.25);
    final rng = Seeded(3);
    for (var i = 0; i < 120; i++) {
      final a = rng.next() * math.pi * 2;
      final d = r * rng.range(0.86, 0.97);
      canvas.drawCircle(c + offsetFromAngle(a, d), rng.range(0.4, 1.1), speck);
    }
    // Broth.
    final br = r * 0.84;
    canvas.drawCircle(
      c,
      br,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          br,
          const [Color(0xFFE59A4E), Color(0xFFC86A2C), Color(0xFF8E4419)],
          const [0, 0.7, 1],
        ),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: br)));
    // Chilli oil droplets.
    final oil = Paint()..color = const Color(0xFFB8361A).withValues(alpha: 0.5);
    for (var i = 0; i < 26; i++) {
      final p = c + offsetFromAngle(rng.next() * math.pi * 2, br * math.sqrt(rng.next()));
      canvas.drawCircle(p, rng.range(2, 6), oil);
    }
    // Noodles: wavy strands.
    final noodle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.035
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFF3D99B);
    for (var i = 0; i < 9; i++) {
      final y = c.dy + r * (0.05 + i * 0.07);
      final path = Path()..moveTo(c.dx - br, y);
      for (var x = -br; x <= br * 0.2; x += 4) {
        path.lineTo(c.dx + x, y + math.sin((x + i * 13) * 0.09) * r * 0.035);
      }
      canvas.drawPath(path, noodle..color = Color.lerp(const Color(0xFFF3D99B), const Color(0xFFD9B66C), i / 9)!);
    }
    // Minced pork crumble.
    final pork = Paint()..color = const Color(0xFF7A3A1C);
    for (var i = 0; i < 40; i++) {
      final p = c + Offset(rng.range(-0.1, 0.45) * r, rng.range(-0.55, -0.05) * r);
      canvas.drawCircle(p, rng.range(1.5, 3.4), pork);
    }
    // Pak choi leaves.
    for (final (dx, dy, rot) in [(-0.42, -0.32, -0.6), (-0.3, -0.5, -0.2)]) {
      canvas.save();
      canvas.translate(c.dx + dx * r, c.dy + dy * r);
      canvas.rotate(rot);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 0.42, height: r * 0.2),
        Paint()..color = const Color(0xFF4E8A3A),
      );
      canvas.drawLine(
        Offset(-r * 0.2, 0),
        Offset(r * 0.2, 0),
        Paint()
          ..color = const Color(0xFFCFE7B6)
          ..strokeWidth = 2,
      );
      canvas.restore();
    }
    // Soft egg halves.
    for (final (dx, dy) in [(0.42, 0.18), (0.24, 0.45)]) {
      final e = c + Offset(dx * r, dy * r);
      canvas.drawOval(
        Rect.fromCenter(center: e, width: r * 0.36, height: r * 0.28),
        Paint()..color = const Color(0xFFFBF4E8),
      );
      canvas.drawCircle(
        e + Offset(r * 0.01, 0),
        r * 0.09,
        Paint()..shader = ui.Gradient.radial(e, r * 0.1, const [Color(0xFFFFB02E), Color(0xFFE07A0F)]),
      );
    }
    // Spring onion rings and sesame.
    final onion = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF7CC25A);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(c + Offset(rng.range(-0.6, 0.2) * r, rng.range(0.1, 0.6) * r), rng.range(2.5, 4.5), onion);
    }
    final sesame = Paint()..color = const Color(0xFFF8EED8);
    for (var i = 0; i < 30; i++) {
      canvas.save();
      canvas.translate(c.dx + rng.range(-0.7, 0.7) * r, c.dy + rng.range(-0.7, 0.7) * r);
      canvas.rotate(rng.next() * math.pi);
      canvas.drawOval(const Rect.fromLTWH(-1.6, -0.8, 3.2, 1.6), sesame);
      canvas.restore();
    }
    canvas.restore();
    // Rim highlight.
    canvas.drawCircle(
      c,
      r * 0.97,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.03
        ..shader = ui.Gradient.linear(Offset(c.dx - r, c.dy - r), Offset(c.dx + r, c.dy + r), [
          Colors.white.withValues(alpha: 0.25),
          Colors.white.withValues(alpha: 0.0),
        ]),
    );
  }

  @override
  bool shouldRepaint(RamenBowlPainter old) => old.steam != steam;
}
