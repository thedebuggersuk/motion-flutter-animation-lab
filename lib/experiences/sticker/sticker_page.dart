import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'peel_geometry.dart';
import 'run_views.dart';
import 'sticker_art.dart';

const _ink = Color(0xFF161616);
const _orange = Color(0xFFFF5A2C);

enum _Phase { hidden, stuck, peeling, settling, detached, collected }

/// 06 — Sticker Peel.
///
/// The achievement sticker is a textured triangle mesh. Dragging from any
/// point on it peels the nearest edge: every vertex beyond a moving fold
/// line wraps around a cylinder and lies back over the sticker, revealing
/// the adhesive underside, casting a shadow onto the stuck portion and
/// the map beneath. Short peels snap back; a full peel lifts the sticker
/// off, flips it and files it into the trophy case.
class StickerPage extends StatefulWidget {
  const StickerPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<StickerPage> createState() => _StickerPageState();
}

class _StickerPageState extends State<StickerPage> with TickerProviderStateMixin {
  static const double _size = 138;

  ui.Image? _front;
  ui.Image? _back;
  _Phase _phase = _Phase.hidden;

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _slotKey = GlobalKey();
  final GlobalKey _trophyKey = GlobalKey();
  Offset? _center;
  Offset? _trophy;

  Offset _corner = Offset.zero; // sticker-local
  Offset _dragStart = Offset.zero;
  Offset _peel = Offset.zero; // corner -> finger vector, sticker-local
  bool _gripReleased = false;
  int _trophies = 3;

  late final AnimationController _route = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final AnimationController _snap = AnimationController.unbounded(vsync: this);
  late final AnimationController _lift = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  late final AnimationController _toast = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  Offset _snapFrom = Offset.zero;
  Offset _liftFrom = Offset.zero;
  Offset _liftTo = Offset.zero;
  Offset _flyFrom = Offset.zero;
  double _flyAngle = 0;

  @override
  void initState() {
    super.initState();
    _snap.addListener(() => setState(() => _peel = _snapFrom * _snap.value));
    _lift.addListener(
      () => setState(() => _peel = Offset.lerp(_liftFrom, _liftTo, Curves.easeIn.transform(_lift.value))!),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  Future<void> _prepare() async {
    if (!mounted) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final (front, back) = await renderStickerTextures(_size, dpr);
    if (!mounted) return;
    _front = front;
    _back = back;
    _measure();
    _playIntro();
  }

  void _measure() {
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final slot = _slotKey.currentContext?.findRenderObject() as RenderBox?;
    final trophy = _trophyKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || slot == null || trophy == null) return;
    setState(() {
      _center = slot.localToGlobal(slot.size.center(Offset.zero), ancestor: stack);
      _trophy = trophy.localToGlobal(trophy.size.center(Offset.zero), ancestor: stack);
    });
  }

  Timer? _introTimer;

  void _playIntro() {
    _introTimer?.cancel();
    _route.forward(from: 0);
    _introTimer = Timer(const Duration(milliseconds: 1250), () {
      if (!mounted) return;
      setState(() => _phase = _Phase.stuck);
      _intro.forward(from: 0);
      _introTimer = Timer(const Duration(milliseconds: 260), Haptics.medium);
    });
  }

  @override
  void dispose() {
    _introTimer?.cancel();
    for (final c in [_route, _intro, _snap, _lift, _fly, _toast]) {
      c.dispose();
    }
    _front?.dispose();
    _back?.dispose();
    super.dispose();
  }

  void _replay() {
    for (final c in [_route, _intro, _lift, _fly, _toast]) {
      c.stop();
      c.value = 0;
    }
    _snap.stop();
    setState(() {
      _phase = _Phase.hidden;
      _peel = Offset.zero;
      _trophies = 3;
    });
    _playIntro();
  }

  // ---- Gesture -----------------------------------------------------------

  void _onPanStart(DragStartDetails d) {
    final c = _center;
    if (c == null || (_phase != _Phase.stuck && _phase != _Phase.settling)) return;
    final local = d.localPosition - c;
    if (local.distance > _size / 2 + 16) return;
    _snap.stop();
    final dir = local.distance < 10 ? const Offset(0.7071, 0.7071) : local / local.distance;
    _corner = const Offset(_size / 2, _size / 2) + dir * (_size / 2 - 1);
    _dragStart = d.localPosition;
    _peel = Offset.zero;
    _gripReleased = false;
    setState(() => _phase = _Phase.peeling);
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_phase != _Phase.peeling) return;
    final raw = d.localPosition - _dragStart;
    setState(() => _peel = peelResistance(raw));
    if (!_gripReleased && raw.distance > 16) {
      _gripReleased = true;
      Haptics.tick();
    }
  }

