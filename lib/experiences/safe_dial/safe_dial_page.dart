import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'dial_mechanics.dart';
import 'dial_painters.dart';

const _text = Color(0xFFE9ECEF);
const _muted = Color(0xFF7D848C);
const _red = Color(0xFFE5533D);
const _green = Color(0xFF5FD38D);

/// 08 — Safe Dial.
///
/// A machined combination dial tracked by circular drag. Rotation has
/// slight mechanical resistance and sticky detents with a haptic tick per
/// number; on release it springs into the nearest notch and registers the
/// number. The correct sequence spins the dial home, retracts the bolts and
/// swings the door open in perspective.
class SafeDialPage extends StatefulWidget {
  const SafeDialPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<SafeDialPage> createState() => _SafeDialPageState();
}

class _SafeDialPageState extends State<SafeDialPage> with TickerProviderStateMixin {
  static const code = [24, 8, 61];

  final ComboLock _lock = ComboLock(code);
  double _raw = 0;
  double _angle = 0;
  double _lastFingerAngle = 0;
  double _travel = 0;
  int _lastNumber = 0;

  late final AnimationController _snap = AnimationController.unbounded(vsync: this);
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final AnimationController _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  double _spinFrom = 0;
  bool _boltClunk = false;

  @override
  void initState() {
    super.initState();
    _snap.addListener(() => setState(() => _angle = _snap.value));
    _open.addListener(_onOpenTick);
  }

  @override
  void dispose() {
    _snap.dispose();
    _shake.dispose();
    _open.dispose();
    super.dispose();
  }

  void _onOpenTick() {
    final v = _open.value;
    // Dial spins home through one full turn.
    final spin = easeInOutCubic(interval(v, 0, 0.2));
    final home = DialMechanics.angleFor(0, near: _spinFrom) - 2 * math.pi;
    final a = lerp(_spinFrom, home, spin);
    final n = DialMechanics.numberAt(a);
    if (n != _lastNumber && spin < 1) {
      _lastNumber = n;
      if (n % 4 == 0) Haptics.tick();
    }
    if (!_boltClunk && v > 0.36) {
      _boltClunk = true;
      Haptics.heavy();
    }
    setState(() => _angle = a);
  }

  void _onPanStart(DragStartDetails d, Offset center) {
    if (_lock.isUnlocked) return;
    _snap.stop();
    _raw = _angle;
    _travel = 0;
    final p = d.localPosition - center;
    _lastFingerAngle = math.atan2(p.dy, p.dx);
  }

  void _onPanUpdate(DragUpdateDetails d, Offset center) {
    if (_lock.isUnlocked) return;
    final p = d.localPosition - center;
    if (p.distance < 12) return;
    final a = math.atan2(p.dy, p.dx);
    final delta = wrapAngle(a - _lastFingerAngle);
    _lastFingerAngle = a;
    // Mechanical resistance: the dial turns slightly less than the finger.
    _raw += delta * 0.93;
    _travel += delta.abs();
    final shown = DialMechanics.detent(_raw);
    final n = DialMechanics.numberAt(shown);
    if (n != _lastNumber) {
      _lastNumber = n;
      Haptics.tick();
    }
    setState(() => _angle = shown);
  }

