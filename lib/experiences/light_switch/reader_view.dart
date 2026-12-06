import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/experience_shell.dart';
import '../../core/typefaces.dart';

class ReaderPalette {
  const ReaderPalette({
    required this.background,
    required this.ink,
    required this.muted,
    required this.card,
    required this.accent,
    required this.line,
    required this.isNight,
  });

  final Color background;
  final Color ink;
  final Color muted;
  final Color card;
  final Color accent;
  final Color line;
  final bool isNight;

  static const day = ReaderPalette(
    background: Color(0xFFF4EFE6),
    ink: Color(0xFF1C1A17),
    muted: Color(0xFF8A8277),
    card: Color(0xFFEAE3D6),
    accent: Color(0xFFB4502B),
    line: Color(0xFFDDD5C6),
    isNight: false,
  );

  static const night = ReaderPalette(
    background: Color(0xFF12110F),
    ink: Color(0xFFEDE6D9),
    muted: Color(0xFF8B8378),
    card: Color(0xFF1D1B18),
    accent: Color(0xFFE08A5E),
    line: Color(0xFF2A2724),
    isNight: true,
  );
}

/// FOLIO — an original editorial reading interface.
class ReaderView extends StatelessWidget {
  const ReaderView({super.key, required this.palette});

  final ReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return ColoredBox(
      color: p.background,
      child: CustomPaint(
        painter: p.isNight ? _LampGlowPainter() : null,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(24, shellTopInset(context) + 6, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('FOLIO', style: eyebrow(p.ink, size: 11, spacing: 4)),
              const SizedBox(height: 20),
              Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 58,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: p.isNight ? 0.6 : 0.2),
                            blurRadius: 8,
                            offset: const Offset(2, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: const CustomPaint(painter: BookCoverPainter()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A Harbour in Winter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Typeface.serif.style(size: 15, color: p.ink, fontStyle: FontStyle.italic),
                        ),
                        const SizedBox(height: 2),
                        Text('M. Ellery', style: Typeface.sans.style(size: 12, color: p.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 56),
                ],
              ),
              const SizedBox(height: 34),
              Center(
                child: Text('IX', style: Typeface.serif.style(size: 15, color: p.accent, letterSpacing: 3)),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'The Keeper\'s Ledger',
                  textAlign: TextAlign.center,
                  style: Typeface.serif.style(size: 26, color: p.ink, height: 1.15),
                ),
              ),
              const SizedBox(height: 26),
              _DropCapParagraph(
                palette: p,
                text:
                    'Every evening at a quarter past four, Wren climbed the ninety-one steps with the '
                    'oil can in one hand and the ledger in the other. The ledger was older than the '
                    'lamp. Its first pages recorded ships by name; the later ones only the weather.',
              ),
              const SizedBox(height: 14),
              _Paragraph(
                palette: p,
                text:
                    'Tonight the sea was flat and the colour of pewter. She wrote the date, then '
                    '"calm", then sat with the pen above the page for a long while, listening to the '
                    'clockwork turn the light.',
              ),
              const SizedBox(height: 14),
              _Paragraph(
                palette: p,
                text:
                    'Below, in the harbour, someone had left a single window lit. She decided it was '
                    'meant for her, and wrote that down too.',
              ),
              const SizedBox(height: 30),
              _Progress(palette: p, value: 0.62),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('p. 184 of 296', style: Typeface.sans.style(size: 11.5, color: p.muted)),
                  const Spacer(),
                  Text('62%', style: Typeface.sans.style(size: 11.5, color: p.muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.palette, required this.text});

  final ReaderPalette palette;
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Typeface.book.style(size: 16.5, color: palette.ink.withValues(alpha: 0.9), height: 1.55));
}

class _DropCapParagraph extends StatelessWidget {
  const _DropCapParagraph({required this.palette, required this.text});

