import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/typefaces.dart';

/// Brushed-metal look: a sweep gradient gives anisotropic highlights that
/// stay fixed to the light while the part beneath them rotates.
ui.Gradient _brushed(Offset c, {double phase = 0}) => ui.Gradient.sweep(
  c,
  const [
    Color(0xFF8E949B),
    Color(0xFFE6E9EC),
    Color(0xFF777D84),
    Color(0xFFC9CDD2),
    Color(0xFF6C7178),
    Color(0xFFDDE0E3),
    Color(0xFF8E949B),
  ],
  const [0, 0.14, 0.32, 0.5, 0.66, 0.84, 1],
  TileMode.clamp,
  phase,
  phase + math.pi * 2,
);

/// The fixed outer bezel ring around the dial.
class DialBezelPainter extends CustomPainter {
  const DialBezelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c + const Offset(0, 10),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(c, r, Paint()..shader = _brushed(c, phase: -0.6));
    // Bevel: light on top edge, dark on bottom.
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = ui.Gradient.linear(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), [
          Colors.white.withValues(alpha: 0.8),
          Colors.black.withValues(alpha: 0.5),
        ]),
    );
    // Knurled outer edge: fine alternating ridges catch the light.
    final knurl = Paint()..strokeWidth = 1.1;
    for (var i = 0; i < 180; i++) {
      final ang = i * math.pi * 2 / 180;
      final d = Offset(math.cos(ang), math.sin(ang));
      final lit = 0.5 + 0.5 * math.cos(ang + math.pi * 0.75);
      knurl.color = (i.isEven ? Colors.white : Colors.black).withValues(alpha: i.isEven ? 0.08 + 0.25 * lit : 0.3);
      canvas.drawLine(c + d * (r - 1.5), c + d * (r * 0.965), knurl);
    }
    // Inner shadowed recess where the face sits.
    final inner = r * 0.94;
    canvas.drawCircle(c, inner + 1, Paint()..color = const Color(0xFF0E1012));
    canvas.drawCircle(
      c,
      inner + 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.black.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The rotating dial face: engraved ticks, numerals and a knurled knob.
class DialFacePainter extends CustomPainter {
  const DialFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Face: dark anodised metal with radial grain.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          r,
          const [Color(0xFF2B2F35), Color(0xFF1A1D21), Color(0xFF111316)],
          const [0, 0.7, 1],
        ),
    );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (var i = 0; i < 40; i++) {
      grain.color = Colors.white.withValues(alpha: i.isEven ? 0.015 : 0.03);
      canvas.drawCircle(c, r * (0.5 + i * 0.0125), grain);
    }

    // Engraved ticks: a dark groove with a light lower lip.
    final groove = Paint()
      ..color = Colors.black.withValues(alpha: 0.85)
      ..strokeCap = StrokeCap.round;
    final lip = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 100; i++) {
      final a = -math.pi / 2 + i * math.pi * 2 / 100;
      final major = i % 10 == 0;
      final mid = i % 5 == 0;
      final len = r * (major ? 0.13 : (mid ? 0.09 : 0.05));
      final outer = r * 0.96;
      final dir = Offset(math.cos(a), math.sin(a));
      final p0 = c + dir * outer;
      final p1 = c + dir * (outer - len);
      final w = major ? 2.0 : (mid ? 1.4 : 0.9);
      groove.strokeWidth = w;
      lip.strokeWidth = w * 0.7;
      canvas.drawLine(p0, p1, groove);
      canvas.drawLine(p0 + const Offset(0.5, 0.7), p1 + const Offset(0.5, 0.7), lip);
    }

    // Numerals every 10.
    for (var i = 0; i < 10; i++) {
      final n = i * 10;
      final a = -math.pi / 2 + n * math.pi * 2 / 100;
      final pos = c + Offset(math.cos(a), math.sin(a)) * r * 0.7;
      final tp = TextPainter(
        text: TextSpan(
          text: n.toString().padLeft(2, '0'),
          style: Typeface.sans.style(
            size: r * 0.1,
            weight: FontWeight.w700,
            color: const Color(0xFFDFE3E7),
            letterSpacing: 0.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(a + math.pi / 2);
      // Engraved: dark offset then light.
      final dark = TextPainter(
        text: TextSpan(
          text: n.toString().padLeft(2, '0'),
          style: Typeface.sans.style(size: r * 0.1, weight: FontWeight.w700, color: Colors.black, letterSpacing: 0.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      dark.paint(canvas, Offset(-tp.width / 2 - 0.6, -tp.height / 2 - 0.8));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Knurled grip ring.
    final gripOuter = r * 0.5;
    final gripInner = r * 0.42;
    canvas.drawCircle(
      c + const Offset(0, 6),
      gripOuter,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(c, gripOuter, Paint()..color = const Color(0xFF5E636A));
    const ridges = 72;
    for (var i = 0; i < ridges; i++) {
      final a0 = i * math.pi * 2 / ridges;
      final a1 = a0 + math.pi / ridges;
      final path = Path()
        ..moveTo(c.dx + math.cos(a0) * gripInner, c.dy + math.sin(a0) * gripInner)
        ..lineTo(c.dx + math.cos(a0) * gripOuter, c.dy + math.sin(a0) * gripOuter)
        ..lineTo(c.dx + math.cos(a1) * gripOuter, c.dy + math.sin(a1) * gripOuter)
        ..lineTo(c.dx + math.cos(a1) * gripInner, c.dy + math.sin(a1) * gripInner)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFB9BEC4));
    }
    // Knob cap.
    canvas.drawCircle(c, gripInner, Paint()..color = const Color(0xFF3A3E44));
    canvas.drawCircle(c, gripInner * 0.96, Paint()..shader = _brushed(c, phase: 0.4));
    // Centre jewel.
    canvas.drawCircle(c, r * 0.06, Paint()..color = const Color(0xFF2A2E33));
    canvas.drawCircle(
      c,
      r * 0.06,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.4),
    );
    // Grip pointer notch.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c - Offset(0, gripInner * 0.72), width: r * 0.035, height: r * 0.12),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF1E2125),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Studio lighting that does NOT rotate with the dial: a soft key light
/// from the top-left and a specular sheen across the knob.
class DialLightingPainter extends CustomPainter {
  const DialLightingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(c.dx - r, c.dy - r),
          Offset(c.dx + r, c.dy + r),
          [
            Colors.white.withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0.0),
            Colors.black.withValues(alpha: 0.25),
          ],
          const [0, 0.5, 1],
        ),
    );
    // Specular arc on the knob.
    canvas.drawCircle(
      c - Offset(r * 0.12, r * 0.16),
      r * 0.32,
      Paint()
        ..shader = ui.Gradient.radial(c - Offset(r * 0.12, r * 0.16), r * 0.32, [
          Colors.white.withValues(alpha: 0.28),
          Colors.white.withValues(alpha: 0.0),
        ]),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Fixed index marker at twelve o'clock.
class DialIndexPainter extends CustomPainter {
  const DialIndexPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final path = Path()
      ..moveTo(cx - 7, 1)
      ..lineTo(cx + 7, 1)
      ..lineTo(cx, size.height * 0.075)
      ..close();
    canvas.drawPath(
      path.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(Offset(cx, 0), Offset(cx, size.height * 0.075), const [
          Color(0xFFFF7A62),
          Color(0xFFC7341F),
        ]),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The vault door plate: brushed steel, a raised panel, an engraved maker's
/// plate, rivets, hinges and cylindrical bolts.
class DoorPainter extends CustomPainter {
  DoorPainter({required this.bolts, required this.swing});

  /// 0 = bolts thrown, 1 = retracted.
  final double bolts;
  final double swing;

  static const _steelDark = Color(0xFF262A2F);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(18));

    // Bolts: chrome cylinders sliding out of the right edge.
    for (final f in [0.24, 0.5, 0.76]) {
      final y = size.height * f;
      final out = 18 * (1 - bolts);
      final bolt = Rect.fromLTWH(size.width - 12, y - 8, 12 + out, 16);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bolt.shift(const Offset(0, 3)), const Radius.circular(5)),
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bolt, const Radius.circular(5)),
        Paint()
          ..shader = ui.Gradient.linear(
            bolt.topCenter,
            bolt.bottomCenter,
            const [Color(0xFF8B9198), Color(0xFFF2F4F6), Color(0xFFB4B9BF), Color(0xFF4E535A), Color(0xFF7D838A)],
            const [0, 0.22, 0.45, 0.8, 1],
          ),
      );
      // End cap.
      final cap = Rect.fromLTWH(bolt.right - 4, bolt.top + 1, 4, bolt.height - 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cap, const Radius.circular(3)),
        Paint()..color = Colors.black.withValues(alpha: 0.25),
      );
    }

    // Drop shadow, larger as the door swings away from the frame.
    canvas.drawRRect(
      rr.shift(Offset(0, 12 + swing * 6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55 + swing * 0.2)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 + swing * 18),
    );

    // Brushed steel base: horizontal anisotropy shows as vertical bands.
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.centerLeft,
          rect.centerRight,
          const [
            Color(0xFF3A3F45),
            Color(0xFF555B62),
            Color(0xFF3B4046),
            Color(0xFF4B5157),
            Color(0xFF2F3439),
            Color(0xFF41464C),
          ],
          const [0, 0.22, 0.4, 0.62, 0.82, 1],
        ),
    );
    // Fine brushing with irregular strength, like real grain.
    final brush = Paint()..strokeWidth = 0.5;
    var seed = 7;
    for (var y = 2.0; y < size.height; y += 1.6) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final n = (seed % 1000) / 1000;
      brush.color = (n > 0.5 ? Colors.white : Colors.black).withValues(alpha: 0.012 + n * 0.03);
      final inset = 6 + (seed % 7).toDouble();
      canvas.drawLine(Offset(inset, y), Offset(size.width - inset, y), brush);
    }
    // Key light from the top-left; its sheen slides as the door swings.
    final sheenX = size.width * (0.25 + swing * 0.6);
    canvas.drawRRect(
      rr,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(
          Offset(sheenX - size.width * 0.35, 0),
          Offset(sheenX + size.width * 0.35, size.height * 0.4),
          [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.09 * (1 - swing * 0.6)),
            Colors.white.withValues(alpha: 0),
          ],
          const [0, 0.5, 1],
        ),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          [Colors.white.withValues(alpha: 0.06), Colors.transparent, Colors.black.withValues(alpha: 0.28)],
          const [0, 0.45, 1],
        ),
    );
    // Outer bevel.
    canvas.drawRRect(
      rr.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
          Colors.white.withValues(alpha: 0.38),
          Colors.black.withValues(alpha: 0.55),
        ]),
    );

    // Raised panel: shadowed groove then lit lip.
    final panel = rr.deflate(16);
    canvas.drawRRect(
      panel.inflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.45),
    );
    canvas.drawRRect(
      panel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = ui.Gradient.linear(
          panel.outerRect.topLeft,
          panel.outerRect.bottomRight,
          [
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.02),
            Colors.black.withValues(alpha: 0.3),
          ],
          const [0, 0.5, 1],
        ),
    );

    // Engraved maker's plate below the dial.
    final plate = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 30),
      width: math.min(132, size.width * 0.46),
      height: 18,
    );
    _engrave(canvas, 'KEYSTONE  ·  Nº 2026', plate.center, size.width * 0.032);

    // Rivets: domed, with a dark ring where they sit in the plate.
    for (final p in [
      const Offset(28, 28),
      Offset(size.width - 28, 28),
      Offset(28, size.height - 28),
      Offset(size.width - 28, size.height - 28),
    ]) {
      canvas.drawCircle(p + const Offset(0.6, 1.2), 5.2, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawCircle(
        p,
        4.6,
        Paint()
          ..shader = ui.Gradient.radial(
            p - const Offset(1.5, 1.8),
            5.4,
            const [Color(0xFFF4F6F8), Color(0xFFA3A8AE), Color(0xFF50555B)],
            const [0, 0.45, 1],
          ),
      );
    }

    // Hinges on the left: knuckle cylinders.
    for (final f in [0.2, 0.8]) {
      final r = Rect.fromLTWH(-7, size.height * f - 24, 15, 48);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.shift(const Offset(1, 3)), const Radius.circular(6)),
        Paint()..color = Colors.black.withValues(alpha: 0.5),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(6)),
        Paint()
          ..shader = ui.Gradient.linear(
            r.centerLeft,
            r.centerRight,
            const [Color(0xFF575C62), Color(0xFFE6E9EC), Color(0xFF8E939A), Color(0xFF3E4248)],
            const [0, 0.35, 0.6, 1],
          ),
      );
      canvas.drawLine(
        Offset(r.left, r.center.dy),
        Offset(r.right, r.center.dy),
        Paint()
          ..color = _steelDark
          ..strokeWidth = 1,
      );
    }

    // The face turns away from the key light as the door opens.
    if (swing > 0) {
      canvas.drawRRect(rr, Paint()..color = Colors.black.withValues(alpha: 0.32 * swing));
    }
  }

  /// Engraved lettering: a dark cut with a light lower lip.
  void _engrave(Canvas canvas, String text, Offset center, double size) {
    TextPainter tp(Color c) => TextPainter(
      text: TextSpan(
        text: text,
        style: Typeface.sans.style(size: size, weight: FontWeight.w700, color: c, letterSpacing: size * 0.35),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final lip = tp(Colors.white.withValues(alpha: 0.16));
    final cut = tp(Colors.black.withValues(alpha: 0.7));
    final o = center - Offset(cut.width / 2, cut.height / 2);
    lip.paint(canvas, o + const Offset(0, 0.8));
    cut.paint(canvas, o);
  }

  @override
  bool shouldRepaint(DoorPainter old) => old.bolts != bolts || old.swing != swing;
}