  void _onPanEnd(DragEndDetails d) {
    if (_lock.isUnlocked) return;
    final target = DialMechanics.snap(_raw);
    _snap.value = _angle;
    _snap
        .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 22), _angle, target, 0))
        .whenComplete(() {
          if (!mounted) return;
          _raw = target;
          if (_travel > DialMechanics.step * 1.5) _register(DialMechanics.numberAt(target));
        });
  }

  void _register(int number) {
    final result = _lock.enter(number);
    switch (result) {
      case ComboResult.progress:
        Haptics.success();
        setState(() {});
      case ComboResult.unlocked:
        setState(() {});
        _unlock();
      case ComboResult.wrong:
        Haptics.error();
        _shake.forward(from: 0);
        setState(() {});
      case ComboResult.ignored:
        break;
    }
  }

  Future<void> _unlock() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    _spinFrom = _angle;
    _boltClunk = false;
    await _open.forward(from: 0);
    if (mounted) Haptics.success();
  }

  void _replay() {
    _snap.stop();
    _open.stop();
    _lock.reset();
    setState(() {
      _open.value = 0;
      _angle = 0;
      _raw = 0;
      _lastNumber = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final vault = math.min(size.width - 40, size.height - top - bottom - 250);
    final dial = vault * 0.7;
    final v = _open.value;
    final bolts = easeInOutCubic(interval(v, 0.2, 0.38));
    final pop = math.sin(interval(v, 0.38, 0.5) * math.pi) * 0.015;
    final swing = easeInOutCubic(interval(v, 0.46, 1));
    final unlocked = _lock.isUnlocked;

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF16191D), Color(0xFF0C0D0F)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, top, 20, bottom + 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('KEYSTONE', style: eyebrow(_text.withValues(alpha: 0.7), size: 11, spacing: 4)),
              const SizedBox(height: 14),
              Text(
                'Strongbox',
                style: Typeface.sans.style(size: 30, weight: FontWeight.w700, color: _text, letterSpacing: -0.6),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    unlocked ? Icons.lock_open_rounded : Icons.lock_rounded,
                    size: 13,
                    color: unlocked ? _green : _muted,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      unlocked ? 'Open · 3 documents' : 'Sealed · 3 documents',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Typeface.sans.style(size: 13, color: unlocked ? _green : _muted),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Center(
                child: SizedBox(
                  width: vault,
                  height: vault,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Recess and interior.
                      Positioned.fill(child: _Interior(light: interval(v, 0.45, 0.85))),
                      // Door.
                      Positioned.fill(
                        child: Transform(
                          alignment: Alignment.centerLeft,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0011)
                            ..rotateY(-swing * 1.3)
                            ..scaleByDouble(1 + pop, 1 + pop, 1, 1),
                          child: _Door(
                            size: vault,
                            dial: dial,
                            angle: _angle,
                            bolts: bolts,
                            swing: swing,
                            onPanStart: _onPanStart,
                            onPanUpdate: _onPanUpdate,
                            onPanEnd: _onPanEnd,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Center(
                child: AnimatedBuilder(
                  animation: _shake,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(dampedSine(_shake.value * 1.6, decay: 4, freq: 38) * 14, 0),
                    child: child,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < code.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: 54,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            color: i < _lock.entered.length ? _green.withValues(alpha: 0.14) : Colors.transparent,
                            border: Border.all(
                              color: _shake.isAnimating
                                  ? _red
                                  : (i < _lock.entered.length ? _green : _muted.withValues(alpha: 0.5)),
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            i < _lock.entered.length ? _lock.entered[i].toString().padLeft(2, '0') : '––',
                            style: Typeface.mono.style(
                              size: 12,
                              weight: FontWeight.w600,
                              color: i < _lock.entered.length ? _green : _muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 400),
                  opacity: unlocked ? 0 : 1,
                  child: Text('Demo combination  24 · 08 · 61', style: Typeface.mono.style(size: 11.5, color: _muted)),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({
    required this.size,
    required this.dial,
    required this.angle,
    required this.bolts,
    required this.swing,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
  });

  final double size;
  final double dial;
  final double angle;
  final double bolts;
  final double swing;
  final void Function(DragStartDetails, Offset) onPanStart;
  final void Function(DragUpdateDetails, Offset) onPanUpdate;
  final void Function(DragEndDetails) onPanEnd;

  @override
  Widget build(BuildContext context) {
    final center = Offset(dial / 2, dial / 2);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: DoorPainter(bolts: bolts, swing: swing),
          ),
        ),
        Center(
          child: SizedBox(
            width: dial,
            height: dial,
            child: GestureDetector(
              key: const ValueKey('safe-dial'),
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => onPanStart(d, center),
              onPanUpdate: (d) => onPanUpdate(d, center),
              onPanEnd: onPanEnd,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const RepaintBoundary(child: CustomPaint(painter: DialBezelPainter())),
                  Padding(
                    padding: EdgeInsets.all(dial * 0.06),
                    child: Transform.rotate(
                      angle: angle,
                      child: const RepaintBoundary(child: CustomPaint(painter: DialFacePainter())),
                    ),
                  ),
                  // Fixed studio lighting over the rotating face.
                  Padding(
                    padding: EdgeInsets.all(dial * 0.06),
                    child: const IgnorePointer(child: CustomPaint(painter: DialLightingPainter())),
                  ),
                  const IgnorePointer(child: CustomPaint(painter: DialIndexPainter())),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Interior extends StatelessWidget {
  const _Interior({required this.light});

  final double light;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.9),
            radius: 1.3,
            colors: [Color.lerp(const Color(0xFF0B0C0E), const Color(0xFF3B3224), light)!, const Color(0xFF070809)],
          ),
          border: Border.all(color: Colors.black, width: 3),
        ),
        child: Opacity(
          opacity: light,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(34, 30, 22, 22),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Item(icon: Icons.description_outlined, title: 'Property deed', sub: 'Flat 3 · sealed'),
                SizedBox(height: 10),
                _Item(icon: Icons.badge_outlined, title: 'Passport', sub: 'Expires 2031'),
                SizedBox(height: 10),
                _Item(icon: Icons.key_rounded, title: 'Recovery phrase', sub: '24 words · offline'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.title, required this.sub});

  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: 0.62,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1A15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFD79A).withValues(alpha: 0.15)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFFFFD79A)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    style: Typeface.sans.style(size: 12.5, weight: FontWeight.w600, color: _text),
                  ),
                  Text(sub, maxLines: 1, style: Typeface.sans.style(size: 11, color: _muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
