import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'globe_painter.dart';
import 'globe_projection.dart';

const _text = Color(0xFFE8EEFF);
const _muted = Color(0xFF7D8BB0);

/// 10 — Map to Globe.
///
/// Pinch out on the flat map and it continuously wraps onto a sphere;
/// pinch in and it unrolls. Land, graticule, ocean and pins all follow the
/// same projection, so nothing is cross-faded. Drag to rotate (with
/// inertia), tap a destination to fly to it, double-tap to toggle.
class GlobePage extends StatefulWidget {
  const GlobePage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<GlobePage> createState() => _GlobePageState();
}

class _GlobePageState extends State<GlobePage> with TickerProviderStateMixin {
  double _t = 0;
  double _lon = 10 * math.pi / 180;
  double _tilt = -0.3;
  double _lonVelocity = 0;
  int _selected = 0;
  int? _arcFrom;
  double _pulse = 0;

  double _t0 = 0;
  int _pointers = 0;
  bool _crossedHalf = false;

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late final AnimationController _morph = AnimationController.unbounded(vsync: this);
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  double _flyFromLon = 0, _flyToLon = 0, _flyFromTilt = 0, _flyToTilt = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _morph.addListener(() => setState(() => _t = _morph.value.clamp(0.0, 1.0)));
    _fly.addListener(() {
      final e = easeInOutCubic(_fly.value);
      setState(() {
        _lon = lerp(_flyFromLon, _flyToLon, e);
        _tilt = lerp(_flyFromTilt, _flyToTilt, e);
      });
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _morph.dispose();
    _fly.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _pulse += dt * 0.7;
    if (_pointers == 0 && !_fly.isAnimating) {
      // Inertial spin with friction; a slow idle drift on the globe.
      _lon += _lonVelocity * dt;
      _lonVelocity *= math.exp(-dt * 2.2);
      if (_lonVelocity.abs() < 0.02 && _t > 0.98) _lon += dt * 0.06;
    }
    setState(() {});
  }

  double _radius(Size s) => GlobeProjection.radiusFor(_t, s.width - 28, math.min(s.width, s.height) * 0.42);

  void _onScaleStart(ScaleStartDetails d) {
    _pointers = d.pointerCount;
    _t0 = _t;
    _morph.stop();
    _fly.stop();
    _lonVelocity = 0;
    _crossedHalf = _t > 0.5;
  }

  void _onScaleUpdate(ScaleUpdateDetails d, Size canvas) {
    _pointers = d.pointerCount;
    final r = _radius(canvas);
    setState(() {
      if (d.pointerCount >= 2) {
        _t = (_t0 + math.log(d.scale) * 1.35).clamp(0.0, 1.0);
        final half = _t > 0.5;
        if (half != _crossedHalf) {
          _crossedHalf = half;
          Haptics.tick();
        }
      }
      _lon -= d.focalPointDelta.dx / r;
      if (_t > 0.3) {
        _tilt = (_tilt - d.focalPointDelta.dy / r * _t).clamp(-1.1, 1.1);
      }
    });
  }

  void _onScaleEnd(ScaleEndDetails d, Size canvas) {
    _pointers = 0;
    _lonVelocity = -d.velocity.pixelsPerSecond.dx / _radius(canvas);
    _settleMorph(_t > 0.5 ? 1 : 0, velocity: d.scaleVelocity);
  }

  void _settleMorph(double target, {double velocity = 0}) {
    if (target == 1 && _t < 1) Haptics.light();
    _morph.value = _t;
    _morph.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 120, damping: 17), _t, target, velocity),
    );
  }

  void _toggle() {
    Haptics.medium();
    _settleMorph(_t > 0.5 ? 0 : 1);
  }

  void _select(int i) {
    Haptics.tick();
    final d = destinations[i];
    _arcFrom = _selected;
    _selected = i;
    _flyFromLon = _lon;
    // Take the short way round.
    _flyToLon = _lon + wrapAngle(d.lonRad - _lon);
    _flyFromTilt = _tilt;
    _flyToTilt = (-d.latRad).clamp(-1.0, 1.0);
    _lonVelocity = 0;
    _fly.forward(from: 0);
  }

  void _replay() {
    _morph.stop();
    _fly.stop();
    setState(() {
      _t = 0;
      _lon = 10 * math.pi / 180;
      _tilt = -0.3;
      _lonVelocity = 0;
      _selected = 0;
      _arcFrom = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final sel = destinations[_selected];
    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.1),
            radius: 1.1,
            colors: [Color(0xFF0E1C44), Color(0xFF040915)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, top, 0, bottom + 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('MERIDIAN', style: eyebrow(_text.withValues(alpha: 0.7), size: 11, spacing: 4)),
                          const SizedBox(height: 14),
                          Text(
                            'Field notes',
                            style: Typeface.sans.style(
                              size: 28,
                              weight: FontWeight.w700,
                              color: _text,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text('7 places pinned · 2 to go', style: Typeface.sans.style(size: 13, color: _muted)),
                        ],
                      ),
                    ),
                    _ModeToggle(globe: _t > 0.5, onTap: _toggle),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final size = Size(c.maxWidth, c.maxHeight);
                    return GestureDetector(
                      key: const ValueKey('globe-canvas'),
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: _onScaleStart,
                      onScaleUpdate: (d) => _onScaleUpdate(d, size),
                      onScaleEnd: (d) => _onScaleEnd(d, size),
                      onDoubleTap: _toggle,
                      child: CustomPaint(
                        size: size,
                        painter: GlobePainter(
                          t: _t,
                          centerLon: _lon,
                          tilt: _tilt,
                          selected: _selected,
                          pulse: _pulse,
                          flatWidth: size.width - 28,
                          // A slight pull-back mid-flight reads as a hop
                          // between places rather than a plain spin.
                          globeRadius:
                              math.min(size.width, size.height) *
                              0.42 *
                              (_fly.isAnimating ? 1 - 0.07 * math.sin(math.pi * _fly.value) : 1),
                          arcFrom: _fly.isAnimating ? _arcFrom : null,
                          arcProgress: _fly.value,
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Row(
                    key: ValueKey(_selected),
                    children: [
                      Flexible(
                        child: Text(
                          sel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Typeface.sans.style(size: 17, weight: FontWeight.w700, color: _text),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          sel.country,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Typeface.sans.style(size: 13, color: _muted),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${sel.lat.abs().toStringAsFixed(1)}°${sel.lat >= 0 ? 'N' : 'S'}  '
                        '${sel.lon.abs().toStringAsFixed(1)}°${sel.lon >= 0 ? 'E' : 'W'}',
                        style: Typeface.mono.style(size: 11, color: _muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  scrollDirection: Axis.horizontal,
                  itemCount: destinations.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final on = i == _selected;
                    return GestureDetector(
                      key: ValueKey('destination-$i'),
                      onTap: () => _select(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? const Color(0xFFFF7A3D) : Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          destinations[i].name,
                          style: Typeface.sans.style(
                            size: 13,
                            weight: FontWeight.w600,
                            color: on ? Colors.white : _text.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.globe, required this.onTap});

  final bool globe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, bool on) => AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: on ? Colors.white.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: Typeface.sans.style(size: 12, weight: FontWeight.w600, color: on ? _text : _muted),
      ),
    );
    return GestureDetector(
      key: const ValueKey('globe-toggle'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(19)),
        child: Row(children: [seg('Map', !globe), seg('Globe', globe)]),
      ),
    );
  }
}
