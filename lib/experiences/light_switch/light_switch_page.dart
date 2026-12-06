import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'cord_physics.dart';
import 'reader_view.dart';

/// 01 — Light Switch.
///
/// A ball-chain pull cord hangs from the top of an editorial reading app.
/// The handle tracks the finger through a rubber band, a 2D spring returns
/// it, and crossing the pull threshold toggles the theme with a feathered
/// radial "light" that spreads from the handle across the interface.
class LightSwitchPage extends StatefulWidget {
  const LightSwitchPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<LightSwitchPage> createState() => _LightSwitchPageState();
}

class _LightSwitchPageState extends State<LightSwitchPage> with TickerProviderStateMixin {
  static const double _threshold = 72;

  final CordSpring _spring = CordSpring();
  late final Ticker _ticker;
  late final AnimationController _reveal;
  Duration _last = Duration.zero;

  bool _dark = false;
  bool _revealToDark = true;
  Offset _revealOrigin = Offset.zero;
  bool _dragging = false;
  bool _armed = false;
  Offset _raw = Offset.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _dark = _revealToDark);
          _reveal.value = 0;
        }
      });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!_dragging) {
      _spring.step(dt);
      if (_spring.atRest) {
        _ticker.stop();
        _last = Duration.zero;
      }
    }
    setState(() {});
  }

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onPanStart(DragStartDetails d) {
    _dragging = true;
    _raw = _spring.displacement;
    _spring.velocity = Offset.zero;
    _ensureTicking();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    _raw += d.delta;
    _spring.displacement = cordRubberBand(_raw);
    final armedNow = _spring.displacement.dy > _threshold;
    if (armedNow != _armed) {
      _armed = armedNow;
      armedNow ? Haptics.medium() : Haptics.tick();
    }
  }

  void _onPanEnd(DragEndDetails d, Offset handleGlobal) {
    _dragging = false;
    // Hand the finger's release velocity to the spring (scaled for the
    // rubber band) so a flick snaps back harder than a slow release.
    final v = d.velocity.pixelsPerSecond;
    _spring.velocity = Offset(v.dx * 0.35, v.dy * 0.25);
    if (_armed && !_reveal.isAnimating) {
      _toggle(handleGlobal);
    }
    _armed = false;
    _ensureTicking();
  }

  void _toggle(Offset origin) {
    Haptics.heavy();
    _revealOrigin = origin;
    _revealToDark = !_dark;
    _reveal.forward(from: 0);
  }

  void _replay() {
    _reveal.stop();
    _reveal.value = 0;
    setState(() {
      _dark = false;
      _spring.displacement = const Offset(0, 46);
      _spring.velocity = Offset.zero;
    });
    _ensureTicking();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final from = _dark ? ReaderPalette.night : ReaderPalette.day;
    final to = _revealToDark ? ReaderPalette.night : ReaderPalette.day;
    final revealing = _reveal.value > 0;
    final shownDark = revealing ? _revealToDark : _dark;

    final anchor = Offset(size.width - 54, 0);
    final restLength = top + 118.0;
    final handle = anchor + Offset(0, restLength) + _spring.displacement;

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      darkContent: revealing ? _reveal.value > 0.5 == _revealToDark : _dark,
      surfaceColor: from.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ReaderView(palette: from),
          if (revealing)
            AnimatedBuilder(
              animation: _reveal,
              builder: (context, child) {
                final far = _farthestCorner(_revealOrigin, size) + 60;
                return ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => _revealMask(_revealOrigin, far, _reveal.value, _revealToDark),
                  child: child,
                );
              },
              child: ReaderView(palette: to),
            ),
          if (revealing)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _reveal,
                builder: (context, _) => CustomPaint(
                  painter: _LightFrontPainter(
                    origin: _revealOrigin,
                    progress: _reveal.value,
                    toDark: _revealToDark,
                    far: _farthestCorner(_revealOrigin, size) + 60,
                  ),
                ),
              ),
            ),
          // The cord and its handle.
          IgnorePointer(
            child: CustomPaint(
              painter: _CordPainter(
                anchor: anchor,
                handle: handle,
                velocity: _spring.velocity,
                dark: shownDark,
                glow: shownDark ? 1 : 0,
              ),
            ),
          ),
          Positioned(
            left: handle.dx - 36,
            top: handle.dy - 30,
            width: 72,
            height: 96,
            child: Semantics(
              button: true,
              label: 'Pull cord to switch ${_dark ? 'on' : 'off'} the light',
              child: GestureDetector(
                key: const ValueKey('light-cord-handle'),
                behavior: HitTestBehavior.opaque,
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: (d) => _onPanEnd(d, handle + const Offset(0, 22)),
                onTap: () {
                  // Accessibility: a tap behaves like a firm pull.
                  _spring.velocity = const Offset(0, 900);
                  _ensureTicking();
                  _toggle(handle + const Offset(0, 22));
                },
              ),
            ),
          ),
          Positioned(
            right: 20,
            top: handle.dy + 62,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _spring.displacement.dy.abs() < 2 && !revealing ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                child: Text(
                  shownDark ? 'LIGHTS ON' : 'NIGHT',
                  style: eyebrow((shownDark ? ReaderPalette.night : ReaderPalette.day).muted, size: 9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static double _farthestCorner(Offset p, Size s) {
    return [
      p.distance,
      (p - Offset(s.width, 0)).distance,
      (p - Offset(0, s.height)).distance,
      (p - Offset(s.width, s.height)).distance,
    ].reduce(math.max);
  }
}

/// Mask for the incoming theme. Switching on, light spreads outward from
/// the bulb; switching off, the lit area contracts back into it. The edge
/// width grows with the radius, like a real light's falloff, so it never
/// reads as a hard ring or a dark blob.
ui.Gradient _revealMask(Offset origin, double far, double progress, bool toDark) {
  const lit = Colors.white;
  const clear = Color(0x00FFFFFF);
  if (toDark) {
    // Night arrives from the edges; the remaining light shrinks to the lamp.
    final r = far * (1 - Curves.easeInOutCubic.transform(progress));
    final feather = math.max(70.0, r * 0.55);
    final a = clamp01((r - feather * 0.2) / far);
    final b = clamp01((r + feather) / far);
    return ui.Gradient.radial(
      origin,
      far,
      const [clear, clear, lit, lit],
      [0, a, math.min(1.0, math.max(a + 1e-3, b)), 1],
    );
  }
  final r = far * Curves.easeOutCubic.transform(progress);
  final feather = math.max(60.0, r * 0.45);
  final a = clamp01((r - feather) / far);
  final b = clamp01(r / far);
  return ui.Gradient.radial(
    origin,
    far,
    const [lit, lit, clear, clear],
    [0, a, math.min(1.0, math.max(a + 1e-3, b)), 1],
  );
}

/// Additive light on top of the reveal: a bulb flash and a warm bloom that
/// rides the spreading edge when switching on, and a warm pool that fades
/// at the lamp when switching off.
class _LightFrontPainter extends CustomPainter {
  _LightFrontPainter({required this.origin, required this.progress, required this.toDark, required this.far});

  final Offset origin;
  final double progress;
  final bool toDark;
  final double far;

  static const _warm = Color(0xFFFFC98A);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (toDark) {
      // The last of the light: a warm pool around the lamp that dims.
      final r = math.max(1.0, far * (1 - Curves.easeInOutCubic.transform(progress)) + 120);
      final k = 1 - Curves.easeIn.transform(progress);
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            origin,
            r,
            [_warm.withValues(alpha: 0.20 * k), _warm.withValues(alpha: 0.07 * k), _warm.withValues(alpha: 0)],
            const [0, 0.35, 1],
          ),
      );
      return;
    }
    final r = math.max(1.0, far * Curves.easeOutCubic.transform(progress));
    // Filament flash in the first moments.
    final flash = math.exp(-progress * 9);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(origin, 260, [_warm.withValues(alpha: 0.45 * flash), _warm.withValues(alpha: 0)]),
    );
    // Warm bloom just inside the advancing edge, fading as it settles.
    final bloom = math.sin(progress * math.pi) * 0.22;
    final edge = clamp01(r / (r + 80));
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          origin,
          r + 80,
          [
            _warm.withValues(alpha: 0),
            _warm.withValues(alpha: bloom * 0.4),
            _warm.withValues(alpha: bloom),
            _warm.withValues(alpha: 0),
          ],
          [0, math.max(0, edge - 0.35), math.max(0.01, edge - 0.08), 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_LightFrontPainter old) => old.progress != progress;
}

