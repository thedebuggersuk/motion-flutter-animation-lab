import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';
import '../../core/typefaces.dart';

/// Renders the front and back (adhesive side) of the personal-best sticker into
/// textures for the peel mesh.
Future<(ui.Image, ui.Image)> renderStickerTextures(double size, double dpr) async {
  final px = (size * dpr).round();
  Future<ui.Image> render(void Function(Canvas, double) draw) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.scale(dpr);
    draw(canvas, size);
    return rec.endRecording().toImage(px, px);
  }

  final front = await render(paintStickerFront);
  final back = await render(paintStickerBack);
  return (front, back);
}

void paintStickerFront(Canvas canvas, double s) {
  final c = Offset(s / 2, s / 2);
  final r = s / 2;
  // White die-cut border.
  canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFFEFB));
  final inner = r - s * 0.055;
  canvas.drawCircle(
    c,
    inner,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, s * 0.1),
        Offset(s, s * 0.9),
        const [Color(0xFF3CC7A8), Color(0xFF179A86), Color(0xFF0B6260)],
        const [0, 0.55, 1],
      ),
  );
  // Sunburst rays.
  final ray = Paint()..color = Colors.white.withValues(alpha: 0.07);
  for (var i = 0; i < 16; i++) {
    final a = i * math.pi / 8;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - 0.09) * inner, c.dy + math.sin(a - 0.09) * inner)
        ..lineTo(c.dx + math.cos(a + 0.09) * inner, c.dy + math.sin(a + 0.09) * inner)
        ..close(),
      ray,
    );
  }
  // Dashed inner ring.
  final ringR = inner - s * 0.06;
  final dash = Paint()
    ..color = Colors.white.withValues(alpha: 0.85)
    ..style = PaintingStyle.stroke
    ..strokeWidth = s * 0.012
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 48; i++) {
    final a = i * math.pi * 2 / 48;
    canvas.drawArc(Rect.fromCircle(center: c, radius: ringR), a, 0.06, false, dash);
  }
  // Text around the ring.
  _arcText(canvas, c, ringR - s * 0.055, 'PERSONAL BEST · 5 KM · STRIDE ·', s * 0.058, -math.pi / 2);
  // 5K mark.
  final mark = TextPainter(
    text: TextSpan(
      text: 'PB',
      style: Typeface.condensed.style(
        size: s * 0.36,
        weight: FontWeight.w800,
        color: Colors.white,
        height: 1,
        letterSpacing: -1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final markPos = c - Offset(mark.width / 2, mark.height / 2 + s * 0.03);
  final shadowMark = TextPainter(
    text: TextSpan(
      text: 'PB',
      style: Typeface.condensed.style(
        size: s * 0.36,
        weight: FontWeight.w800,
        color: const Color(0xFF07423F),
        height: 1,
        letterSpacing: -1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  shadowMark.paint(canvas, markPos + Offset(s * 0.01, s * 0.014));
  mark.paint(canvas, markPos);
  final club = TextPainter(
    text: TextSpan(
      text: 'SUB 27',
      style: Typeface.sans.style(size: s * 0.07, weight: FontWeight.w700, color: Colors.white, letterSpacing: s * 0.02),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  club.paint(canvas, Offset(c.dx - club.width / 2, markPos.dy + mark.height - s * 0.01));
  // Gloss.
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: inner)));
  canvas.drawOval(
    Rect.fromLTWH(s * 0.05, -s * 0.25, s * 0.9, s * 0.62),
    Paint()
      ..shader = ui.Gradient.linear(Offset(0, -s * 0.2), Offset(0, s * 0.37), [
        Colors.white.withValues(alpha: 0.32),
        Colors.white.withValues(alpha: 0.0),
      ]),
  );
  canvas.restore();
}

void _arcText(Canvas canvas, Offset c, double radius, String text, double size, double start) {
  final style = Typeface.sans.style(size: size, weight: FontWeight.w700, color: Colors.white, letterSpacing: 0);
  final painters = [
    for (final ch in text.split(''))
      TextPainter(
        text: TextSpan(text: ch, style: style),
        textDirection: TextDirection.ltr,
      )..layout(),
  ];
  final total = painters.fold<double>(0, (sum, p) => sum + p.width + size * 0.18);
  var angle = start - (total / radius) / 2;
  for (final p in painters) {
    final w = p.width + size * 0.18;
    angle += (w / 2) / radius;
    canvas.save();
    canvas.translate(c.dx + math.cos(angle) * radius, c.dy + math.sin(angle) * radius);
    canvas.rotate(angle + math.pi / 2);
    p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
    canvas.restore();
    angle += (w / 2) / radius;
  }
}

void paintStickerBack(Canvas canvas, double s) {
  final c = Offset(s / 2, s / 2);
  final r = s / 2;
  final disc = Path()..addOval(Rect.fromCircle(center: c, radius: r));
  canvas.save();
  canvas.clipPath(disc);
  // White vinyl backing.
  canvas.drawCircle(
    c,
    r,
    Paint()..shader = ui.Gradient.radial(c, r, const [Color(0xFFF7F5F0), Color(0xFFE6E2D9)], const [0.5, 1]),
  );
  // The print shows faintly through the semi-opaque vinyl. The mesh is
  // already mirrored when the back faces the viewer, so the artwork is
  // drawn unflipped here.
  canvas.saveLayer(Offset.zero & Size(s, s), Paint()..color = const Color(0x1F000000));
  paintStickerFront(canvas, s);
  canvas.restore();
  canvas.drawCircle(c, r, Paint()..color = const Color(0xFFF2EFE8).withValues(alpha: 0.55));
  // Adhesive: an uneven "orange peel" gloss made of soft blotches.
  final rng = Seeded(55);
  for (var i = 0; i < 90; i++) {
    final a = rng.next() * math.pi * 2;
    final d = math.sqrt(rng.next()) * r * 0.92;
    final p = c + Offset(math.cos(a), math.sin(a)) * d;
    final br = rng.range(s * 0.015, s * 0.045);
    canvas.drawCircle(
      p,
      br,
      Paint()
        ..shader = ui.Gradient.radial(p, br, [
          Colors.white.withValues(alpha: rng.range(0.12, 0.3)),
          Colors.white.withValues(alpha: 0),
        ]),
    );
  }
  final dot = Paint()..color = Colors.black.withValues(alpha: 0.05);
  for (var i = 0; i < 220; i++) {
    final a = rng.next() * math.pi * 2;
    final d = math.sqrt(rng.next()) * r * 0.96;
    canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * d, rng.range(0.3, 0.8), dot);
  }
  canvas.restore();
  // Die-cut edge.
  canvas.drawCircle(
    c,
    r - 0.6,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFC9C3B6),
  );
}
