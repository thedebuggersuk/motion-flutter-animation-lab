import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/experience_shell.dart';
import '../core/haptics.dart';
import '../core/motion_math.dart';
import '../core/typefaces.dart';
import 'experiences.dart';
import 'preview_painters.dart';

const _ink = Color(0xFFF3F0EA);
const _bg = Color(0xFF0A0A0B);

/// The MOTION gallery: a calm, typographic index of ten experiences with
/// live miniature previews. Tapping a card expands its surface into the
/// experience through a shared-element (Hero) transition.
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> with TickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 7))
    ..repeat();

  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..forward();

  @override
  void dispose() {
    _clock.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _open(ExperienceInfo info) async {
    Haptics.light();
    _clock.stop();
    await Navigator.of(context).push(experienceRoute(info));
    if (mounted) _clock.repeat();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final columns = width > 700 ? 3 : 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(22, pad.top + 28, 22, 26),
              sliver: SliverToBoxAdapter(child: _Header(intro: _intro)),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.74,
                ),
                delegate: SliverChildBuilderDelegate((context, i) {
                  final info = experiences[i];
                  return _Stagger(
                    intro: _intro,
                    index: i,
                    child: _ExperienceCard(info: info, clock: _clock, onTap: () => _open(info)),
                  );
                }, childCount: experiences.length),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 34, 22, pad.bottom + 30),
              sliver: const SliverToBoxAdapter(child: _Footer()),
            ),
          ],
        ),
      ),
    );
  }
}

PageRoute<void> experienceRoute(ExperienceInfo info) {
  return PageRouteBuilder<void>(
    settings: RouteSettings(name: '/${info.id}'),
    transitionDuration: const Duration(milliseconds: 620),
    reverseTransitionDuration: const Duration(milliseconds: 480),
    pageBuilder: (context, animation, secondary) => info.builder(context),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.intro});

  final Animation<double> intro;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      builder: (context, _) {
        final a = easeOutCubic(interval(intro.value, 0, 0.5));
        final b = easeOutCubic(interval(intro.value, 0.15, 0.65));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: b,
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Color(0xFFFF5A36), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'FLUTTER ANIMATION LAB',
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: eyebrow(_ink.withValues(alpha: 0.6)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ClipRect(
              child: Transform.translate(
                offset: Offset(0, (1 - a) * 70),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'MOTION',
                    style: Typeface.display.style(size: 76, color: _ink, letterSpacing: 2, height: 0.95),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Opacity(
              opacity: b,
              child: Text(
                'Ten studies in physical interface motion —\n'
                'springs, paper, glass, metal and light.',
                style: Typeface.sans.style(size: 15, color: _ink.withValues(alpha: 0.62), height: 1.45),
              ),
            ),
            const SizedBox(height: 22),
            Opacity(opacity: easeOutCubic(interval(intro.value, 0.3, 0.8)), child: const _Stats()),
          ],
        );
      },
    );
  }
}

/// A hairline-ruled row of plain facts about the project.
class _Stats extends StatelessWidget {
  const _Stats();

  @override
  Widget build(BuildContext context) {
    Widget cell(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Typeface.sans.style(size: 17, weight: FontWeight.w600, color: _ink, letterSpacing: -0.3),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Typeface.sans.style(size: 11.5, color: _ink.withValues(alpha: 0.45)),
          ),
        ],
      ),
    );
    final rule = Container(height: 0.6, color: Colors.white.withValues(alpha: 0.1));
    return Column(
      children: [
        rule,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [cell('10', 'Interactions'), cell('0', 'Packages'), cell('MIT', 'Licence')]),
        ),
        rule,
      ],
    );
  }
}

class _Stagger extends StatelessWidget {
  const _Stagger({required this.intro, required this.index, required this.child});

  final Animation<double> intro;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      child: child,
      builder: (context, child) {
        final start = 0.25 + index * 0.05;
        final v = easeOutCubic(interval(intro.value, start, math.min(1, start + 0.4)));
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, (1 - v) * 40), child: child),
        );
      },
    );
  }
}

class _ExperienceCard extends StatefulWidget {
  const _ExperienceCard({required this.info, required this.clock, required this.onTap});

  final ExperienceInfo info;
  final Animation<double> clock;
  final VoidCallback onTap;

  @override
  State<_ExperienceCard> createState() => _ExperienceCardState();
}

class _ExperienceCardState extends State<_ExperienceCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final fg = info.foreground;
    return Semantics(
      button: true,
      label: '${info.numberLabel} ${info.title}. ${info.summary}',
      child: GestureDetector(
        key: ValueKey('card-${info.id}'),
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.965 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: info.heroTag,
                createRectTween: linearRectTween,
                flightShuttleBuilder: surfaceFlightBuilder(info.background),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: info.background, borderRadius: BorderRadius.circular(28)),
                ),
              ),
              // A faint top-lit sheen and hairline edge give each card a
              // physical surface without competing with the preview.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.05),
                      Colors.white.withValues(alpha: 0),
                      Colors.black.withValues(alpha: 0.05),
                    ],
                    stops: const [0, 0.4, 1],
                  ),
                ),
              ),
              // Keep each live miniature inside its own card.
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            info.numberLabel,
                            style: Typeface.mono.style(size: 11, color: fg.withValues(alpha: 0.55)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: info.accent, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    info.technique.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: Typeface.mono.style(
                                      size: 9.5,
                                      color: fg.withValues(alpha: 0.5),
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: PreviewPainter(info.number, widget.clock), size: Size.infinite),
                        ),
                      ),
                      Text(
                        info.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Typeface.sans.style(size: 16, weight: FontWeight.w600, color: fg, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        info.product,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Typeface.sans.style(size: 12, color: fg.withValues(alpha: 0.55)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final muted = _ink.withValues(alpha: 0.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 0.6, color: Colors.white.withValues(alpha: 0.1)),
        const SizedBox(height: 18),
        Text('Open source · MIT licence', style: Typeface.sans.style(size: 12.5, color: muted)),
        const SizedBox(height: 4),
        Text(
          'Engineered by The Debuggers LTD',
          style: Typeface.sans.style(size: 12.5, color: _ink.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}
