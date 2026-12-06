import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'lake_scene.dart';

const _amber = Color(0xFFF2B33D);
const _paper = Color(0xFFF6F3EA);

/// 04 — Polaroid.
///
/// The shutter closes a seven-blade iris and fires a flash. An instant
/// print ejects from the camera slot on an underdamped spring, settles at
/// a casual angle and develops through an animated colour matrix. The
/// caption is then hand-written in. The print can be picked up and shaken
/// — which (unscientifically) speeds up development.
class PolaroidPage extends StatefulWidget {
  const PolaroidPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<PolaroidPage> createState() => _PolaroidPageState();
}

class _PolaroidPageState extends State<PolaroidPage> with TickerProviderStateMixin {
  late final Ticker _live;
  double _time = 0;

  late final AnimationController _shutter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final AnimationController _eject = AnimationController.unbounded(vsync: this);
  late final AnimationController _develop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6200),
  );
  late final AnimationController _caption = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _discard = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final AnimationController _drag = AnimationController.unbounded(vsync: this);

  bool _hasPrint = false;
  double _capturedTime = 0;
  int _exposures = 8;
  Offset _dragOffset = Offset.zero;
  Offset _dragFrom = Offset.zero;
  double _dragTilt = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _live = createTicker((e) => setState(() => _time = e.inMicroseconds / 1e6))..start();
    _develop.addListener(() {
      if (_develop.value > 0.72 && !_caption.isAnimating && _caption.value == 0) {
        _caption.forward();
      }
    });
    _drag.addListener(() {
      setState(() {
        final v = _drag.value;
        _dragOffset = Offset.lerp(_dragFrom, Offset.zero, v)!;
        _dragTilt *= 0.9;
      });
    });
  }

  @override
  void dispose() {
    _live.dispose();
    for (final c in [_shutter, _eject, _develop, _caption, _discard, _drag]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _shoot() async {
    if (_busy) return;
    _busy = true;
    if (_hasPrint) {
      await _discard.forward(from: 0);
    }
    if (!mounted) return;
    Haptics.medium();
    _capturedTime = _time;
    setState(() {
      _hasPrint = false;
      _dragOffset = Offset.zero;
      _exposures = _exposures <= 1 ? 8 : _exposures - 1;
    });
    _discard.value = 0;
    _develop.value = 0;
    _caption.value = 0;
    await _shutter.forward(from: 0);
    if (!mounted) return;
    setState(() => _hasPrint = true);
    // The motor whirrs the print out.
    for (var i = 0; i < 4; i++) {
      Future<void>.delayed(Duration(milliseconds: 90 * i), Haptics.tick);
    }
    _eject.value = 0;
    _eject.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 90, damping: 11), 0, 1, 0));
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    _develop.forward();
    _busy = false;
  }

  void _replay() {
    _busy = false;
    for (final c in [_shutter, _develop, _caption, _discard]) {
      c.stop();
      c.value = 0;
    }
    _eject.stop();
    _eject.value = 0;
    setState(() {
      _hasPrint = false;
      _exposures = 8;
      _dragOffset = Offset.zero;
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    _drag.stop();
    setState(() {
      _dragOffset += d.delta;
      _dragTilt = (_dragTilt + d.delta.dx * 0.004).clamp(-0.25, 0.25);
    });
    // Shaking the print nudges development along.
    if (_develop.isAnimating || _develop.value < 1) {
      final boost = d.delta.distance * 0.0009;
      _develop.value = math.min(1, _develop.value + boost);
      if (_develop.value < 1) _develop.forward();
    }
  }

  void _onPanEnd(DragEndDetails d) {
    _dragFrom = _dragOffset;
    final speed = d.velocity.pixelsPerSecond.distance;
    _drag.value = 0;
    _drag.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 160, damping: 15), 0, 1, speed / 1600),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = shellTopInset(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final vfWidth = size.width - 32;
    final controlsH = 150.0 + bottomPad;
    final availH = size.height - top - controlsH - 20;
    final vfHeight = math.min(vfWidth * 1.25, availH);
    final vf = Rect.fromLTWH(16, top + 6, vfWidth, vfHeight);

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: Stack(
        children: [
          // Header.
          Positioned(
            right: 20,
            top: MediaQuery.paddingOf(context).top + 16,
            child: Row(
              children: [
                Text('GRAIN', style: eyebrow(Colors.white, size: 11, spacing: 4)),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    border: Border.all(color: _amber.withValues(alpha: 0.6)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'EXP ${_exposures.toString().padLeft(2, '0')}',
                    style: Typeface.mono.style(size: 10, color: _amber),
                  ),
                ),
              ],
            ),
          ),
          // Viewfinder.
          Positioned.fromRect(
            rect: vf,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: LakeScenePainter(time: _time)),
                  const CustomPaint(painter: _ViewfinderOverlay()),
                  AnimatedBuilder(
                    animation: _shutter,
                    builder: (context, _) => CustomPaint(painter: _IrisPainter(_shutter.value)),
                  ),
                ],
              ),
            ),
          ),
          // Eject slot along the top of the viewfinder.
          Positioned(
            left: vf.left + 30,
            right: size.width - vf.right + 30,
            top: vf.top - 3,
            height: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 0.5),
              ),
            ),
          ),
          if (_hasPrint) _print(vf),
          // Controls.
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomPad + 18,
            child: _Controls(onShutter: _shoot, hasShot: _hasPrint || _exposures < 8, time: _capturedTime),
          ),
          // Flash.
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _shutter,
              builder: (context, _) {
                final f = _shutter.value;
                final a = f < 0.45 ? 0.0 : math.max(0.0, 1 - (f - 0.45) / 0.4);
                return Container(color: Colors.white.withValues(alpha: a * 0.85));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _print(Rect vf) {
    final cardW = math.min(vf.width * 0.74, vf.height * 0.62);
    final cardH = cardW * 1.21;
    final finalCenter = vf.center + const Offset(0, 6);
    return AnimatedBuilder(
      animation: Listenable.merge([_eject, _develop, _caption, _discard]),
      builder: (context, _) {
        final e = _eject.value;
        final startY = vf.top - cardH / 2;
        final cy = lerp(startY, finalCenter.dy, e);
        final rot = lerp(0.0, -0.058, e) + _dragTilt;
        final scale = lerp(0.94, 1, e.clamp(0, 1).toDouble());
        final discard = easeInOutCubic(_discard.value);
        final emerging = e < 0.97 && _dragOffset == Offset.zero;
        Widget card = Transform.rotate(
          angle: rot + discard * 0.5,
          child: Transform.scale(
            scale: scale,
            child: _PolaroidCard(
              width: cardW,
              develop: _develop.value,
              caption: _caption.value,
              time: _capturedTime,
              lift: _dragOffset == Offset.zero ? 0 : 1,
            ),
          ),
        );
        card = GestureDetector(
          key: const ValueKey('polaroid-print'),
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          child: card,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                clipper: _SlotClipper(emerging ? vf.top : -1000),
                child: Stack(
                  children: [
                    Positioned(
                      left: finalCenter.dx - cardW / 2 + _dragOffset.dx + discard * 120,
                      top: cy - cardH / 2 + _dragOffset.dy + discard * 700,
                      width: cardW,
                      height: cardH,
                      child: Opacity(opacity: 1 - discard * 0.6, child: card),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SlotClipper extends CustomClipper<Rect> {
  _SlotClipper(this.top);

  final double top;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-200, top, size.width + 200, size.height + 400);

  @override
  bool shouldReclip(_SlotClipper old) => old.top != top;
}

class _PolaroidCard extends StatelessWidget {
  const _PolaroidCard({
    required this.width,
    required this.develop,
    required this.caption,
    required this.time,
    required this.lift,
  });

  final double width;
  final double develop;
  final double caption;
  final double time;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final inset = width * 0.06;
    final photo = width - inset * 2;
    return Container(
      width: width,
      height: width * 1.21,
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(2),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFBF9F3), Color(0xFFEDE9DE)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: lerp(14, 30, lift),
            offset: Offset(0, lerp(8, 22, lift)),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
      child: Column(
        children: [
          SizedBox(
            width: photo,
            height: photo,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(border: Border.all(color: Colors.black.withValues(alpha: 0.18), width: 0.6)),
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(developMatrix(develop)),
                child: CustomPaint(painter: LakeScenePainter(time: time)),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) {
                  final x = rect.width * caption * 1.15;
                  return ui.Gradient.linear(Offset(x - 18, 0), Offset(x, 0), const [Colors.white, Color(0x00FFFFFF)]);
                },
                child: Text(
                  'first light — Ardent',
                  style: Typeface.hand.style(size: width * 0.082, color: const Color(0xFF283044)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatefulWidget {
  const _Controls({required this.onShutter, required this.hasShot, required this.time});

  final VoidCallback onShutter;
  final bool hasShot;
  final double time;

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final label = Typeface.sans.style(size: 11, weight: FontWeight.w600, color: Colors.white54, letterSpacing: 1.4);
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('MONO', style: label),
              const SizedBox(width: 22),
              Text('SEPIA', style: label),
              const SizedBox(width: 22),
              Text('COLOUR', style: label.copyWith(color: _amber)),
              const SizedBox(width: 22),
              Text('DOUBLE', style: label),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white24),
              ),
              clipBehavior: Clip.antiAlias,
              child: widget.hasShot
                  ? CustomPaint(painter: LakeScenePainter(time: widget.time))
                  : const SizedBox.shrink(),
            ),
            Semantics(
              button: true,
              label: 'Shutter',
              child: GestureDetector(
                key: const ValueKey('polaroid-shutter'),
                onTapDown: (_) => setState(() => _down = true),
                onTapCancel: () => setState(() => _down = false),
                onTapUp: (_) => setState(() => _down = false),
                onTap: widget.onShutter,
                child: Container(
                  width: 78,
                  height: 78,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3.5),
                  ),
                  child: AnimatedScale(
                    scale: _down ? 0.86 : 1,
                    duration: const Duration(milliseconds: 110),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.flip_camera_ios_outlined, color: Colors.white70, size: 22),
            ),
          ],
        ),
      ],
    );
  }
}

class _ViewfinderOverlay extends CustomPainter {
  const _ViewfinderOverlay();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 0.6;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(size.width * i / 3, 0), Offset(size.width * i / 3, size.height), grid);
      canvas.drawLine(Offset(0, size.height * i / 3), Offset(size.width, size.height * i / 3), grid);
    }
    final c = size.center(Offset.zero);
    final focus = Paint()
      ..color = _amber
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    const s = 34.0;
    const l = 9.0;
    for (final dx in [-1, 1]) {
      for (final dy in [-1, 1]) {
        final corner = c + Offset(dx * s, dy * s);
        canvas.drawLine(corner, corner + Offset(-dx * l, 0), focus);
        canvas.drawLine(corner, corner + Offset(0, -dy * l), focus);
      }
    }
    final tp = TextPainter(
      text: TextSpan(
        text: 'f/2.8   1/125   ISO 400',
        style: Typeface.mono.style(size: 10, color: Colors.white70),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(14, size.height - 24));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Seven-blade iris. [t] 0..1 closes then reopens the aperture.
class _IrisPainter extends CustomPainter {
  _IrisPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final close = math.sin(t * math.pi);
    final c = size.center(Offset.zero);
    final maxR = size.longestSide * 0.75;
    final r = maxR * (1 - close);
    const blades = 7;
    final twist = close * 0.9;
    final hole = Path();
    for (var i = 0; i < blades; i++) {
      final a = twist + i * 2 * math.pi / blades;
      final p = c + offsetFromAngle(a, r);
      i == 0 ? hole.moveTo(p.dx, p.dy) : hole.lineTo(p.dx, p.dy);
    }
    hole.close();
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(hole, Offset.zero);
    canvas.drawPath(mask, Paint()..color = const Color(0xFF0B0B0C));
    final edge = Paint()
      ..color = const Color(0xFF3A3A3F)
      ..strokeWidth = 1.2;
    for (var i = 0; i < blades; i++) {
      final a = twist + i * 2 * math.pi / blades;
      final p = c + offsetFromAngle(a, r);
      final q = c + offsetFromAngle(a + 1.25, maxR * 1.2);
      canvas.drawLine(p, q, edge);
    }
  }

  @override
  bool shouldRepaint(_IrisPainter old) => old.t != t;
}