class _CordPainter extends CustomPainter {
  _CordPainter({
    required this.anchor,
    required this.handle,
    required this.velocity,
    required this.dark,
    required this.glow,
  });

  final Offset anchor;
  final Offset handle;
  final Offset velocity;
  final bool dark;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    // The cord lags behind the handle: its control point is pushed against
    // the direction of travel, so fast sways read as a whipping chain.
    final mid = Offset.lerp(anchor, handle, 0.5)!;
    final lag = Offset((-(handle.dx - anchor.dx) * 0.42 - velocity.dx * 0.03).clamp(-60.0, 60.0), 0);
    final control = mid + lag;

    // Ball chain: a fixed number of beads spread over the current length,
    // so stretching visibly opens the gaps between beads.
    final restLen = (handle.dy - anchor.dy).abs();
    final beads = (restLen / 7.2).clamp(12, 60).round();
    final pts = quadraticPoints(anchor, control, handle, beads);

    // Shadow of the chain on the page.
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: dark ? 0.35 : 0.13)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    for (final p in pts) {
      canvas.drawCircle(p + const Offset(3, 5), 1.9, shadow);
    }

    final linkPaint = Paint()
      ..color = dark ? const Color(0xFF8E7246) : const Color(0xFF9C7A45)
      ..strokeWidth = 0.9;
    for (var i = 0; i < pts.length - 1; i++) {
      canvas.drawLine(pts[i], pts[i + 1], linkPaint);
    }
    for (final p in pts) {
      final bead = Paint()
        ..shader = ui.Gradient.radial(
          p + const Offset(-0.7, -0.8),
          2.6,
          const [Color(0xFFFFF0C8), Color(0xFFC9A05C), Color(0xFF6E5126)],
          const [0, 0.55, 1],
        );
      canvas.drawCircle(p, 2.15, bead);
    }

    // Brass pull: oriented along the chain's final tangent.
    final tangent = handle - pts[pts.length - 2];
    final angle = math.atan2(tangent.dx, tangent.dy);
    canvas.save();
    canvas.translate(handle.dx, handle.dy);
    canvas.rotate(-angle);

    if (glow > 0) {
      canvas.drawCircle(
        const Offset(0, 24),
        46,
        Paint()
          ..shader = ui.Gradient.radial(const Offset(0, 24), 46, [
            const Color(0xFFFFC874).withValues(alpha: 0.20 * glow),
            const Color(0x00FFC874),
          ]),
      );
    }

    final shadowPath = Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-7, 4, 14, 40), const Radius.circular(7)));
    canvas.drawPath(
      shadowPath.shift(const Offset(5, 7)),
      Paint()
        ..color = Colors.black.withValues(alpha: dark ? 0.5 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // Collar.
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -1, 7, 7), const Radius.circular(2)),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-3.5, 0),
          const Offset(3.5, 0),
          const [Color(0xFF5E4420), Color(0xFFE8CD94), Color(0xFF6B4E24)],
          const [0, 0.5, 1],
        ),
    );
    // Body: a turned brass drop with a cylindrical highlight.
    final body = Path()
      ..moveTo(0, 4)
      ..cubicTo(6, 6, 8, 16, 8, 28)
      ..cubicTo(8, 38, 4.5, 44, 0, 44)
      ..cubicTo(-4.5, 44, -8, 38, -8, 28)
      ..cubicTo(-8, 16, -6, 6, 0, 4)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-8, 0),
          const Offset(8, 0),
          const [Color(0xFF5A3F1C), Color(0xFFB88B47), Color(0xFFF6E2B0), Color(0xFFC99A52), Color(0xFF6D4D22)],
          const [0, 0.28, 0.42, 0.62, 1],
        ),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0xFF3E2A10).withValues(alpha: 0.5),
    );
    // Turned rings.
    final ring = Paint()
      ..color = const Color(0xFF4A3313).withValues(alpha: 0.55)
      ..strokeWidth = 0.8;
    canvas.drawLine(const Offset(-7.6, 22), const Offset(7.6, 22), ring);
    canvas.drawLine(const Offset(-7.9, 25), const Offset(7.9, 25), ring);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CordPainter old) => old.handle != handle || old.dark != dark || old.velocity != velocity;
}