  void _onPanEnd(DragEndDetails d) {
    if (_phase != _Phase.peeling) return;
    final deformer = PeelDeformer(corner: _corner, finger: _corner + _peel);
    final lifted = deformer.liftedFraction(const Offset(_size / 2, _size / 2), _size / 2);
    final flick = d.velocity.pixelsPerSecond;
    final flickAlong = _peel.distance > 1 ? (flick.dx * _peel.dx + flick.dy * _peel.dy) / _peel.distance : 0.0;
    if (lifted > 0.5 || (lifted > 0.25 && flickAlong > 900)) {
      _peelOff();
    } else {
      // Re-stick: the paper springs back flat with a little overshoot.
      _phase = _Phase.settling;
      _snapFrom = _peel;
      _snap.value = 1;
      _snap
          .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 260, damping: 18), 1, 0, 0))
          .whenComplete(() {
            if (mounted && _phase == _Phase.settling) {
              Haptics.light();
              setState(() => _phase = _Phase.stuck);
            }
          });
    }
  }

  Future<void> _peelOff() async {
    Haptics.medium();
    final dir = _peel.distance < 1 ? const Offset(0.7, 0.7) : _peel / _peel.distance;
    _liftFrom = _peel;
    _liftTo = dir * (_size * 2.15);
    await _lift.forward(from: 0);
    if (!mounted) return;
    // Where the (now fully flipped) sticker's centre ended up.
    final deformer = PeelDeformer(corner: _corner, finger: _corner + _liftTo);
    final flipped = deformer.deform(const Offset(_size / 2, _size / 2)).position;
    _flyFrom = _center! - const Offset(_size / 2, _size / 2) + flipped;
    _flyAngle = math.atan2(dir.dy, dir.dx);
    setState(() => _phase = _Phase.detached);
    await _fly.forward(from: 0);
    if (!mounted) return;
    Haptics.success();
    setState(() {
      _phase = _Phase.collected;
      _trophies = 4;
    });
    _toast.forward(from: 0);
  }

  // ---- Build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      darkContent: false,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        child: Stack(
          key: _stackKey,
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, top + 2, 20, bottom + 16),
                child: RunSummary(
                  route: _route,
                  stickerSlotKey: _slotKey,
                  trophyKey: _trophyKey,
                  trophies: _trophies,
                  stickerSize: _size,
                ),
              ),
            ),
            if (_center != null && _front != null) ..._stickerLayers(),
            Positioned(
              left: 20,
              right: 20,
              bottom: bottom + 18,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _toast,
                  builder: (context, _) {
                    final v = _toast.value;
                    final a = easeOutBack(interval(v, 0, 0.18)).clamp(0.0, 1.0) * (1 - interval(v, 0.82, 1));
                    return Opacity(
                      opacity: a,
                      child: Transform.translate(
                        offset: Offset(0, (1 - a) * 20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(18)),
                          child: Row(
                            children: [
                              const Icon(Icons.emoji_events_rounded, color: _orange, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Sub-27 badge added to your collection',
                                  style: Typeface.sans.style(size: 13.5, weight: FontWeight.w600, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _stickerLayers() {
    final c = _center!;
    final origin = c - const Offset(_size / 2, _size / 2);
    switch (_phase) {
      case _Phase.hidden:
      case _Phase.collected:
        return const [];
      case _Phase.stuck:
      case _Phase.peeling:
      case _Phase.settling:
        return [
          Positioned(
            left: origin.dx - _size,
            top: origin.dy - _size,
            width: _size * 3,
            height: _size * 3,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _intro,
                builder: (context, _) {
                  final v = _intro.value;
                  final s = v >= 1
                      ? 1.0
                      : lerp(2.4, 1, Curves.easeIn.transform(interval(v, 0, 0.45))) +
                            dampedSine(interval(v, 0.45, 1), decay: 5, freq: 16) * 0.05;
                  return Opacity(
                    opacity: interval(v, 0, 0.3),
                    child: Transform.rotate(
                      angle: (1 - v) * -0.3,
                      child: Transform.scale(
                        scale: s,
                        child: CustomPaint(
                          painter: _PeelPainter(
                            front: _front!,
                            back: _back!,
                            size: _size,
                            corner: _corner,
                            finger: _corner + _peel,
                            dpr: MediaQuery.devicePixelRatioOf(context),
                            pressed: (1 - v) + (v < 1 ? 0 : 0),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ];
      case _Phase.detached:
        return [
          AnimatedBuilder(
            animation: _fly,
            builder: (context, _) {
              final v = _fly.value;
              final e = easeInOutCubic(v);
              final height = math.sin(v * math.pi);
              final pos = Offset.lerp(_flyFrom, _trophy ?? _flyFrom, e)! + Offset(0, height * -80);
              final scale = lerp(1.08, 0.2, e) * (1 + 0.06 * height);
              final flip = math.pi * (1 + e); // back -> front
              final showFront = math.cos(flip) > 0;
              // Edge-on faces catch less light.
              final shade = math.sin(flip).abs() * 0.35;
              final m = Matrix4.identity()
                ..setEntry(3, 2, 0.0018)
                ..rotateZ(_flyAngle * (1 - e) * 0.3)
                ..rotateY(flip)
                ..scaleByDouble(scale, scale, 1, 1);
              // The shadow stays on the page and drifts away with height.
              final shadowPos =
                  Offset.lerp(_flyFrom, _trophy ?? _flyFrom, e)! + Offset(8 + height * 26, 10 + height * 30);
              final shadowW = _size * scale * (0.5 + 0.5 * math.cos(flip).abs());
              return Stack(
                children: [
                  Positioned(
                    left: shadowPos.dx - shadowW / 2,
                    top: shadowPos.dy - _size * scale / 2,
                    width: shadowW,
                    height: _size * scale,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22 * (1 - e) * (1 - height * 0.5)),
                              blurRadius: 10 + height * 26,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: pos.dx - _size / 2,
                    top: pos.dy - _size / 2,
                    width: _size,
                    height: _size,
                    child: IgnorePointer(
                      child: Transform(
                        alignment: Alignment.center,
                        transform: m,
                        child: ColorFiltered(
                          colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: shade), BlendMode.srcATop),
                          child: RawImage(image: showFront ? _front : _back, width: _size, height: _size),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ];
    }
  }
}

/// Draws the sticker as a deformable textured mesh.
class _PeelPainter extends CustomPainter {
  _PeelPainter({
    required this.front,
    required this.back,
    required this.size,
    required this.corner,
    required this.finger,
    required this.dpr,
    required this.pressed,
  });

  final ui.Image front;
  final ui.Image back;
  final double size;
  final Offset corner;
  final Offset finger;
  final double dpr;
  final double pressed;

  static const int n = 28;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    canvas.translate(size, size); // painter is 3x the sticker; sticker sits in the middle
    final deformer = PeelDeformer(
      corner: corner,
      finger: finger,
      curlRadius: 15,
      perspectiveCenter: Offset(size / 2, size / 2),
    );
    final center = Offset(size / 2, size / 2);
    final r = size / 2;

    // Contact shadow of the part still stuck down.
    final disc = Path()..addOval(Rect.fromCircle(center: center, radius: r));
    Path stuck = disc;
    if (deformer.active) {
      final fold = deformer.foldPoint;
      final nrm = deformer.normal;
      final tangent = Offset(-nrm.dy, nrm.dx);
      final half = Path()
        ..moveTo((fold + tangent * 1000).dx, (fold + tangent * 1000).dy)
        ..lineTo((fold - tangent * 1000).dx, (fold - tangent * 1000).dy)
        ..lineTo((fold - tangent * 1000 - nrm * 2000).dx, (fold - tangent * 1000 - nrm * 2000).dy)
        ..lineTo((fold + tangent * 1000 - nrm * 2000).dx, (fold + tangent * 1000 - nrm * 2000).dy)
        ..close();
      stuck = Path.combine(PathOperation.intersect, disc, half);
    }
    // Where the sticker has lifted, the adhesive leaves a faint gloss.
    if (deformer.active) {
      final lifted = Path.combine(PathOperation.difference, disc, stuck);
      canvas.drawPath(lifted, Paint()..color = Colors.white.withValues(alpha: 0.22));
      canvas.drawPath(
        lifted,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.black.withValues(alpha: 0.06),
      );
    }
    // Tight ambient occlusion right at the edge, then a softer drop shadow.
    canvas.drawPath(
      stuck.shift(Offset(0, 0.6 + pressed * 4)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.8 + pressed * 4),
    );
    canvas.drawPath(
      stuck.shift(Offset(0, 2.5 + pressed * 10)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + pressed * 10),
    );

    // Build mesh.
    const count = (n + 1) * (n + 1);
    final positions = Float32List(count * 2);
    final tex = Float32List(count * 2);
    final colorsFront = Int32List(count);
    final colorsBack = Int32List(count);
    final angles = Float32List(count);
    final zs = Float32List(count);
    for (var j = 0; j <= n; j++) {
      for (var i = 0; i <= n; i++) {
        final k = j * (n + 1) + i;
        final p = Offset(i / n * size, j / n * size);
        final v = deformer.deform(p);
        positions[k * 2] = v.position.dx;
        positions[k * 2 + 1] = v.position.dy;
        tex[k * 2] = p.dx;
        tex[k * 2 + 1] = p.dy;
        angles[k] = v.angle;
        zs[k] = v.z;
        // Lighting from the upper left: the curl darkens as it turns away,
        // the underside brightens as it faces the viewer again.
        final a = v.angle;
        final lightDir = deformer.active ? (deformer.normal.dx * -0.6 + deformer.normal.dy * -0.8) : 0.0;
        final fs = (0.62 + 0.38 * math.cos(a) + 0.12 * math.sin(a) * lightDir).clamp(0.0, 1.0);
        final bs = (0.72 + 0.28 * -math.cos(a) - 0.1 * math.sin(a) * lightDir).clamp(0.0, 1.0);
        colorsFront[k] = _grey(fs);
        colorsBack[k] = _grey(bs);
      }
    }

    final flat = <int>[];
    final curlFront = <int>[];
    final backTris = <(double, List<int>)>[];
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final a = j * (n + 1) + i;
        final b = a + 1;
        final c = a + n + 1;
        final d = c + 1;
        for (final tri in [
          [a, b, c],
          [b, d, c],
        ]) {
          final ang = (angles[tri[0]] + angles[tri[1]] + angles[tri[2]]) / 3;
          if (ang <= 1e-4) {
            flat.addAll(tri);
          } else if (ang <= math.pi / 2) {
            curlFront.addAll(tri);
          } else {
            backTris.add(((zs[tri[0]] + zs[tri[1]] + zs[tri[2]]) / 3, tri));
          }
        }
      }
    }
    backTris.sort((x, y) => x.$1.compareTo(y.$1));
    final backIdx = <int>[for (final t in backTris) ...t.$2];

    final scale = Float64List.fromList([1 / dpr, 0, 0, 0, 0, 1 / dpr, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    final frontPaint = Paint()
      ..shader = ui.ImageShader(front, TileMode.clamp, TileMode.clamp, scale)
      ..filterQuality = FilterQuality.medium;
    final backPaint = Paint()
      ..shader = ui.ImageShader(back, TileMode.clamp, TileMode.clamp, scale)
      ..filterQuality = FilterQuality.medium;

    void draw(List<int> idx, Int32List colors, Paint paint) {
      if (idx.isEmpty) return;
      canvas.drawVertices(
        ui.Vertices.raw(
          VertexMode.triangles,
          positions,
          textureCoordinates: tex,
          colors: colors,
          indices: Uint16List.fromList(idx),
        ),
        BlendMode.modulate,
        paint,
      );
    }

    draw(flat, colorsFront, frontPaint);

    if (deformer.active) {
      // Shadow of the lifted flap on the stuck sticker and the page.
      final lift = math.min(1.0, deformer.length / 60);
      final shadow = Path();
      var started = false;
      for (var i = 0; i <= 72; i++) {
        final a = i / 72 * math.pi * 2;
        final p = center + Offset(math.cos(a), math.sin(a)) * r;
        if (deformer.depthOf(p) <= 0) continue;
        final q = deformer.deform(p).position;
        started ? shadow.lineTo(q.dx, q.dy) : shadow.moveTo(q.dx, q.dy);
        started = true;
      }
      if (started) {
        shadow.close();
        // Contact shadow: sharp where the flap meets the fold, soft beyond.
        canvas.drawPath(
          shadow.shift(Offset(2 * lift, 3.5 * lift)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.16 * lift)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.5 + 2 * lift),
        );
        canvas.drawPath(
          shadow.shift(Offset(6 * lift, 11 * lift)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.2 * lift)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 + 8 * lift),
        );
      }
      draw(curlFront, colorsFront, frontPaint);
      draw(backIdx, colorsBack, backPaint);
    }
  }

  static int _grey(double s) {
    final v = (s * 255).round().clamp(0, 255);
    return (0xFF << 24) | (v << 16) | (v << 8) | v;
  }

  @override
  bool shouldRepaint(_PeelPainter old) =>
      old.finger != finger || old.corner != corner || old.pressed != pressed || old.front != front;
}
