import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/motion_math.dart';
import '../experiences/globe/globe_projection.dart';

/// Miniature, looping previews for the gallery cards. Each preview is a
/// distilled version of its experience's motion, driven by a shared clock
/// `t` in 0..1 so the gallery costs a single ticker.
class PreviewPainter extends CustomPainter {
  PreviewPainter(this.number, this.clock) : super(repaint: clock);

  final int number;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    // Offset each card's phase so the grid never pulses in unison.
    final t = (clock.value + number * 0.137) % 1.0;
    final c = size.center(Offset.zero);
    switch (number) {
      case 1:
        _light(canvas, size, c, t);
      case 2:
        _receipt(canvas, size, c, t);
      case 3:
        _coin(canvas, size, c, t);
      case 4:
        _polaroid(canvas, size, c, t);
      case 5:
        _ticket(canvas, size, c, t);
      case 6:
        _sticker(canvas, size, c, t);
      case 7:
        _orb(canvas, size, c, t);
      case 8:
        _dial(canvas, size, c, t);
      case 9:
        _island(canvas, size, c, t);
      case 10:
        _globe(canvas, size, c, t);
    }
  }

  void _light(Canvas canvas, Size s, Offset c, double t) {
    final pull = math.max(0.0, math.sin(t * math.pi * 2)) * 18;
    final dark = (t * 2).floor().isOdd;
    final r = Rect.fromCenter(center: c + const Offset(-10, 6), width: s.width * 0.5, height: s.height * 0.62);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(8)),
      Paint()..color = dark ? const Color(0xFF221F1B) : const Color(0xFFF4EFE6),
    );
    final ink = dark ? const Color(0xFFEDE6D9) : const Color(0xFF1C1A17);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + 10, r.top + 14 + i * 12.0, r.width * (i == 0 ? 0.6 : 0.75), i == 0 ? 6 : 3),
          const Radius.circular(2),
        ),
        Paint()..color = ink.withValues(alpha: i == 0 ? 0.9 : 0.35),
      );
    }
    final ax = r.right + 16;
    final end = Offset(ax, c.dy - 6 + pull);
    final chain = Paint()..color = const Color(0xFFC9A05C);
    for (var y = 0.0; y < end.dy; y += 5) {
      canvas.drawCircle(Offset(ax, y), 1.3, chain);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: end + const Offset(0, 9), width: 9, height: 20),
        const Radius.circular(5),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          end + const Offset(-5, 0),
          end + const Offset(5, 0),
          const [Color(0xFF6D4D22), Color(0xFFF2DDA8), Color(0xFF8A6430)],
          const [0, 0.5, 1],
        ),
    );
  }

  void _receipt(Canvas canvas, Size s, Offset c, double t) {
    final slotY = c.dy - s.height * 0.3;
    final w = s.width * 0.48;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(c.dx, slotY), width: w + 22, height: 12),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF0E0B09),
    );
    final feed = easeOutCubic(interval(t, 0.05, 0.75)) * s.height * 0.55;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, slotY, s.width, s.height));
    final paper = Path()..moveTo(c.dx - w / 2, slotY - 2);
    paper.lineTo(c.dx + w / 2, slotY - 2);
    paper.lineTo(c.dx + w / 2, slotY + feed);
    const teeth = 9;
    for (var i = 0; i < teeth; i++) {
      final x0 = c.dx + w / 2 - (i + 0.5) * w / teeth;
      paper.lineTo(x0, slotY + feed + 4);
      paper.lineTo(c.dx + w / 2 - (i + 1) * w / teeth, slotY + feed);
    }
    paper.close();
    canvas.drawPath(paper, Paint()..color = const Color(0xFFFBF7EF));
    final ink = Paint()..color = const Color(0xFF3A3530);
    for (var i = 0; i < 7; i++) {
      final y = slotY + feed - 12 - i * 9.0;
      if (y < slotY + 4) break;
      canvas.drawRect(Rect.fromLTWH(c.dx - w / 2 + 8, y, (i == 3 ? w - 16 : w * 0.5), 2), ink);
    }
    canvas.restore();
  }

  void _coin(Canvas canvas, Size s, Offset c, double t) {
    final jar = Rect.fromCenter(center: c + const Offset(0, 14), width: s.width * 0.46, height: s.height * 0.5);
    for (var i = 0; i < 9; i++) {
      final row = i ~/ 3;
      final x = jar.left + 14 + (i % 3) * (jar.width - 28) / 2 + (row.isOdd ? 6 : 0);
      _miniCoin(canvas, Offset(x, jar.bottom - 10 - row * 9.0), 11, 0.42);
    }
    final ft = interval(t, 0.1, 0.55);
    final y = lerp(c.dy - s.height * 0.45, jar.bottom - 37, ft * ft);
    if (t > 0.1) {
      final squash = (math.cos(ft * 14)).abs() * 0.6 + 0.4;
      _miniCoin(canvas, Offset(c.dx + 3, y), 11, ft >= 1 ? 0.42 : squash);
    }
    final glass = RRect.fromRectAndCorners(
      jar,
      bottomLeft: const Radius.circular(16),
      bottomRight: const Radius.circular(16),
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
    );
    canvas.drawRRect(glass, Paint()..color = Colors.white.withValues(alpha: 0.10));
    canvas.drawRRect(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.6),
    );
    canvas.drawRect(
      Rect.fromLTWH(jar.left + 6, jar.top + 8, 3, jar.height * 0.6),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
  }

  void _miniCoin(Canvas canvas, Offset p, double r, double ratio) {
    final h = r * ratio;
    canvas.drawOval(
      Rect.fromCenter(center: p + const Offset(0, 2.4), width: r * 2, height: h * 2),
      Paint()..color = const Color(0xFF9A6A12),
    );
    canvas.drawOval(
      Rect.fromCenter(center: p, width: r * 2, height: h * 2),
      Paint()
        ..shader = ui.Gradient.radial(
          p + Offset(-r * 0.3, -h * 0.4),
          r * 1.2,
          const [Color(0xFFFFE9A3), Color(0xFFE6B13A), Color(0xFFB07A18)],
          const [0, 0.55, 1],
        ),
    );
  }

  void _polaroid(Canvas canvas, Size s, Offset c, double t) {
    final e = easeOutBack(interval(t, 0.0, 0.3));
    final w = s.width * 0.5;
    canvas.save();
    canvas.translate(c.dx, lerp(-s.height * 0.4, c.dy, e));
    canvas.rotate(-0.07 * e);
    final card = Rect.fromCenter(center: Offset.zero, width: w, height: w * 1.2);
    canvas.drawRect(
      card.shift(const Offset(3, 6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRect(card, Paint()..color = const Color(0xFFF7F4EC));
    final photo = Rect.fromLTWH(card.left + 6, card.top + 6, w - 12, w - 12);
    final dev = interval(t, 0.3, 0.9);
    final sky = Color.lerp(const Color(0xFF3A403E), const Color(0xFFE8A27A), dev)!;
    final hill = Color.lerp(const Color(0xFF2F3433), const Color(0xFF2E4E63), dev)!;
    canvas.drawRect(
      photo,
      Paint()
        ..shader = ui.Gradient.linear(photo.topCenter, photo.bottomCenter, [
          Color.lerp(const Color(0xFF353B3A), const Color(0xFF2B3E66), dev)!,
          sky,
        ]),
    );
    final m = Path()
      ..moveTo(photo.left, photo.bottom - 10)
      ..lineTo(photo.left + photo.width * 0.35, photo.top + photo.height * 0.45)
      ..lineTo(photo.left + photo.width * 0.6, photo.bottom - 18)
      ..lineTo(photo.left + photo.width * 0.8, photo.top + photo.height * 0.55)
      ..lineTo(photo.right, photo.bottom - 12)
      ..lineTo(photo.right, photo.bottom)
      ..lineTo(photo.left, photo.bottom)
      ..close();
    canvas.drawPath(m, Paint()..color = hill);
    canvas.restore();
  }

  void _ticket(Canvas canvas, Size s, Offset c, double t) {
    final w = s.width * 0.56;
    final top = c.dy - s.height * 0.3;
    final split = interval(t, 0.25, 0.6);
    final fall = interval(t, 0.6, 0.95);
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - w / 2, top, w, s.height * 0.42),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(body.outerRect.topCenter, body.outerRect.bottomCenter, const [
          Color(0xFF1B2D63),
          Color(0xFF0B1230),
        ]),
    );
    canvas.drawCircle(
      Offset(c.dx, top + 22),
      14,
      Paint()..shader = ui.Gradient.radial(Offset(c.dx, top + 22), 18, const [Color(0xAA7FD3FF), Color(0x007FD3FF)]),
    );
    final lineY = body.outerRect.bottom;
    canvas.save();
    canvas.translate(c.dx - w / 2 + split * w, lineY);
    canvas.rotate(0.25 * split + fall * 1.2);
    canvas.translate(-(c.dx - w / 2 + split * w), -lineY + fall * s.height * 0.5);
    final stub = RRect.fromRectAndRadius(Rect.fromLTWH(c.dx - w / 2, lineY + 2, w, 26), const Radius.circular(6));
    canvas.drawRRect(stub, Paint()..color = const Color(0xFFF2E9D8).withValues(alpha: 1 - fall));
    canvas.restore();
    final dots = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (var x = c.dx - w / 2 + 6; x < c.dx + w / 2 - 4; x += 6) {
      if (x > c.dx - w / 2 + split * w) canvas.drawCircle(Offset(x, lineY + 1), 0.9, dots);
    }
  }

  void _sticker(Canvas canvas, Size s, Offset c, double t) {
    final r = s.width * 0.2;
    final peel = math.sin(interval(t, 0.1, 0.9) * math.pi) * r * 1.2;
    canvas.drawCircle(c, r + 3, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.linear(c - Offset(r, r), c + Offset(r, r), const [Color(0xFF3CC7A8), Color(0xFF0B6260)]),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'PB',
        style: TextStyle(color: Colors.white, fontSize: r * 0.8, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    if (peel > 1) {
      // Fold the bottom-right corner back along a diagonal chord.
      const dir = Offset(0.7071, 0.7071);
      final edge = c + dir * (r + 3);
      final fold = edge - dir * peel * 0.5;
      final perp = Offset(-dir.dy, dir.dx);
      final half = math.sqrt(math.max(0, (r + 3) * (r + 3) - (fold - c).distanceSquared));
      final a = fold + perp * half;
      final b = fold - perp * half;
      final flap = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(edge.dx - dir.dx * peel, edge.dy - dir.dy * peel, b.dx, b.dy)
        ..close();
      final under = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(edge.dx, edge.dy, b.dx, b.dy)
        ..close();
      canvas.drawPath(under, Paint()..color = const Color(0xFFE6ECE2));
      canvas.drawPath(
        flap.shift(const Offset(2, 3)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawPath(
        flap,
        Paint()..shader = ui.Gradient.linear(fold, fold - dir * peel, const [Color(0xFFBDB8AE), Color(0xFFF6F3EC)]),
      );
    }
  }

  void _orb(Canvas canvas, Size s, Offset c, double t) {
    final a = t * math.pi * 2;
    final r = s.width * 0.24;
    canvas.drawCircle(
      c,
      r * 1.6,
      Paint()..shader = ui.Gradient.radial(c, r * 1.6, const [Color(0x667A4DFF), Color(0x007A4DFF)]),
    );
    final path = Path();
    for (var i = 0; i <= 64; i++) {
      final th = i / 64 * math.pi * 2;
      final rr = r * (1 + 0.05 * math.sin(th * 3 + a * 2) + 0.03 * math.sin(th * 5 - a * 3));
      final p = c + offsetFromAngle(th, rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.sweep(
          c,
          const [Color(0xFF2B3BFF), Color(0xFFB04DFF), Color(0xFFFF5FA8), Color(0xFF2BD6C8), Color(0xFF2B3BFF)],
          const [0, 0.25, 0.5, 0.75, 1],
          TileMode.clamp,
          a,
          a + math.pi * 2,
        ),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.radial(
          c - Offset(r * 0.35, r * 0.4),
          r * 1.3,
          const [Color(0x88FFFFFF), Color(0x00FFFFFF), Color(0x66110A3A)],
          const [0, 0.5, 1],
        ),
    );
  }

  void _dial(Canvas canvas, Size s, Offset c, double t) {
    final r = s.width * 0.28;
    canvas.drawCircle(
      c,
      r + 6,
      Paint()
        ..shader = ui.Gradient.sweep(
          c,
          const [Color(0xFF8B9096), Color(0xFFE4E7EA), Color(0xFF6E737A), Color(0xFFCDD1D5), Color(0xFF8B9096)],
          const [0, 0.25, 0.5, 0.75, 1],
        ),
    );
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1C1F23));
    final rot = math.sin(t * math.pi * 2) * 1.6;
    final tick = Paint()
      ..color = const Color(0xFFD9DCE0)
      ..strokeWidth = 1;
    for (var i = 0; i < 40; i++) {
      final a = rot + i / 40 * math.pi * 2;
      final len = i % 5 == 0 ? 7.0 : 3.5;
      canvas.drawLine(c + offsetFromAngle(a, r - 2), c + offsetFromAngle(a, r - 2 - len), tick);
    }
    canvas.drawCircle(
      c,
      r * 0.45,
      Paint()
        ..shader = ui.Gradient.radial(c - Offset(r * 0.15, r * 0.15), r * 0.5, const [
          Color(0xFFEDEFF1),
          Color(0xFF8E949B),
        ]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 4, c.dy - r - 9)
        ..lineTo(c.dx + 4, c.dy - r - 9)
        ..lineTo(c.dx, c.dy - r - 2)
        ..close(),
      Paint()..color = const Color(0xFFE5533D),
    );
  }

  void _island(Canvas canvas, Size s, Offset c, double t) {
    final e = math.sin(interval(t, 0.15, 0.85) * math.pi);
    final w = lerp(s.width * 0.42, s.width * 0.78, e);
    final h = lerp(20, s.height * 0.42, e);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(c.dx, c.dy - s.height * 0.12 + h / 2), width: w, height: h),
      Radius.circular(math.min(h / 2, 22)),
    );
    canvas.drawRRect(r, Paint()..color = Colors.black);
    final rect = r.outerRect;
    canvas.drawCircle(Offset(rect.left + 12, rect.top + 10), 5, Paint()..color = const Color(0xFFFF8A3D));
    final barW = (rect.width - 24) * (0.3 + 0.6 * t);
    if (e > 0.5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.left + 12, rect.bottom - 16, rect.width - 24, 4),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.18),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + 12, rect.bottom - 16, barW, 4), const Radius.circular(2)),
        Paint()..color = const Color(0xFFFF8A3D),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(rect.right - 26, rect.top + 7, 16, 6), const Radius.circular(3)),
      Paint()..color = const Color(0xFFFF8A3D).withValues(alpha: 0.9),
    );
  }

  void _globe(Canvas canvas, Size s, Offset c, double t) {
    final morph = smoothstep(0.1, 0.45, t) * (1 - smoothstep(0.75, 0.98, t));
    final r = GlobeProjection.radiusFor(morph, s.width * 0.86, s.width * 0.3);
    final proj = GlobeProjection(t: morph, radius: r, centerLon: t * math.pi * 2 + 0.3, tilt: -0.25);
    final dots = LandDots.instance;
    if (morph > 0.05) {
      canvas.drawCircle(c, s.width * 0.3 * morph, Paint()..color = const Color(0xFF0E2350).withValues(alpha: morph));
    }
    final paint = Paint()
      ..color = const Color(0xFFBFD4FF)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final pts = <Offset>[];
    for (var i = 0; i < dots.length; i += 3) {
      final p = proj.project(dots.lat[i], dots.lon[i]);
      if (p.facing < 0.02 && morph > 0.5) continue;
      pts.add(c + Offset(p.dx, p.dy));
    }
    canvas.drawPoints(ui.PointMode.points, pts, paint);
  }

  @override
  bool shouldRepaint(PreviewPainter old) => old.number != number;
}
