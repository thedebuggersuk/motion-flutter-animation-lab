import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/motion_math.dart';
import '../../core/typefaces.dart';
import 'live_activity_bridge.dart';
import 'order_timeline.dart';
import 'ramen_painter.dart';

const _cream = Color(0xFFF6EDE2);
const _muted = Color(0xFF9B8E80);
const _orange = Color(0xFFFF8A3D);
const _card = Color(0xFF221A14);

/// 09 — Island Timer.
///
/// A real-time order countdown with preparing → on the way → arriving →
/// delivered states. On iOS the order can be mirrored to a genuine Live
/// Activity (ActivityKit + WidgetKit, via a platform channel) which appears
/// in the system Dynamic Island. The in-app island beneath is a clearly
/// labelled *preview* of the compact and expanded presentations, and is
/// the fallback on Android and unsupported devices.
class IslandTimerPage extends StatefulWidget {
  const IslandTimerPage({super.key, required this.info, this.bridge});

  final ExperienceInfo info;
  final LiveActivityBridge? bridge;

  @override
  State<IslandTimerPage> createState() => _IslandTimerPageState();
}

class _IslandTimerPageState extends State<IslandTimerPage> with TickerProviderStateMixin {
  static const timeline = OrderTimeline();

  late final LiveActivityBridge _bridge = widget.bridge ?? LiveActivityBridge();
  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _island = AnimationController.unbounded(vsync: this);

  DateTime? _startedAt;
  Duration _elapsed = Duration.zero;
  OrderPhase _phase = OrderPhase.preparing;
  LiveActivityAvailability? _availability;
  bool _liveActive = false;
  bool _expanded = false;
  Timer? _collapse;

  @override
  void initState() {
    super.initState();
    _bridge.availability().then((a) {
      if (mounted) setState(() => _availability = a);
    });
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _collapse?.cancel();
    _ticker.dispose();
    _island.dispose();
    if (_liveActive) _bridge.end();
    super.dispose();
  }

  void _start() {
    _startedAt = DateTime.now();
    _elapsed = Duration.zero;
    _phase = OrderPhase.preparing;
    if (!_ticker.isActive) _ticker.start();
    _pulseIsland();
    setState(() {});
  }

  void _tick(Duration _) {
    final s = _startedAt;
    if (s == null) return;
    _elapsed = DateTime.now().difference(s);
    final phase = timeline.phaseAt(_elapsed);
    if (phase != _phase) {
      _phase = phase;
      if (_liveActive) _bridge.update(phase);
      phase == OrderPhase.delivered ? Haptics.success() : Haptics.medium();
      _pulseIsland();
      if (phase == OrderPhase.delivered) {
        _ticker.stop();
        if (_liveActive) {
          // Leave the "Delivered" state visible briefly, as iOS does.
          Future<void>.delayed(const Duration(seconds: 6), () {
            if (_phase == OrderPhase.delivered) {
              _bridge.end();
              if (mounted) setState(() => _liveActive = false);
            }
          });
        }
      }
    }
    setState(() {});
  }