  final ReaderPalette palette;
  final String text;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: text.substring(0, 1),
          style: Typeface.serif.style(size: 44, color: palette.accent, height: 0.9),
        ),
        TextSpan(text: text.substring(1)),
      ],
    ),
    style: Typeface.book.style(size: 16.5, color: palette.ink.withValues(alpha: 0.9), height: 1.55),
  );
}

class _LampGlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width - 54, 140);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = ui.Gradient.radial(c, size.width * 0.9, const [Color(0x22FFB45C), Color(0x00FFB45C)]),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Progress extends StatelessWidget {
  const _Progress({required this.palette, required this.value});

  final ReaderPalette palette;
  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Container(
              width: c.maxWidth,
              decoration: BoxDecoration(color: palette.line, borderRadius: BorderRadius.circular(2)),
            ),
            Container(
              width: c.maxWidth * value,
              decoration: BoxDecoration(color: palette.accent, borderRadius: BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Original cover art: a lighthouse casting a beam over a winter sea.
class BookCoverPainter extends CustomPainter {
  const BookCoverPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), const [Color(0xFF1E3A33), Color(0xFF122721)]),
    );
    // Stars.
    final star = Paint()..color = const Color(0xFFF2E6C9).withValues(alpha: 0.6);
    const pts = [
      [0.12, 0.10],
      [0.3, 0.06],
      [0.82, 0.12],
      [0.66, 0.2],
      [0.2, 0.26],
      [0.9, 0.3],
    ];
    for (final s in pts) {
      canvas.drawCircle(Offset(s[0] * w, s[1] * h), 0.9, star);
    }
    // Moon.
    canvas.drawCircle(Offset(w * 0.74, h * 0.2), 9, Paint()..color = const Color(0xFFF2E6C9));
    canvas.drawCircle(Offset(w * 0.77, h * 0.185), 8.2, Paint()..color = const Color(0xFF1D3831));
    // Beam.
    final lamp = Offset(w * 0.3, h * 0.42);
    final beam = Path()
      ..moveTo(lamp.dx, lamp.dy)
      ..lineTo(w * 1.1, h * 0.28)
      ..lineTo(w * 1.1, h * 0.5)
      ..close();
    canvas.drawPath(
      beam,
      Paint()..shader = ui.Gradient.linear(lamp, Offset(w, lamp.dy), const [Color(0x66F4D79B), Color(0x00F4D79B)]),
    );
    // Tower.
    final tower = Path()
      ..moveTo(w * 0.25, h * 0.45)
      ..lineTo(w * 0.35, h * 0.45)
      ..lineTo(w * 0.38, h * 0.66)
      ..lineTo(w * 0.22, h * 0.66)
      ..close();
    canvas.drawPath(tower, Paint()..color = const Color(0xFFE9DEC6));
    canvas.drawRect(Rect.fromLTWH(w * 0.235, h * 0.53, w * 0.13, h * 0.03), Paint()..color = const Color(0xFFB4502B));
    canvas.drawRect(Rect.fromLTWH(w * 0.265, h * 0.4, w * 0.07, h * 0.05), Paint()..color = const Color(0xFFF4D79B));
    // Sea.
    final sea = Path()..moveTo(0, h * 0.66);
    for (var x = 0.0; x <= w; x += 4) {
      sea.lineTo(x, h * 0.66 + math.sin(x * 0.18) * 1.5);
    }
    sea
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(sea, Paint()..color = const Color(0xFF0E1F1B));
    // Title.
    final tp = TextPainter(
      text: TextSpan(
        text: 'A Harbour\nin Winter',
        style: Typeface.serif.style(size: 13, color: const Color(0xFFF2E6C9), height: 1.1),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 16);
    tp.paint(canvas, Offset(10, h * 0.72));
    final by = TextPainter(
      text: TextSpan(
        text: 'M. ELLERY',
        style: eyebrow(const Color(0xFFF2E6C9).withValues(alpha: 0.6), size: 6.5, spacing: 1.6),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    by.paint(canvas, Offset(10, h - 14));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
