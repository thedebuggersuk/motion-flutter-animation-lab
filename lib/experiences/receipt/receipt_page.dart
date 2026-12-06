import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/money.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'receipt_model.dart';
import 'receipt_paper.dart';

const _cream = Color(0xFFF3E9DA);
const _muted = Color(0xFF9C8F80);
const _bg = Color(0xFF17120E);
const _paidGreen = Color(0xFF3F6B4B);

enum _PayState { idle, processing, paid }

/// 02 — Receipt Print.
///
/// Tapping pay morphs the button into a spinner and then a success pill.
/// A printer head slides in and feeds a thermal receipt in discrete line
/// steps; the paper curls towards the viewer as it hangs, tears from the
/// printer with a zig-zag edge and settles with a damped drop and sway.
class ReceiptPage extends StatefulWidget {
  const ReceiptPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<ReceiptPage> createState() => _ReceiptPageState();
}

class _ReceiptPageState extends State<ReceiptPage> with TickerProviderStateMixin {
  static const order = CoffeeOrder.sample;

  _PayState _state = _PayState.idle;
  late final AnimationController _button = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _check = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _printer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _feed = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  int _lastStep = -1;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _feed.addListener(_onFeedTick);
  }

  @override
  void dispose() {
    for (final c in [_button, _check, _printer, _feed, _settle]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onFeedTick() {
    // A light tick for each printed line step.
    final step = (_feed.value * 11).floor();
    if (step != _lastStep && _feed.isAnimating) {
      _lastStep = step;
      if (step.isOdd) Haptics.tick();
    }
  }

  Future<void> _pay() async {
    if (_state != _PayState.idle) return;
    final run = ++_run;
    Haptics.light();
    setState(() => _state = _PayState.processing);
    await _button.forward();
    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!mounted || run != _run) return;
    setState(() => _state = _PayState.paid);
    Haptics.success();
    _button.reverse();
    _check.forward(from: 0);
    await _printer.forward();
    if (!mounted || run != _run) return;
    _lastStep = -1;
    await _feed.forward(from: 0);
    if (!mounted || run != _run) return;
    Haptics.medium();
    _settle.forward(from: 0);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted || run != _run) return;
    _printer.reverse();
  }

  void _replay() {
    _run++;
    for (final c in [_button, _check, _printer, _feed, _settle]) {
      c.stop();
      c.value = 0;
    }
    setState(() => _state = _PayState.idle);
  }

  @override
  Widget build(BuildContext context) {
    final top = shellTopInset(context);
    final size = MediaQuery.sizeOf(context);
    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: Stack(
        children: [
          Positioned.fill(
            child: _OrderView(top: top, payButton: _payButton()),
          ),
          // Printer + receipt.
          AnimatedBuilder(
            animation: Listenable.merge([_printer, _feed, _settle]),
            builder: (context, _) => _PrinterAndReceipt(
              top: top - 8,
              width: size.width,
              printer: _printer.value,
              feed: _feed.value,
              settle: _settle.value,
              order: order,
            ),
          ),
        ],
      ),
    );
  }

  Widget _payButton() {
    return LayoutBuilder(
      builder: (context, c) {
        return AnimatedBuilder(
          animation: Listenable.merge([_button, _check]),
          builder: (context, _) {
            final b = Curves.easeInOutCubic.transform(_button.value);
            final width = lerp(c.maxWidth, 56, b);
            final paid = _state == _PayState.paid;
            final color = paid ? _paidGreen : Color.lerp(_cream, const Color(0xFF2A221B), b)!;
            return Center(
              child: GestureDetector(
                key: const ValueKey('receipt-pay'),
                onTap: _pay,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  width: width,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: (paid ? _paidGreen : Colors.black).withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: switch (_state) {
                    _PayState.idle => Text(
                      'Pay ${order.total}',
                      style: Typeface.sans.style(size: 16, weight: FontWeight.w600, color: _bg),
                    ),
                    _PayState.processing => const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _cream),
                    ),
                    _PayState.paid => Opacity(
                      opacity: interval(_check.value, 0.1, 0.5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CustomPaint(size: const Size(18, 18), painter: _CheckPainter(interval(_check.value, 0.2, 1))),
                          if (width > 140) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Paid',
                              style: Typeface.sans.style(size: 16, weight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ],
                      ),
                    ),
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _OrderView extends StatelessWidget {
  const _OrderView({required this.top, required this.payButton});

  final double top;
  final Widget payButton;

  @override
  Widget build(BuildContext context) {
    const order = CoffeeOrder.sample;
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(24, top + 4, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('HEARTH  ·  COFFEE', style: eyebrow(_cream.withValues(alpha: 0.7), spacing: 3)),
          const SizedBox(height: 18),
          const Center(
            child: SizedBox(width: 210, height: 210, child: CustomPaint(painter: LatteCupPainter())),
          ),
          const SizedBox(height: 18),
          Text('Flat White', style: Typeface.display.style(size: 42, color: _cream, height: 1)),
          const SizedBox(height: 6),
          Text('Double ristretto · oat · 6 oz', style: Typeface.sans.style(size: 13, color: _muted)),
          const SizedBox(height: 22),
          for (final line in order.lines) ...[
            Row(
              children: [
                Text(
                  line.modifier ? '   + ${line.name}' : line.name,
                  style: Typeface.sans.style(size: 14, color: line.modifier ? _muted : _cream),
                ),
                const Spacer(),
                Text(
                  formatGbp(line.pence),
                  style: Typeface.sans.style(
                    size: 14,
                    color: line.modifier ? _muted : _cream,
                    features: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
          ],
          Container(height: 0.6, color: _cream.withValues(alpha: 0.14)),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Total',
                style: Typeface.sans.style(size: 15, weight: FontWeight.w600, color: _cream),
              ),
              const Spacer(),
              Text(
                order.total,
                style: Typeface.sans.style(
                  size: 15,
                  weight: FontWeight.w600,
                  color: _cream,
                  features: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(height: 56, child: payButton),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Simulated payment · no card is charged',
              style: Typeface.sans.style(size: 11, color: _muted.withValues(alpha: 0.7)),
            ),
          ),
          const SizedBox(height: 26),
          const _StampCard(stamped: 6, total: 8),
        ],
      ),
    );
  }
}

/// Loyalty card: a row of cup stamps, the last one free.
class _StampCard extends StatelessWidget {
  const _StampCard({required this.stamped, required this.total});

  final int stamped;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF221B15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cream.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('HEARTH CARD', style: eyebrow(_muted, size: 9.5))),
              Text('$stamped / $total', style: Typeface.mono.style(size: 11, color: _muted)),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              final d = math.min(30.0, (c.maxWidth - (total - 1) * 6) / total);
              return Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Container(
                      width: d,
                      height: d,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < stamped ? const Color(0xFFC8955C) : Colors.transparent,
                        border: Border.all(
                          color: i == total - 1 ? const Color(0xFFC8955C) : _cream.withValues(alpha: 0.18),
                          width: i == total - 1 ? 1.4 : 1,
                        ),
                      ),
                      child: Icon(
                        i == total - 1 ? Icons.redeem_rounded : Icons.local_cafe_rounded,
                        size: d * 0.5,
                        color: i < stamped
                            ? const Color(0xFF1A140F)
                            : (i == total - 1 ? const Color(0xFFC8955C) : _cream.withValues(alpha: 0.18)),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            'Two more stamps and the next one is on the house.',
            style: Typeface.sans.style(size: 12, color: _muted),
          ),
        ],
      ),
    );
  }
}

class _PrinterAndReceipt extends StatelessWidget {
  const _PrinterAndReceipt({
    required this.top,
    required this.width,
    required this.printer,
    required this.feed,
    required this.settle,
    required this.order,
  });

  final double top;
  final double width;
  final double printer;
  final double feed;
  final double settle;
  final CoffeeOrder order;

  @override
  Widget build(BuildContext context) {
    if (printer == 0 && feed == 0 && settle == 0) return const SizedBox.shrink();
    final paperW = math.min(width - 72, 300.0);
    final printerW = paperW + 36;
    final p = Curves.easeOutCubic.transform(printer);
    final slotY = top + 20;

    // Settle: after the tear, a damped drop plus pendulum sway around the
    // top edge of the paper.
    final drop = settle == 0 ? 0.0 : dampedStep(settle * 1.4, zeta: 0.42, omega: 9) * 34;
    final sway = settle == 0 ? 0.0 : dampedSine(settle * 1.5, decay: 3.2, freq: 11) * 0.045;

    // Emergence with discrete line-feed steps.
    final emerged = steppedFeed(feed);
    // The free end curls toward the viewer while it hangs and flattens as
    // more paper (weight) comes out and finally lands.
    final curl = (1 - emerged) * 0.55 * (1 - settle) + 0.06 * (1 - settle);
    // While printing, each line step jolts the paper sideways slightly.
    final jitter = feed > 0 && feed < 1 ? math.sin(feed * 11 * math.pi * 2) * 0.006 : 0.0;

    return Stack(
      children: [
        // Receipt, clipped at the printer slot until it tears free.
        Positioned(
          left: (width - paperW) / 2,
          top: slotY,
          width: paperW,
          height: 1000,
          child: ClipRect(
            clipper: _BelowSlotClipper(enabled: settle == 0),
            child: LayoutBuilder(
              builder: (context, c) {
                return Align(
                  alignment: Alignment.topCenter,
                  child: Transform.translate(
                    offset: Offset(0, -(1 - emerged) * receiptHeight + drop),
                    child: Transform(
                      alignment: Alignment.topCenter,
                      // Pivot where the paper leaves the slot.
                      origin: Offset(0, (1 - emerged) * receiptHeight),
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0014)
                        ..rotateZ(sway + jitter)
                        ..rotateX(-curl),
                      child: ReceiptPaper(
                        width: paperW,
                        order: order,
                        torn: settle > 0,
                        lift: (1 - settle).clamp(0, 1),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // Printer head.
        Positioned(
          left: (width - printerW) / 2,
          top: lerp(top - 120, slotY - 22, p),
          width: printerW,
          height: 34,
          child: Opacity(
            opacity: p,
            child: const CustomPaint(painter: _PrinterPainter()),
          ),
        ),
      ],
    );
  }
}

class _BelowSlotClipper extends CustomClipper<Rect> {
  _BelowSlotClipper({required this.enabled});

  final bool enabled;

  @override
  Rect getClip(Size size) => enabled
      ? Rect.fromLTWH(-40, 0, size.width + 80, size.height)
      : Rect.fromLTWH(-40, -400, size.width + 80, size.height + 400);

  @override
  bool shouldReclip(_BelowSlotClipper old) => old.enabled != enabled;
}

class _PrinterPainter extends CustomPainter {
  const _PrinterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    // Two-layer shadow: wide ambient plus a tight contact shadow.
    canvas.drawRRect(
      body.shift(const Offset(0, 10)).inflate(2),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      body.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // Moulded casing: lit top face rolling into a darker front face.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          const [Color(0xFF4A423B), Color(0xFF332C26), Color(0xFF1E1915), Color(0xFF120E0B)],
          const [0, 0.32, 0.6, 1],
        ),
    );
    // Rounded ends turn away from the light.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(w, 0),
          [
            Colors.black.withValues(alpha: 0.35),
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: 0.4),
          ],
          [0, 18 / w, 1 - 18 / w, 1],
        ),
    );
    // Satin sheen along the top edge, brightest left of centre.
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.42),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(Offset(w * 0.36, -h * 0.1), w * 0.55, [
          const Color(0x2EFFF2E2),
          const Color(0x00FFF2E2),
        ]),
    );
    // Parting line between top shell and front face.
    canvas.drawLine(
      Offset(10, h * 0.44),
      Offset(w - 10, h * 0.44),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(10, h * 0.44 + 1),
      Offset(w - 10, h * 0.44 + 1),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.05)
        ..strokeWidth = 1,
    );
    canvas.restore();
    // Bevel: bright upper rim, darker lower rim.
    canvas.drawRRect(
      body.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h),
          [
            Colors.white.withValues(alpha: 0.18),
            Colors.white.withValues(alpha: 0.02),
            Colors.black.withValues(alpha: 0.4),
          ],
          const [0, 0.5, 1],
        ),
    );
    // Recessed paper slot with an inner shadow.
    final slotRect = Rect.fromLTWH(14, h - 13, w - 28, 6);
    final slot = RRect.fromRectAndRadius(slotRect, const Radius.circular(3));
    canvas.drawRRect(slot, Paint()..color = const Color(0xFF050403));
    canvas.save();
    canvas.clipRRect(slot);
    canvas.drawRect(
      slotRect,
      Paint()
        ..shader = ui.Gradient.linear(slotRect.topCenter, slotRect.bottomCenter, [
          Colors.black,
          const Color(0xFF1A1512),
        ]),
    );
    canvas.restore();
    // Serrated steel tear bar along the lower lip of the slot.
    final bar = Rect.fromLTWH(slotRect.left + 2, slotRect.bottom - 0.5, slotRect.width - 4, 2.2);
    canvas.drawRect(
      bar,
      Paint()
        ..shader = ui.Gradient.linear(
          bar.centerLeft,
          bar.centerRight,
          const [Color(0xFF6E6A66), Color(0xFFCFCBC6), Color(0xFF8A8580), Color(0xFF5E5A56)],
          const [0, 0.35, 0.7, 1],
        ),
    );
    final teeth = Paint()..color = Colors.black.withValues(alpha: 0.45);
    for (var x = bar.left + 1.5; x < bar.right; x += 3) {
      canvas.drawRect(Rect.fromLTWH(x, bar.bottom - 0.8, 1, 0.8), teeth);
    }
    // Status LED in a small bezel.
    final led = Offset(w - 22, 10);
    canvas.drawCircle(led, 4, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawCircle(
      led,
      7,
      Paint()
        ..color = const Color(0xFF6FD08C).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      led,
      2.6,
      Paint()
        ..shader = ui.Gradient.radial(
          led - const Offset(0.8, 0.8),
          2.6,
          const [Color(0xFFD8FFE2), Color(0xFF6FD08C), Color(0xFF2E8A4C)],
          const [0, 0.5, 1],
        ),
    );
    // Vent grille, top left.
    final vent = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final ventHi = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final x = 18.0 + i * 5;
      canvas.drawLine(Offset(x, 7), Offset(x, 12), vent);
      canvas.drawLine(Offset(x + 0.9, 7.5), Offset(x + 0.9, 12.5), ventHi);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.12, size.height * 0.52)
      ..lineTo(size.width * 0.4, size.height * 0.8)
      ..lineTo(size.width * 0.9, size.height * 0.22);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * easeOutCubic(progress)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.progress != progress;
}

