import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/money.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'coin_world.dart';
import 'rolling_number.dart';

const _ink = Color(0xFF14231B);
const _muted = Color(0xFF6E7D72);
const _green = Color(0xFF1F3D2C);
const _goalPence = 180000;
const _startPence = 63500;
const _depositPence = 500;

/// 03 — Coin Jar.
///
/// Every deposit launches a coin on a ballistic arc into a glass jar. The
/// coin tumbles, clips the rim, collides with glass and the existing pile
/// and settles — all simulated, deterministic and resettable.
class CoinJarPage extends StatefulWidget {
  const CoinJarPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<CoinJarPage> createState() => _CoinJarPageState();
}

class _CoinJarPageState extends State<CoinJarPage> with TickerProviderStateMixin {
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _jarKey = GlobalKey();
  final GlobalKey _buttonKey = GlobalKey();

  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _toast = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  Duration _last = Duration.zero;

  CoinWorld? _world;
  Rect? _jarRect;
  int _balance = _startPence;
  int _drops = 0;
  final List<Coin> _pending = [];
  double _lastHaptic = 0;
  double _clock = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _layoutWorld());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toast.dispose();
    super.dispose();
  }

  void _layoutWorld() {
    if (!mounted) return;
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final jarBox = _jarKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || jarBox == null || !jarBox.hasSize) return;
    final origin = jarBox.localToGlobal(Offset.zero, ancestor: stackBox);
    final slot = origin & jarBox.size;
    // Jar proportions: a wide apothecary cylinder.
    final h = math.min(slot.height, slot.width * 1.05);
    final w = h * 0.78;
    final rect = Rect.fromCenter(center: slot.center, width: w, height: h);
    setState(() {
      _jarRect = rect;
      _world = _buildWorld(rect);
    });
  }

  static const double _k = 0.5;

  CoinWorld _buildWorld(Rect jar) {
    final glass = jar.width * 0.045;
    final coinR = jar.width * 0.135;
    final world = CoinWorld(
      left: jar.left + glass,
      right: jar.right - glass,
      bottom: (jar.bottom - glass * 1.6) / _k,
      rim: (jar.top + jar.height * 0.06) / _k,
      radius: coinR * 0.92,
      verticalScale: _k,
      cornerRadius: jar.width * 0.16,
    );
    world.prefill(17);
    return world;
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _clock += dt;
    final world = _world;
    if (world == null) return;
    world.step(dt);
    for (final impact in world.impacts) {
      if (_clock - _lastHaptic > 0.07) {
        impact.strength > 700 ? Haptics.light() : Haptics.tick();
        _lastHaptic = _clock;
      }
    }
    world.impacts.clear();
    // Credit the balance the moment each new coin lands in the jar.
    for (final c in List.of(_pending)) {
      if (c.landed) {
        _pending.remove(c);
        _balance += _depositPence;
        _toast.forward(from: 0);
      }
    }
    if (world.isSettled && _pending.isEmpty) {
      _ticker.stop();
      _last = Duration.zero;
    }
    setState(() {});
  }

  void _deposit() {
    final world = _world;
    final jar = _jarRect;
    if (world == null || jar == null) return;
    if (world.coins.length > 60) {
      _reset();
      return;
    }
    Haptics.light();
    final stackBox = _stackKey.currentContext!.findRenderObject() as RenderBox;
    final btnBox = _buttonKey.currentContext!.findRenderObject() as RenderBox;
    final from = btnBox.localToGlobal(btnBox.size.center(Offset.zero), ancestor: stackBox);
    final rng = Seeded(100 + _drops);
    final coin = world.drop(
      x: from.dx,
      y: from.dy / _k,
      targetX: jar.center.dx + rng.range(-jar.width * 0.18, jar.width * 0.18),
      seed: 200 + _drops,
    );
    _drops++;
    _pending.add(coin);
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _reset() {
    _ticker.stop();
    _last = Duration.zero;
    _toast.value = 0;
    final jar = _jarRect;
    setState(() {
      _balance = _startPence;
      _drops = 0;
      _pending.clear();
      if (jar != null) _world = _buildWorld(jar);
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final progress = _balance / _goalPence;
    return ExperienceShell(
      info: widget.info,
      onReplay: _reset,
      darkContent: false,
      child: Stack(
        key: _stackKey,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFEEF3EB), Color(0xFFE2EADF)],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, top + 2, 24, bottom + 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('STASH', style: eyebrow(_ink, size: 11, spacing: 4)),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('GOAL', style: eyebrow(_muted, size: 9.5)),
                              const SizedBox(height: 4),
                              Text(
                                'A new road bike',
                                style: Typeface.sans.style(size: 19, weight: FontWeight.w600, color: _ink),
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    RollingNumber(
                                      key: const ValueKey('jar-balance'),
                                      value: _balance ~/ 100,
                                      prefix: '£',
                                      style: Typeface.sans.style(
                                        size: 38,
                                        weight: FontWeight.w700,
                                        color: _ink,
                                        letterSpacing: -1,
                                        features: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'of ${formatGbp(_goalPence, showPence: false)}',
                                      style: Typeface.sans.style(size: 13, color: _muted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        _DepositButton(key: _buttonKey, onTap: _deposit),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ProgressBar(value: progress),
                    const SizedBox(height: 6),
                    Text(
                      '${(progress * 100).toStringAsFixed(1)}% · ${formatGbp(_goalPence - _balance, showPence: false)} to go',
                      style: Typeface.sans.style(size: 12, color: _muted),
                    ),
                    Expanded(
                      child: SizedBox(key: _jarKey, width: double.infinity),
                    ),
                    const _InfoRow(icon: Icons.local_fire_department_rounded, title: 'Saving streak', value: '9 weeks'),
                    const SizedBox(height: 10),
                    const _InfoRow(icon: Icons.flag_rounded, title: 'On track for', value: 'August'),
                  ],
                ),
              ),
            ),
          ),
          if (_world != null && _jarRect != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _JarPainter(world: _world!, jar: _jarRect!, k: _k, frame: _clock),
                ),
              ),
            ),
          if (_jarRect != null)
            Positioned(
              left: _jarRect!.right - 30,
              top: _jarRect!.top - 4,
              child: AnimatedBuilder(
                animation: _toast,
                builder: (context, _) {
                  final v = _toast.value;
                  final appear = easeOutBack(interval(v, 0, 0.2));
                  final fade = 1 - interval(v, 0.75, 1);
                  return Opacity(
                    opacity: (appear.clamp(0, 1) * fade).toDouble(),
                    child: Transform.translate(
                      offset: Offset(0, -18 * v),
                      child: Transform.scale(
                        scale: 0.6 + 0.4 * appear,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            '£5 in',
                            style: Typeface.sans.style(size: 12, weight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _DepositButton extends StatefulWidget {
  const _DepositButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<_DepositButton> createState() => _DepositButtonState();
}

class _DepositButtonState extends State<_DepositButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Save five pounds',
      child: GestureDetector(
        key: const ValueKey('jar-deposit'),
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: _green,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [BoxShadow(color: _green.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
            ),
            child: Text(
              'Drop £5',
              style: Typeface.sans.style(size: 15, weight: FontWeight.w700, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      builder: (context, v, _) => Container(
        height: 8,
        decoration: BoxDecoration(color: _ink.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2E6B48), Color(0xFF4FA36F)]),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: BoxDecoration(
        border: Border.all(color: _ink.withValues(alpha: 0.1)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: _ink.withValues(alpha: 0.07), shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: _ink.withValues(alpha: 0.75)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Typeface.sans.style(size: 13.5, color: _ink),
            ),
          ),
          Text(
            value,
            style: Typeface.sans.style(size: 13.5, weight: FontWeight.w600, color: _ink),
          ),
        ],
      ),
    );
  }
}

/// Glass jar, coins and their shadows.
class _JarPainter extends CustomPainter {
  _JarPainter({required this.world, required this.jar, required this.k, required this.frame});

  final CoinWorld world;
  final Rect jar;
  final double k;
  final double frame;

  @override
  void paint(Canvas canvas, Size size) {
    final coinR = jar.width * 0.135;
    final rimH = jar.width * 0.12;
    final body = RRect.fromRectAndCorners(
      jar,
      topLeft: Radius.circular(jar.width * 0.06),
      topRight: Radius.circular(jar.width * 0.06),
      bottomLeft: Radius.elliptical(jar.width * 0.2, jar.width * 0.14),
      bottomRight: Radius.elliptical(jar.width * 0.2, jar.width * 0.14),
    );

    // Contact shadow on the table.
    final tableShadow = Rect.fromCenter(
      center: Offset(jar.center.dx + 6, jar.bottom + 4),
      width: jar.width * 1.2,
      height: rimH * 1.1,
    );
    canvas.save();
    canvas.translate(tableShadow.center.dx, tableShadow.center.dy);
    canvas.scale(1, tableShadow.height / tableShadow.width);
    canvas.drawCircle(
      Offset.zero,
      tableShadow.width / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          tableShadow.width / 2,
          [
            const Color(0xFF1E3326).withValues(alpha: 0.34),
            const Color(0xFF1E3326).withValues(alpha: 0.16),
            const Color(0xFF1E3326).withValues(alpha: 0),
          ],
          const [0, 0.6, 1],
        ),
    );
    canvas.restore();
    // Tight contact line where the glass base meets the table.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(jar.center.dx, jar.bottom - 1), width: jar.width * 0.92, height: rimH * 0.32),
      Paint()..color = const Color(0xFF1E3326).withValues(alpha: 0.22),
    );
    // Gold caustic beneath the coins.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(jar.center.dx + 14, jar.bottom + 6), width: jar.width * 0.8, height: rimH * 0.5),
      Paint()
        ..color = const Color(0xFFE2A93B).withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Back wall of the glass.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(jar.topLeft, jar.bottomLeft, [
          Colors.white.withValues(alpha: 0.32),
          const Color(0xFFDDEBE2).withValues(alpha: 0.28),
        ]),
    );
    // Back rim.
    final rimRect = Rect.fromCenter(center: Offset(jar.center.dx, jar.top), width: jar.width, height: rimH);
    canvas.drawArc(
      rimRect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.7),
    );

    // Coins: separate the ones in front of the glass (still above the rim).
    final inJar = <Coin>[];
    final outside = <Coin>[];
    for (final c in world.coins) {
      (c.inside ? inJar : outside).add(c);
    }
    inJar.sort((a, b) => b.y.compareTo(a.y));

    // Coins inside the jar are recorded once, then drawn twice: straight
    // through the flat front of the glass, and compressed inwards through
    // the curved walls, which is how a cylinder of glass refracts.
    final rec = ui.PictureRecorder();
    final pc = Canvas(rec);
    for (final c in inJar) {
      _coin(pc, Offset(c.x, c.y * k), coinR, CoinWorld.faceRatio(c), c);
    }
    final coins = rec.endRecording();
    canvas.save();
    canvas.clipRRect(body.inflate(0.5));
    canvas.drawPicture(coins);
    final wall = jar.width * 0.085;
    for (final left in [true, false]) {
      final band = left
          ? Rect.fromLTWH(jar.left, jar.top, wall, jar.height)
          : Rect.fromLTWH(jar.right - wall, jar.top, wall, jar.height);
      canvas.save();
      canvas.clipRect(band);
      // Repaint the wall's backdrop (page + back glass) under the shifted coins.
      canvas.drawRect(
        band,
        Paint()
          ..shader = ui.Gradient.linear(jar.topCenter, jar.bottomCenter, const [Color(0xFFF3F7F1), Color(0xFFE1EAE0)]),
      );
      canvas.translate(jar.center.dx, 0);
      canvas.scale(0.9, 1);
      canvas.translate(-jar.center.dx, 0);
      canvas.drawPicture(coins);
      canvas.restore();
      // The wall's thickness tints and darkens what is seen through it.
      canvas.drawRect(
        band,
        Paint()
          ..shader = ui.Gradient.linear(
            left ? band.centerLeft : band.centerRight,
            left ? band.centerRight : band.centerLeft,
            [const Color(0xFF6E9C82).withValues(alpha: 0.38), const Color(0xFF6E9C82).withValues(alpha: 0.08)],
          ),
      );
    }
    canvas.restore();
    coins.dispose();

    _frontGlass(canvas, body, rimRect);

    for (final c in outside) {
      final p = Offset(c.x, c.y * k);
      if (p.dy > size.height + 40) continue;
      _coin(canvas, p, coinR, CoinWorld.faceRatio(c), c);
    }
  }

  void _frontGlass(Canvas canvas, RRect body, Rect rimRect) {
    final r = body.outerRect;
    // Fresnel: glass is brighter at grazing angles near the sides.
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          r.centerLeft,
          r.centerRight,
          [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.5),
          ],
          const [0, 0.14, 0.5, 0.84, 1],
        ),
    );
    // Tinted thick base.
    final base = Rect.fromLTWH(r.left, r.bottom - r.width * 0.12, r.width, r.width * 0.12);
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(
      base,
      Paint()
        ..shader = ui.Gradient.linear(base.topCenter, base.bottomCenter, [
          const Color(0xFFBFD9C8).withValues(alpha: 0.1),
          const Color(0xFF9FC4AE).withValues(alpha: 0.45),
        ]),
    );
    canvas.restore();
    // Specular strips.
    final strip = Paint()
      ..shader = ui.Gradient.linear(
        Offset(r.left, r.top),
        Offset(r.left, r.bottom),
        [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.75),
          Colors.white.withValues(alpha: 0.15),
        ],
        const [0, 0.3, 1],
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(r.left + r.width * 0.09, r.top + r.height * 0.1, r.width * 0.05, r.height * 0.72),
        const Radius.circular(8),
      ),
      strip,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(r.left + r.width * 0.17, r.top + r.height * 0.14, r.width * 0.015, r.height * 0.5),
        const Radius.circular(4),
      ),
      strip,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(r.right - r.width * 0.1, r.top + r.height * 0.2, r.width * 0.025, r.height * 0.55),
        const Radius.circular(6),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    // Outline.
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawRRect(
      body.deflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFF7FA58E).withValues(alpha: 0.35),
    );
    // Front rim: thick rolled lip.
    canvas.drawArc(
      rimRect,
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = Colors.white.withValues(alpha: 0.95),
    );
    canvas.drawArc(
      rimRect.translate(0, 2.5),
      0.1,
      math.pi - 0.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF7FA58E).withValues(alpha: 0.5),
    );
  }

  void _coin(Canvas canvas, Offset p, double r, double ratio, Coin c) {
    final h = math.max(1.2, r * ratio);
    final thickness = r * 0.16 * (1 - ratio * 0.5) + 1.5;
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(c.tilt * smoothstep(0, 1, c.settled) + (1 - c.settled) * math.sin(c.flip * 0.5) * 0.2);

    // Soft shadow on whatever is below, plus a tight contact occlusion.
    final shadowRect = Rect.fromCenter(center: Offset(2, thickness + 2.5), width: r * 2.2, height: h * 2.2);
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = ui.Gradient.radial(shadowRect.center, r * 1.1, [
          const Color(0xFF3A2A06).withValues(alpha: 0.30),
          const Color(0xFF3A2A06).withValues(alpha: 0),
        ]),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0.5, thickness + 0.8), width: r * 1.94, height: h * 1.94),
      Paint()..color = const Color(0xFF2A1C02).withValues(alpha: 0.35),
    );

    // Milled edge: a dark band with fine vertical reeding.
    final sideRect = Rect.fromLTRB(-r, 0, r, thickness);
    final bottomOval = Rect.fromCenter(center: Offset(0, thickness), width: r * 2, height: h * 2);
    final side = Path()
      ..addOval(bottomOval)
      ..addRect(sideRect);
    canvas.drawPath(
      side,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-r, 0),
          Offset(r, 0),
          const [Color(0xFF5E3F05), Color(0xFFB07C17), Color(0xFFE1B44A), Color(0xFF9A6A0F), Color(0xFF5A3C05)],
          const [0, 0.28, 0.42, 0.7, 1],
        ),
    );
    if (thickness > 2.4) {
      canvas.save();
      canvas.clipPath(side);
      final reed = Paint()
        ..color = const Color(0xFF3E2803).withValues(alpha: 0.45)
        ..strokeWidth = 0.6;
      final n = (r * 0.9).round();
      for (var i = 1; i < n; i++) {
        // Even spacing around the rim, compressed towards the sides.
        final x = -r * math.cos(math.pi * i / n);
        canvas.drawLine(Offset(x, h * 0.2), Offset(x, thickness + h * 0.9), reed);
      }
      canvas.restore();
    }

    // Face: metal reflects its surroundings as bands, not a soft blob.
    final lift = 0.92 + c.shade * 0.16;
    final face = Rect.fromCenter(center: Offset.zero, width: r * 2, height: h * 2);
    canvas.drawOval(
      face,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-r, -h),
          Offset(r, h),
          [
            const Color(0xFFB8841C),
            Color.lerp(const Color(0xFFFFEDB0), Colors.white, 0.12 * lift)!,
            const Color(0xFFE6B443),
            const Color(0xFFA9761A),
            const Color(0xFFE3B24A),
            const Color(0xFF8A5E10),
          ],
          const [0, 0.24, 0.42, 0.62, 0.78, 1],
        ),
    );
    // Rim: lit on the upper left, shaded on the lower right.
    canvas.drawOval(
      face.deflate(r * 0.06),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, r * 0.1)
        ..shader = ui.Gradient.linear(
          Offset(-r, -h),
          Offset(r, h),
          [
            const Color(0xFFFFF4CC).withValues(alpha: 0.9),
            const Color(0xFFD9A63A).withValues(alpha: 0.2),
            const Color(0xFF6E4A08).withValues(alpha: 0.75),
          ],
          const [0, 0.5, 1],
        ),
    );
    // Raised inner field: shadow below, highlight above.
    final field = face.deflate(r * 0.2);
    canvas.drawOval(
      field.shift(Offset(0, math.max(0.4, h * 0.03))),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF6E4A08).withValues(alpha: 0.5),
    );
    canvas.drawOval(
      field.shift(Offset(0, -math.max(0.4, h * 0.03))),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0xFFFFF1C2).withValues(alpha: 0.45 * ratio),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JarPainter old) => true;
}