  /// Expand the preview island for a moment on each state change, as a
  /// Live Activity alert would.
  void _pulseIsland() {
    _setExpanded(true);
    _collapse?.cancel();
    _collapse = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) _setExpanded(false);
    });
  }

  void _setExpanded(bool v) {
    _expanded = v;
    _island.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 230, damping: 19),
        _island.value,
        v ? 1 : 0,
        _island.velocity,
      ),
    );
  }

  Future<void> _toggleLive() async {
    if (_liveActive) {
      await _bridge.end();
      setState(() => _liveActive = false);
      return;
    }
    final s = _startedAt;
    if (s == null || _phase == OrderPhase.delivered) _start();
    final ok = await _bridge.start(
      dish: 'Miso Tantanmen',
      startedAt: _startedAt!,
      endsAt: _startedAt!.add(timeline.total),
      phase: _phase,
    );
    if (!mounted) return;
    Haptics.medium();
    setState(() {
      _liveActive = ok;
      if (!ok) _availability = LiveActivityAvailability.disabled;
    });
  }

  Future<void> _replay() async {
    if (_liveActive) {
      await _bridge.end();
      _liveActive = false;
    }
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final remaining = timeline.remaining(_elapsed);
    final progress = timeline.progress(_elapsed);
    final delivered = _phase == OrderPhase.delivered;

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1C140F), Color(0xFF0F0B08)],
          ),
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, top, 20, bottom + 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Text('UMAMI STREET', style: eyebrow(_cream.withValues(alpha: 0.75), size: 11, spacing: 4)),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 112,
                    height: 112,
                    child: Transform.rotate(
                      angle: _elapsed.inMilliseconds / 1000 * 0.05,
                      child: const CustomPaint(painter: RamenBowlPainter()),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Miso Tantanmen', style: Typeface.book.style(size: 26, color: _cream, height: 1.05)),
                        const SizedBox(height: 6),
                        Text('Order A27 · 2 items', style: Typeface.sans.style(size: 13, color: _muted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _cream.withValues(alpha: 0.06)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            delivered ? 'Collect at counter 3' : 'Ready in',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Typeface.sans.style(size: 13, color: _muted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PhasePill(phase: _phase),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _Countdown(text: delivered ? 'Ready' : OrderTimeline.format(remaining), dim: delivered),
                    const SizedBox(height: 14),
                    _Stepper(progress: progress, phase: _phase),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _LiveActivityCard(availability: _availability, active: _liveActive, onToggle: _toggleLive),
              const SizedBox(height: 14),
              Text('IN-APP PREVIEW', style: eyebrow(_muted, size: 9.5)),
              const SizedBox(height: 4),
              Text(
                'A drawing of the compact and expanded presentations — not the system Dynamic Island.',
                style: Typeface.sans.style(size: 11.5, color: _muted.withValues(alpha: 0.8), height: 1.35),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                key: const ValueKey('island-preview'),
                onTap: () {
                  Haptics.light();
                  _collapse?.cancel();
                  _setExpanded(!_expanded);
                },
                child: AnimatedBuilder(
                  animation: _island,
                  builder: (context, _) =>
                      _IslandPreview(t: _island.value, remaining: remaining, progress: progress, phase: _phase),
                ),
              ),
              const SizedBox(height: 14),
              const _InfoRow(icon: Icons.confirmation_number_outlined, text: 'Pickup code A27 · counter 3'),
              const SizedBox(height: 8),
              const _InfoRow(icon: Icons.directions_walk_rounded, text: '12 Brick Lane · 4 min walk'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.text, required this.dim});

  final String text;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final style = Typeface.mono.style(
      size: 56,
      weight: FontWeight.w700,
      color: dim ? _cream : _orange,
      letterSpacing: -2,
      height: 1.1,
    );
    return Row(
      children: [
        for (var i = 0; i < text.length; i++)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            transitionBuilder: (child, a) {
              final incoming = child.key == ValueKey('$i${text[i]}');
              return ClipRect(
                child: SlideTransition(
                  position: Tween(
                    begin: Offset(0, incoming ? -0.6 : 0.6),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
                  child: FadeTransition(opacity: a, child: child),
                ),
              );
            },
            child: Text(text[i], key: ValueKey('$i${text[i]}'), style: dim ? style.copyWith(fontSize: 40) : style),
          ),
      ],
    );
  }
}

class _PhasePill extends StatelessWidget {
  const _PhasePill({required this.phase});

  final OrderPhase phase;

  @override
  Widget build(BuildContext context) {
    final done = phase == OrderPhase.delivered;
    final color = done ? const Color(0xFF6FD08C) : _orange;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Text(
          OrderTimeline.label(phase),
          key: ValueKey(phase),
          style: Typeface.sans.style(size: 12, weight: FontWeight.w600, color: color),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.progress, required this.phase});

  final double progress;
  final OrderPhase phase;

  @override
  Widget build(BuildContext context) {
    const labels = ['Order in', 'Cooking', 'Ready'];
    const bounds = [0.0, 0.25, 0.867, 1.0];
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: _cream.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: interval(progress, bounds[i], bounds[i + 1]),
                    child: Container(
                      decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
              if (i < 2) const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Text(
                  labels[i],
                  textAlign: i == 0 ? TextAlign.left : (i == 1 ? TextAlign.center : TextAlign.right),
                  style: Typeface.sans.style(
                    size: 11,
                    color: progress >= bounds[i] ? _cream.withValues(alpha: 0.85) : _muted.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LiveActivityCard extends StatelessWidget {
  const _LiveActivityCard({required this.availability, required this.active, required this.onToggle});

  final LiveActivityAvailability? availability;
  final bool active;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final a = availability;
    final canStart = a == LiveActivityAvailability.available;
    final (title, body) = switch (a) {
      null => ('Live Activity', 'Checking ActivityKit support…'),
      LiveActivityAvailability.available when active => (
        'Live on your Dynamic Island',
        'Swipe home — the countdown continues in the system Dynamic Island and on the Lock Screen.',
      ),
      LiveActivityAvailability.available => (
        'Show on Dynamic Island',
        'Starts a real Live Activity using ActivityKit. It keeps counting when you leave the app.',
      ),
      LiveActivityAvailability.disabled => (
        'Live Activities unavailable',
        'Needs iOS 16.2 or later with Live Activities allowed in Settings. The preview below is shown instead.',
      ),
      LiveActivityAvailability.unsupportedPlatform => (
        'Dynamic Island is iOS-only',
        'On this platform the order is tracked in-app; the preview below illustrates the iOS presentation.',
      ),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: (active ? _orange : _cream).withValues(alpha: active ? 0.4 : 0.06)),
      ),
      child: Row(
        children: [
          Icon(active ? Icons.sensors_rounded : Icons.phone_iphone_rounded, color: active ? _orange : _muted, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Typeface.sans.style(size: 14, weight: FontWeight.w600, color: _cream),
                ),
                const SizedBox(height: 2),
                Text(body, style: Typeface.sans.style(size: 11.5, color: _muted, height: 1.3)),
              ],
            ),
          ),
          if (canStart) ...[
            const SizedBox(width: 8),
            GestureDetector(
              key: const ValueKey('live-activity-toggle'),
              onTap: onToggle,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: active ? _cream.withValues(alpha: 0.1) : _orange,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  active ? 'Stop' : 'Start',
                  style: Typeface.sans.style(
                    size: 13,
                    weight: FontWeight.w700,
                    color: active ? _cream : const Color(0xFF1C140F),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Illustration of the island presentations, drawn inside a mock status
/// strip so it can never be mistaken for the real system UI.
class _IslandPreview extends StatelessWidget {
  const _IslandPreview({required this.t, required this.remaining, required this.progress, required this.phase});

  final double t;
  final Duration remaining;
  final double progress;
  final OrderPhase phase;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final maxW = c.maxWidth - 16;
        final w = lerp(150, maxW, t);
        final h = lerp(40, 154, t);
        final radius = lerp(20, 40, clamp01(t));
        final compactOpacity = 1 - smoothstep(0, 0.35, t);
        final expandedOpacity = smoothstep(0.55, 1, t);
        final done = phase == OrderPhase.delivered;
        final time = done ? 'Ready' : OrderTimeline.format(remaining);
        return Container(
          height: 172,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3B2E5E), Color(0xFF1C2B4F), Color(0xFF2C1F33)],
            ),
          ),
          padding: const EdgeInsets.only(top: 9),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              // Names the presentation being drawn, so the frame always
              // reads as a preview rather than the system feature.
              Positioned(
                left: 14,
                right: 14,
                bottom: 10,
                child: Opacity(
                  opacity: 1 - smoothstep(0.3, 0.8, t),
                  child: Row(
                    children: [
                      Text('COMPACT', style: eyebrow(Colors.white.withValues(alpha: 0.55), size: 9)),
                      const Spacer(),
                      Text('Tap to expand', style: Typeface.sans.style(size: 11, color: Colors.white38)),
                    ],
                  ),
                ),
              ),
              Container(
                width: math.max(0, w),
                height: math.max(0, h),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(radius),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4 * t),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    if (compactOpacity > 0)
                      Opacity(
                        opacity: compactOpacity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          child: Row(
                            children: [
                              const SizedBox(width: 24, height: 24, child: CustomPaint(painter: RamenBowlPainter())),
                              const Spacer(),
                              Text(
                                time,
                                style: Typeface.mono.style(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: done ? const Color(0xFF6FD08C) : _orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (expandedOpacity > 0)
                      Positioned(
                        // Content is laid out at full expanded size and revealed
                        // by the growing, clipping island.
                        left: (w - maxW) / 2,
                        top: 0,
                        width: maxW,
                        height: 154,
                        child: Opacity(
                          opacity: expandedOpacity,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: CustomPaint(painter: RamenBowlPainter()),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Umami Street',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Typeface.sans.style(size: 12, color: Colors.white54),
                                          ),
                                          Text(
                                            OrderTimeline.label(phase),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Typeface.sans.style(
                                              size: 16,
                                              weight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      time,
                                      style: Typeface.mono.style(
                                        size: 26,
                                        weight: FontWeight.w700,
                                        color: done ? const Color(0xFF6FD08C) : _orange,
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                LayoutBuilder(
                                  builder: (context, cc) => Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: Colors.white12,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      Container(
                                        height: 5,
                                        width: cc.maxWidth * progress,
                                        decoration: BoxDecoration(
                                          color: _orange,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      Positioned(
                                        left: (cc.maxWidth - 20) * progress,
                                        top: -8,
                                        child: const Icon(Icons.ramen_dining_rounded, color: Colors.white, size: 20),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Counter 3 · code A27',
                                  style: Typeface.sans.style(size: 12, color: Colors.white60),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: _muted, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Typeface.sans.style(size: 13, color: _cream)),
          ),
        ],
      ),
    );
  }
}
