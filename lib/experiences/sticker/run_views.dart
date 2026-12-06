import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/motion_math.dart';
import '../../core/typefaces.dart';

const _ink = Color(0xFF161616);
const _muted = Color(0xFF8A8A84);
const _orange = Color(0xFFFF5A2C);

/// STRIDE — run summary: stats, route map and kilometre splits.
class RunSummary extends StatelessWidget {
  const RunSummary({
    super.key,
    required this.route,
    required this.stickerSlotKey,
    required this.trophyKey,
    required this.trophies,
    required this.stickerSize,
  });

  final Animation<double> route;
  final GlobalKey stickerSlotKey;
  final GlobalKey trophyKey;
  final int trophies;
  final double stickerSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SizedBox(width: 86),
            Text('STRIDE', style: eyebrow(_ink, size: 11, spacing: 4)),
            const Spacer(),
            Container(
              key: trophyKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: _ink.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_outlined, size: 15, color: _ink),
                  const SizedBox(width: 5),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Text(
                      '$trophies',
                      key: ValueKey(trophies),
                      style: Typeface.sans.style(size: 13, weight: FontWeight.w700, color: _ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedBuilder(
          animation: route,
          builder: (context, _) {
            final done = route.value >= 1;
            return Row(
              children: [
                Flexible(
                  child: Text(
                    done ? 'New personal best' : 'Recording',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Typeface.sans.style(size: 22, weight: FontWeight.w700, color: _ink, letterSpacing: -0.4),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: done ? const Color(0xFF2DBE6C) : _orange, shape: BoxShape.circle),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 2),
        Text('Canal towpath · 07:12', style: Typeface.sans.style(size: 13, color: _muted)),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: route,
          builder: (context, _) {
            final p = easeInOutCubic(route.value);
            final km = 5.0 * p;
            final secs = (1601 * p).round();
            return Row(
              children: [
                _Stat(value: km.toStringAsFixed(2), label: 'KM'),
                _Stat(value: '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}', label: 'TIME'),
                const _Stat(value: '5:20', label: '/KM'),
                const _Stat(value: '162', label: 'BPM'),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AspectRatio(
          aspectRatio: 1.08,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: route,
                    builder: (context, _) => CustomPaint(painter: RouteMapPainter(route.value)),
                  ),
                ),
                Positioned(
                  right: 18,
                  bottom: 18,
                  child: KeyedSubtree(
                    key: const ValueKey('sticker-slot'),
                    child: SizedBox(key: stickerSlotKey, width: stickerSize, height: stickerSize),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('SPLITS', style: eyebrow(_muted, size: 9.5)),
        const SizedBox(height: 8),
        for (final (i, pace, frac) in const [
          (1, '5:31', 0.62),
          (2, '5:24', 0.7),
          (3, '5:18', 0.78),
          (4, '5:14', 0.84),
          (5, '5:05', 0.95),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  child: Text('Km $i', style: Typeface.sans.style(size: 13, color: _ink)),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: _orange.withValues(alpha: 0.25 + 0.6 * frac),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  pace,
                  style: Typeface.sans.style(
                    size: 13,
                    color: _ink,
                    weight: FontWeight.w600,
                    features: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Typeface.sans.style(
              size: 21,
              weight: FontWeight.w700,
              color: _ink,
              features: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(label, style: eyebrow(_muted, size: 9, spacing: 1.4)),
        ],
      ),
    );
  }
}

/// An original stylised city map with a looping running route.
class RouteMapPainter extends CustomPainter {
  RouteMapPainter(this.progress);

  final double progress;

  static Path routePath(Size s) {
    final w = s.width;
    final h = s.height;
    return Path()
      ..moveTo(w * 0.16, h * 0.78)
      ..cubicTo(w * 0.1, h * 0.5, w * 0.22, h * 0.24, w * 0.44, h * 0.22)
      ..cubicTo(w * 0.64, h * 0.2, w * 0.86, h * 0.3, w * 0.84, h * 0.46)
      ..cubicTo(w * 0.82, h * 0.6, w * 0.6, h * 0.55, w * 0.5, h * 0.62)
      ..cubicTo(w * 0.4, h * 0.7, w * 0.36, h * 0.82, w * 0.24, h * 0.8)
      ..lineTo(w * 0.17, h * 0.79);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEAEEE4));
    // Park.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.22, h * 0.32)
        ..cubicTo(w * 0.35, h * 0.2, w * 0.66, h * 0.26, w * 0.7, h * 0.4)
        ..cubicTo(w * 0.74, h * 0.55, w * 0.42, h * 0.66, w * 0.3, h * 0.58)
        ..cubicTo(w * 0.18, h * 0.5, w * 0.16, h * 0.4, w * 0.22, h * 0.32),
      Paint()..color = const Color(0xFFCFE2C3),
    );
    // River.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.62, -10)
        ..cubicTo(w * 0.78, h * 0.25, w * 1.02, h * 0.2, w + 10, h * 0.42),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.08
        ..color = const Color(0xFFC3DCEB),
    );
    // Lake.
    canvas.drawOval(Rect.fromLTWH(w * 0.78, h * 0.06, w * 0.18, h * 0.12), Paint()..color = const Color(0xFFC3DCEB));
    // Streets.
    final street = Paint()
      ..color = Colors.white
      ..strokeWidth = 5;
    final minor = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = 2;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-0.18);
    for (var i = -6; i <= 6; i++) {
      final x = i * w * 0.16;
      canvas.drawLine(Offset(x, -h), Offset(x, h), i.isEven ? street : minor);
      canvas.drawLine(Offset(-w, x), Offset(w, x), i % 3 == 0 ? street : minor);
    }
    canvas.restore();

    // Route.
    final path = routePath(size);
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * easeInOutCubic(progress));
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _orange.withValues(alpha: 0.2),
    );
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = ui.Gradient.linear(Offset(0, h), Offset(w, 0), const [Color(0xFFFF8A3D), Color(0xFFFF3D2C)]),
    );
    // Start point.
    final start = metric.getTangentForOffset(0)!.position;
    canvas.drawCircle(start, 7, Paint()..color = Colors.white);
    canvas.drawCircle(start, 4.5, Paint()..color = _ink);
    // Runner head.
    if (progress > 0 && progress < 1) {
      final head = metric.getTangentForOffset(metric.length * easeInOutCubic(progress))!.position;
      canvas.drawCircle(head, 12, Paint()..color = _orange.withValues(alpha: 0.2));
      canvas.drawCircle(head, 6, Paint()..color = Colors.white);
      canvas.drawCircle(head, 4, Paint()..color = _orange);
    }
    // Kilometre markers.
    for (var k = 1; k < 5; k++) {
      final f = k / 5;
      if (easeInOutCubic(progress) < f) break;
      final p = metric.getTangentForOffset(metric.length * f)!.position;
      canvas.drawCircle(p, 8, Paint()..color = Colors.white);
      final tp = TextPainter(
        text: TextSpan(
          text: '$k',
          style: Typeface.sans.style(size: 9, weight: FontWeight.w700, color: _ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
    // Subtle north arrow.
    final n = Offset(w - 24, 24);
    canvas.drawPath(
      Path()
        ..moveTo(n.dx, n.dy - 8)
        ..lineTo(n.dx + 5, n.dy + 6)
        ..lineTo(n.dx, n.dy + 3)
        ..lineTo(n.dx - 5, n.dy + 6)
        ..close(),
      Paint()..color = _ink.withValues(alpha: 0.4),
    );
    // Faint latitude noise grid for texture.
    final dot = Paint()..color = _ink.withValues(alpha: 0.03);
    for (var y = 0.0; y < h; y += 14) {
      for (var x = (y / 14).floor().isEven ? 0.0 : 7.0; x < w; x += 14) {
        canvas.drawCircle(Offset(x, y), 0.8, dot);
      }
    }
  }

  @override
  bool shouldRepaint(RouteMapPainter old) => old.progress != progress;
}