/// A top-down flat white with a poured rosetta, saucer and ceramic cup.
class LatteCupPainter extends CustomPainter {
  const LatteCupPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Saucer.
    canvas.drawCircle(
      c + const Offset(6, 12),
      r * 0.98,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(
      c,
      r * 0.98,
      Paint()
        ..shader = ui.Gradient.radial(
          c - Offset(r * 0.3, r * 0.35),
          r * 1.3,
          const [Color(0xFFEDE6DC), Color(0xFFBFB5A8), Color(0xFF8E857A)],
          const [0, 0.6, 1],
        ),
    );
    canvas.drawCircle(
      c,
      r * 0.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    // Handle.
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + Offset(r * 0.78, r * 0.2), width: r * 0.3, height: r * 0.16),
      Radius.circular(r * 0.08),
    );
    canvas.drawRRect(handle, Paint()..color = const Color(0xFFE9E3DA));
    // Cup body.
    canvas.drawCircle(
      c + const Offset(3, 6),
      r * 0.66,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      c,
      r * 0.66,
      Paint()
        ..shader = ui.Gradient.radial(
          c - Offset(r * 0.25, r * 0.3),
          r * 0.9,
          const [Color(0xFFFFFFFF), Color(0xFFE5DED4), Color(0xFFB9B0A3)],
          const [0, 0.55, 1],
        ),
    );
    // Coffee.
    final coffeeR = r * 0.56;
    canvas.drawCircle(
      c,
      coffeeR,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          coffeeR,
          const [Color(0xFFB27A4A), Color(0xFF8A5530), Color(0xFF5B341A)],
          const [0, 0.75, 1],
        ),
    );
    // Rosetta: stacked leaves narrowing towards the top, pulled through.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: coffeeR)));
    final milk = Paint()..color = const Color(0xFFF4E6CF);
    for (var i = 0; i < 7; i++) {
      final y = c.dy + coffeeR * 0.55 - i * coffeeR * 0.15;
      final w = coffeeR * (0.92 - i * 0.1);
      final leaf = Path()
        ..moveTo(c.dx - w, y - coffeeR * 0.02)
        ..quadraticBezierTo(c.dx, y + coffeeR * 0.2, c.dx + w, y - coffeeR * 0.02)
        ..quadraticBezierTo(c.dx, y + coffeeR * 0.1, c.dx - w, y - coffeeR * 0.02)
        ..close();
      canvas.drawPath(leaf, milk..color = const Color(0xFFF4E6CF).withValues(alpha: 0.92 - i * 0.04));
    }
    canvas.drawCircle(Offset(c.dx, c.dy - coffeeR * 0.5), coffeeR * 0.13, milk..color = const Color(0xFFF4E6CF));
    canvas.drawLine(
      Offset(c.dx, c.dy - coffeeR * 0.55),
      Offset(c.dx, c.dy + coffeeR * 0.85),
      Paint()
        ..color = const Color(0xFF8A5530)
        ..strokeWidth = 2,
    );
    canvas.restore();
    // Crema rim.
    canvas.drawCircle(
      c,
      coffeeR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFC7915C).withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
