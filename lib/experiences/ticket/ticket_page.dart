import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'tear_geometry.dart';
import 'ticket_art.dart';

const _stubColor = Color(0xFFF4EEE1);
const _stubInk = Color(0xFF15171F);
const _cyan = Color(0xFF7FD3FF);

/// 05 — Ticket Tear.
///
/// Drag along the perforation. Progress follows the finger continuously;
/// the torn flap hinges at the tear front, bends in perspective and droops
/// under its own weight. Past the threshold the stub separates and falls
/// away with gravity, and the ticket is stamped as admitted.
class TicketPage extends StatefulWidget {
  const TicketPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<TicketPage> with TickerProviderStateMixin {
  static const _complete = 0.62;

  double _progress = 0;
  double _fingerDy = 0;
  bool _tearing = false;
  int _lastNotch = 0;

  late final AnimationController _finish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  late final AnimationController _fall = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  late final AnimationController _stamp = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _relax = AnimationController.unbounded(vsync: this);
  late final AnimationController _hint = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  double _finishFrom = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _finish.addListener(() => setState(() => _progress = lerp(_finishFrom, 1, Curves.easeIn.transform(_finish.value))));
    _relax.addListener(() => setState(() => _fingerDy = _relax.value));
  }

  @override
  void dispose() {
    for (final c in [_finish, _fall, _stamp, _relax, _hint]) {
      c.dispose();
    }
    super.dispose();
  }

  void _start(DragStartDetails d, double width, double lineY) {
    if (_done) return;
    final p = d.localPosition;
    final front = _progress * width;
    _tearing = (p.dy - lineY).abs() < 48 && p.dx < front + 70;
    if (_tearing) {
      _relax.stop();
      Haptics.light();
    }
  }

  void _update(DragUpdateDetails d, double width, double lineY) {
    if (!_tearing || _done) return;
    final p = d.localPosition;
    setState(() {
      _progress = advanceTear(_progress, p.dx, width);
      _fingerDy = p.dy - lineY;
    });
    // A tick for every perforation hole torn through.
    final notch = (_progress * 26).floor();
    if (notch != _lastNotch) {
      _lastNotch = notch;
      Haptics.tick();
    }
  }

  void _end(DragEndDetails d) {
    if (!_tearing || _done) return;
    _tearing = false;
    if (_progress >= _complete || d.velocity.pixelsPerSecond.dx > 900 && _progress > 0.3) {
      _completeTear();
    } else {
      // The partly-torn flap swings back to hang under its own weight.
      _relax.value = _fingerDy;
      _relax.animateWith(
        SpringSimulation(const SpringDescription(mass: 1, stiffness: 180, damping: 9), _fingerDy, 0, 0),
      );
    }
  }

  Future<void> _completeTear() async {
    _done = true;
    _finishFrom = _progress;
    await _finish.forward(from: 0);
    if (!mounted) return;
    Haptics.medium();
    _fall.forward(from: 0);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;
    _stamp.forward(from: 0);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    Haptics.heavy();
  }

