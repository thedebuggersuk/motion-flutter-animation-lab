import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'haptics.dart';

/// Metadata describing one MOTION experience.
class ExperienceInfo {
  const ExperienceInfo({
    required this.number,
    required this.id,
    required this.title,
    required this.product,
    required this.technique,
    required this.summary,
    required this.background,
    required this.foreground,
    required this.accent,
    required this.builder,
  });

  final int number;
  final String id;
  final String title;
  final String product;

  /// The core technique, shown as a short tag on the gallery card.
  final String technique;
  final String summary;
  final Color background;
  final Color foreground;
  final Color accent;
  final WidgetBuilder builder;

  String get heroTag => 'motion-surface-$id';
  String get numberLabel => number.toString().padLeft(2, '0');
}

/// Hero shuttle that morphs a rounded gallery card into a full-bleed page.
HeroFlightShuttleBuilder surfaceFlightBuilder(Color color) {
  return (context, animation, direction, fromContext, toContext) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final radius = lerpDouble(28, 0, Curves.easeOut.transform(animation.value))!;
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: ColoredBox(color: color),
        );
      },
    );
  };
}

RectTween linearRectTween(Rect? begin, Rect? end) => RectTween(begin: begin, end: end);

/// The common frame around every experience: the shared-element surface,
/// the content fade, the back and replay controls and the status bar style.
class ExperienceShell extends StatelessWidget {
  const ExperienceShell({
    super.key,
    required this.info,
    required this.child,
    required this.onReplay,
    this.darkContent = true,
    this.surfaceColor,
  });

  final ExperienceInfo info;
  final Widget child;
  final VoidCallback onReplay;

  /// True when the page behind the controls is dark.
  final bool darkContent;
  final Color? surfaceColor;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final animation = route?.animation ?? kAlwaysCompleteAnimation;
    final contentFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.45, 1, curve: Curves.easeOut),
      reverseCurve: const Interval(0.55, 1, curve: Curves.easeIn),
    );
    final top = MediaQuery.paddingOf(context).top;
    final color = surfaceColor ?? info.background;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkContent ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: info.heroTag,
              createRectTween: linearRectTween,
              flightShuttleBuilder: surfaceFlightBuilder(info.background),
              child: AnimatedContainer(duration: const Duration(milliseconds: 400), color: color),
            ),
            FadeTransition(opacity: contentFade, child: child),
            Positioned(
              top: top + 6,
              left: 14,
              child: FadeTransition(
                opacity: contentFade,
                child: Row(
                  children: [
                    ShellButton(
                      key: const ValueKey('shell-back'),
                      icon: Icons.arrow_back_ios_new_rounded,
                      semanticLabel: 'Back to gallery',
                      dark: darkContent,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 8),
                    ShellButton(
                      key: const ValueKey('shell-replay'),
                      icon: Icons.replay_rounded,
                      semanticLabel: 'Replay ${info.title}',
                      dark: darkContent,
                      onTap: () {
                        Haptics.light();
                        onReplay();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Frosted circular control used for back and replay.
class ShellButton extends StatefulWidget {
  const ShellButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.dark,
    required this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool dark;
  final String semanticLabel;

  @override
  State<ShellButton> createState() => _ShellButtonState();
}

class _ShellButtonState extends State<ShellButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.dark ? Colors.white : const Color(0xFF15140F);
    final bg = widget.dark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06);
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.88 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: fg.withValues(alpha: 0.08), width: 0.8),
            ),
            child: Icon(widget.icon, size: 17, color: fg.withValues(alpha: 0.86)),
          ),
        ),
      ),
    );
  }
}

/// Space reserved at the top of every experience for the shell controls.
double shellTopInset(BuildContext context) => MediaQuery.paddingOf(context).top + 52;
