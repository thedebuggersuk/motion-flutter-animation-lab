import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'receipt_model.dart';

/// Height of the printed receipt, including perforations.
const double receiptHeight = 452;

const _ink = Color(0xFF2B2723);
const _paper = Color(0xFFFBF8F1);

/// The thermal receipt: monospaced print, dashed rules, barcode and
/// zig-zag perforations. The top edge becomes perforated once torn.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.width, required this.order, required this.torn, required this.lift});

  final double width;
  final CoffeeOrder order;
  final bool torn;

  /// 1 while hanging from the printer, 0 when settled flat.
  final double lift;

  @override
  Widget build(BuildContext context) {
    final mono = Typeface.mono.style(size: 11.2, color: _ink, height: 1.35);
    final bold = mono.copyWith(fontWeight: FontWeight.w700);
    return SizedBox(
      width: width,
      height: receiptHeight,
      child: CustomPaint(
        painter: _PaperShadowPainter(torn: torn, lift: lift),
        child: ClipPath(
          clipper: _PerforationClipper(topTorn: torn),
          child: CustomPaint(
            foregroundPainter: _PaperShadingPainter(lift: lift),
            child: ColoredBox(
              color: _paper,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'HEARTH COFFEE',
                      textAlign: TextAlign.center,
                      style: bold.copyWith(fontSize: 14, letterSpacing: 2),
                    ),
                    Text('48 Fenwick Lane · London', textAlign: TextAlign.center, style: mono),
                    const _Dashes(),
                    _row('ORDER #0412', 'TAKEAWAY', mono),
                    _row('06 DEC 2026', '08:41', mono),
                    const _Dashes(),
                    for (final l in order.lines)
                      _row(l.modifier ? '   + ${l.name}' : '${l.quantity}  ${l.name}', formatGbp(l.pence), mono),
                    const _Dashes(),
                    _row('TOTAL', order.total, bold.copyWith(fontSize: 13)),
                    _row('VAT 20% incl.', order.vat, mono),
                    _row('CARD •••• 4021', 'APPROVED', mono),
                    const SizedBox(height: 4),
                    Text(
                      'SIMULATED PAYMENT\nNO FUNDS MOVED',
                      textAlign: TextAlign.center,
                      style: mono.copyWith(fontSize: 9.5, color: _ink.withValues(alpha: 0.6)),
                    ),
                    const SizedBox(height: 12),
                    const SizedBox(height: 44, child: CustomPaint(painter: _BarcodePainter())),
                    const SizedBox(height: 6),
                    Text('0412 2026 1206 0841', textAlign: TextAlign.center, style: mono.copyWith(fontSize: 9.5)),
                    const Spacer(),
                    Text(
                      'THANK YOU · SEE YOU TOMORROW',
                      textAlign: TextAlign.center,
                      style: bold.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String a, String b, TextStyle s) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 0.5),
    child: Row(
      children: [
        Expanded(
          child: Text(a, style: s, maxLines: 1, overflow: TextOverflow.clip),
        ),
        Text(b, style: s),
      ],
    ),
  );
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 16, child: CustomPaint(painter: _DashPainter()));
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _ink.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + 3, size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Seeded(412);
    final p = Paint()..color = _ink;
    var x = size.width * 0.08;
    final end = size.width * 0.92;
    while (x < end) {
      final w = 1.0 + rng.nextInt(3) * 0.9;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), p);
      x += w + 1.2 + rng.nextInt(3) * 0.9;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Path _zigzag(Size size, {required bool top, required bool bottom}) {
  const tooth = 9.0;
  const depth = 5.0;
  final n = (size.width / tooth).floor();
  final step = size.width / n;
  final path = Path();
  if (top) {
    path.moveTo(0, depth);
    for (var i = 0; i < n; i++) {
      path.lineTo(i * step + step / 2, 0);
      path.lineTo((i + 1) * step, depth);
    }
  } else {
    path
      ..moveTo(0, 0)
      ..lineTo(size.width, 0);
  }
  if (bottom) {
    path.lineTo(size.width, size.height - depth);
    for (var i = n; i > 0; i--) {
      path.lineTo(i * step - step / 2, size.height);
      path.lineTo((i - 1) * step, size.height - depth);
    }
  } else {
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height);
  }
  path.close();
  return path;
}

class _PerforationClipper extends CustomClipper<Path> {
  _PerforationClipper({required this.topTorn});

  final bool topTorn;

  @override
  Path getClip(Size size) => _zigzag(size, top: topTorn, bottom: true);

  @override
  bool shouldReclip(_PerforationClipper old) => old.topTorn != topTorn;
}

class _PaperShadowPainter extends CustomPainter {
  _PaperShadowPainter({required this.torn, required this.lift});

  final bool torn;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _zigzag(size, top: torn, bottom: true);
    // Hanging paper casts a soft, distant shadow; settled paper a tight one.
    // Two layers: a broad ambient penumbra and a darker contact shadow that
    // fades out as the paper lifts away from the surface.
    final blur = lerp(7, 18, lift);
    final offset = Offset(0, lerp(6, 18, lift));
    canvas.drawPath(
      path.shift(offset),
      Paint()
        ..color = Colors.black.withValues(alpha: lerp(0.30, 0.26, lift))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
    final contact = 1 - lift;
    if (contact > 0.01) {
      canvas.drawPath(
        path.shift(const Offset(0, 1.5)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.28 * contact)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
  }

  @override
  bool shouldRepaint(_PaperShadowPainter old) => old.lift != lift || old.torn != torn;
}

/// Shading that sells the paper bend: a dark band where the paper enters
/// the printer and a soft gradient along the curled free end.
class _PaperShadingPainter extends CustomPainter {
  _PaperShadingPainter({required this.lift});

  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    if (lift <= 0.001) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 40),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 40), [
          Colors.black.withValues(alpha: 0.22 * lift),
          Colors.black.withValues(alpha: 0),
        ]),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 70, size.width, 70),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, size.height - 70), Offset(0, size.height), [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.35 * lift),
        ]),
    );
    // Vertical cylindrical shading across the width.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, 0),
          [
            Colors.black.withValues(alpha: 0.06 * lift),
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: 0.08 * lift),
          ],
          const [0, 0.45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_PaperShadingPainter old) => old.lift != lift;
}