  void _replay() {
    for (final c in [_finish, _fall, _stamp]) {
      c.stop();
      c.value = 0;
    }
    _relax.stop();
    setState(() {
      _progress = 0;
      _fingerDy = 0;
      _done = false;
      _lastNotch = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = shellTopInset(context);
    final w = math.min(size.width - 40, 360.0);
    final available = size.height - top - MediaQuery.paddingOf(context).bottom - 120;
    const stubH = 124.0;
    final bodyH = math.min(w * 1.12, available - stubH);
    final h = bodyH + stubH;
    final edge = TearEdge(width: w, lineY: bodyH);

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.5),
            radius: 1.2,
            colors: [Color(0xFF16204A), Color(0xFF070A18)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: top - 2,
              child: Center(child: Text('WALLET', style: eyebrow(Colors.white70, size: 11, spacing: 5))),
            ),
            Positioned(
              left: (size.width - w) / 2,
              top: top + 30,
              width: w,
              height: h + 200,
              child: AnimatedBuilder(
                animation: Listenable.merge([_fall, _stamp, _hint]),
                builder: (context, _) {
                  final settle = easeInOutCubic(interval(_fall.value, 0.2, 0.9));
                  return Transform.translate(
                    offset: Offset(0, settle * stubH * 0.45),
                    child: GestureDetector(
                      key: const ValueKey('ticket-surface'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (d) => _start(d, w, bodyH),
                      onHorizontalDragUpdate: (d) => _update(d, w, bodyH),
                      onHorizontalDragEnd: _end,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          SizedBox(width: w, height: h + 200),
                          Positioned(
                            left: 0,
                            top: bodyH,
                            child: const SizedBox(key: ValueKey('ticket-perforation')),
                          ),
                          _body(w, bodyH, edge),
                          _stub(w, bodyH, stubH, edge, attached: true),
                          _stub(w, bodyH, stubH, edge, attached: false),
                          if (!_done && _progress < 0.02) _hintDot(w, bodyH),
                          if (_stamp.value > 0) _stampWidget(w, bodyH),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: MediaQuery.paddingOf(context).bottom + 36,
              child: AnimatedBuilder(
                animation: _stamp,
                builder: (context, _) {
                  final v = easeOutCubic(interval(_stamp.value, 0.3, 1));
                  return Column(
                    children: [
                      Opacity(
                        opacity: (1 - v) * (_progress > 0.05 ? 0.4 : 1),
                        child: Text(
                          'Drag across the perforation to check in',
                          textAlign: TextAlign.center,
                          style: Typeface.sans.style(size: 13, color: Colors.white60),
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(0, (1 - v) * 16 - 20),
                        child: Opacity(
                          opacity: v,
                          child: Column(
                            children: [
                              Text(
                                'Checked in. Have a great night.',
                                style: Typeface.sans.style(size: 17, weight: FontWeight.w600, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '19:42 · Gate B · Floor',
                                style: Typeface.sans.style(size: 13, color: Colors.white60),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(double w, double bodyH, TearEdge edge) {
    final tearX = _progress * w;
    return Positioned(
      left: 0,
      top: 0,
      width: w,
      height: bodyH + 6,
      child: CustomPaint(
        painter: _ShadowPainter(_bodyPath(w, bodyH, edge, tearX)),
        child: ClipPath(
          clipper: _PathClipper(_bodyPath(w, bodyH, edge, tearX)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: ConcertArtPainter()),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'TOUR 2026  ·  FLOOR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: eyebrow(Colors.white70, size: 9.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('Nº 004219', style: Typeface.mono.style(size: 10, color: Colors.white60)),
                      ],
                    ),
                    const Spacer(),
                    Flexible(
                      flex: 4,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          'VELVET\nSTATIC',
                          style: Typeface.condensed.style(
                            size: 58,
                            weight: FontWeight.w800,
                            color: Colors.white,
                            height: 0.9,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Halcyon Hall · Manchester',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typeface.sans.style(size: 13, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '14.02.26  ·  19:30  ·  FLOOR B',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typeface.sans.style(size: 11, weight: FontWeight.w600, color: _cyan, letterSpacing: 1.2),
                    ),
                  ],
                ),
              ),
              // Torn fibre highlight along the body's torn edge.
              CustomPaint(painter: _FibrePainter(edge, 0, tearX, light: true)),
              // Perforation dots on the untorn remainder.
              CustomPaint(painter: _PerforationPainter(edge, tearX, w)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stub(double w, double bodyH, double stubH, TearEdge edge, {required bool attached}) {
    final tearX = _progress * w;
    if (attached && tearX >= w - 1) return const SizedBox.shrink();
    if (!attached && tearX <= 0.5) return const SizedBox.shrink();

    final clip = _stubPath(w, bodyH, stubH, edge, tearX, attached ? _Side.right : _Side.left);
    final face = ClipPath(
      clipper: _PathClipper(clip),
      child: SizedBox(
        width: w,
        height: bodyH + stubH,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: bodyH - 4,
              height: stubH + 4,
              child: _StubFace(height: stubH),
            ),
            if (!attached)
              CustomPaint(size: Size(w, bodyH + stubH), painter: _FibrePainter(edge, 0, tearX, light: false)),
            if (!attached)
              // Bend shading: darker toward the hinge where the paper curves.
              Positioned(
                left: math.max(0, tearX - 60),
                width: 60,
                top: bodyH,
                height: stubH,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.14 * (1 - _fall.value)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (attached) {
      return Positioned(
        left: 0,
        top: 0,
        child: CustomPaint(painter: _ShadowPainter(clip), child: face),
      );
    }

    // The torn flap hinges at the tear front.
    final pivot = Offset(tearX, bodyH);
    final f = _fall.value;
    final angle = flapAngle(_progress, _fingerDy) - f * f * 1.1;
    final bend = 0.42 * smoothstep(0, 0.6, _progress) * (1 - f);
    final drop = 0.5 * 2600 * math.pow(f * 1.2, 2) / 2;
    final m = Matrix4.identity()
      ..translateByDouble(pivot.dx + f * 40, pivot.dy + drop, 0, 1)
      ..setEntry(3, 2, 0.0016)
      ..rotateZ(angle)
      ..rotateY(bend)
      ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1);
    return Positioned(
      left: 0,
      top: 0,
      child: Opacity(
        opacity: 1 - interval(f, 0.7, 1),
        child: Transform(
          transform: m,
          child: CustomPaint(
            painter: _ShadowPainter(clip, lifted: 0.6 + f),
            child: face,
          ),
        ),
      ),
    );
  }

  Widget _hintDot(double w, double bodyH) {
    final t = _hint.value;
    final x = 14 + easeInOutCubic(interval(t, 0.1, 0.8)) * 90;
    final a = math.sin(interval(t, 0.0, 0.9) * math.pi);
    return Positioned(
      left: x - 14,
      top: bodyH - 14,
      child: IgnorePointer(
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.25 * a),
            border: Border.all(color: Colors.white.withValues(alpha: 0.8 * a), width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _stampWidget(double w, double bodyH) {
    final v = _stamp.value;
    final land = interval(v, 0, 0.35);
    final scale =
        lerp(2.2, 1, Curves.easeIn.transform(land)) + dampedSine(interval(v, 0.35, 1), decay: 6, freq: 18) * 0.04;
    return Positioned(
      right: 18,
      top: bodyH * 0.12,
      child: IgnorePointer(
        child: Opacity(
          opacity: land,
          child: Transform.rotate(
            angle: -0.22,
            child: Transform.scale(scale: scale, child: const _AdmittedStamp()),
          ),
        ),
      ),
    );
  }

  static const double _notch = 11;
  static const double _r = 18;

  Path _bodyPath(double w, double bodyH, TearEdge edge, double tearX) {
    final p = Path()
      ..moveTo(0, _r)
      ..arcToPoint(const Offset(_r, 0), radius: const Radius.circular(_r))
      ..lineTo(w - _r, 0)
      ..arcToPoint(Offset(w, _r), radius: const Radius.circular(_r))
      ..lineTo(w, bodyH - _notch)
      ..arcToPoint(Offset(w - _notch, bodyH), radius: const Radius.circular(_notch), clockwise: false);
    if (tearX > _notch) {
      p.lineTo(math.min(math.max(tearX, _notch), w - _notch), bodyH);
      edge.addEdge(p, math.min(tearX, w - _notch), _notch);
    } else {
      p.lineTo(_notch, bodyH);
    }
    p
      ..arcToPoint(Offset(0, bodyH - _notch), radius: const Radius.circular(_notch), clockwise: false)
      ..close();
    return p;
  }

  Path _stubPath(double w, double bodyH, double stubH, TearEdge edge, double tearX, _Side side) {
    final bottom = bodyH + stubH;
    final full = Path()
      ..moveTo(0, bodyH + _notch)
      ..arcToPoint(Offset(_notch, bodyH), radius: const Radius.circular(_notch), clockwise: false);
    if (tearX > _notch) {
      edge.addEdge(full, _notch, math.min(tearX, w - _notch));
    }
    full
      ..lineTo(w - _notch, bodyH)
      ..arcToPoint(Offset(w, bodyH + _notch), radius: const Radius.circular(_notch), clockwise: false)
      ..lineTo(w, bottom - _r)
      ..arcToPoint(Offset(w - _r, bottom), radius: const Radius.circular(_r))
      ..lineTo(_r, bottom)
      ..arcToPoint(Offset(0, bottom - _r), radius: const Radius.circular(_r))
      ..close();
    final half = side == _Side.left
        ? (Path()..addRect(Rect.fromLTRB(-10, bodyH - 10, tearX, bottom + 10)))
        : (Path()..addRect(Rect.fromLTRB(tearX, bodyH - 10, w + 10, bottom + 10)));
    return Path.combine(PathOperation.intersect, full, half);
  }
}

enum _Side { left, right }

class _StubFace extends StatelessWidget {
  const _StubFace({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _stubColor,
      padding: const EdgeInsets.fromLTRB(22, 18, 18, 16),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STUB 1 / 1',
                    style: Typeface.condensed.style(size: 28, weight: FontWeight.w800, color: _stubInk, height: 1),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Floor · Gate B · Row —',
                    style: Typeface.sans.style(size: 11.5, color: _stubInk.withValues(alpha: 0.7)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Keep this half',
                    style: Typeface.sans.style(size: 11.5, color: _stubInk.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                const SizedBox(width: 68, height: 68, child: CustomPaint(painter: FictionalQrPainter())),
                const SizedBox(height: 4),
                Text('SAMPLE', style: Typeface.mono.style(size: 7.5, color: _stubInk.withValues(alpha: 0.5))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdmittedStamp extends StatelessWidget {
  const _AdmittedStamp();

  @override
  Widget build(BuildContext context) {
    const c = Color(0xFF7CF0B4);
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c, width: 3),
        color: const Color(0xFF0B3A2A).withValues(alpha: 0.35),
      ),
      padding: const EdgeInsets.all(5),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: c.withValues(alpha: 0.7), width: 1),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'CHECKED IN',
                style: Typeface.condensed.style(size: 17, weight: FontWeight.w800, color: c, letterSpacing: 1),
              ),
              Text('14·02 · 19:42', style: Typeface.mono.style(size: 9, color: c)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathClipper extends CustomClipper<Path> {
  _PathClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_PathClipper old) => true;
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.path, {this.lifted = 0});

  final Path path;
  final double lifted;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      path.shift(Offset(0, 8 + lifted * 10)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 + lifted * 8),
    );
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => true;
}

/// Exposed paper fibres along a torn edge.
class _FibrePainter extends CustomPainter {
  _FibrePainter(this.edge, this.x0, this.x1, {required this.light});

  final TearEdge edge;
  final double x0;
  final double x1;
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    if (x1 - x0 < 2) return;
    final p = Path()..moveTo(x0, edge.lineY + edge.offsetAt(x0));
    edge.addEdge(p, x0, x1);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = light ? 2.2 : 1.6
        ..color = light
            ? const Color(0xFFE9E4FF).withValues(alpha: 0.7)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.6),
    );
  }

  @override
  bool shouldRepaint(_FibrePainter old) => old.x1 != x1;
}

class _PerforationPainter extends CustomPainter {
  _PerforationPainter(this.edge, this.tearX, this.width);

  final TearEdge edge;
  final double tearX;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = const Color(0xFF070A18);
    for (var x = 20.0; x < width - 16; x += 9) {
      if (x <= tearX) continue;
      canvas.drawCircle(Offset(x, edge.lineY), 2.1, dot);
    }
    canvas.drawLine(
      Offset(math.max(tearX, 14), edge.lineY - 0.5),
      Offset(width - 14, edge.lineY - 0.5),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, edge.lineY - 3), Offset(0, edge.lineY), [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.3),
        ])
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => old.tearX != tearX;
}
