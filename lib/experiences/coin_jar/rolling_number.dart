import 'package:flutter/widgets.dart';

import '../../core/motion_math.dart';

/// A mechanical odometer: when the value changes each digit wheel rolls
/// continuously, and higher wheels only turn while the lower wheel carries
/// over from 9 to 0, exactly like a physical counter.
class RollingNumber extends StatelessWidget {
  const RollingNumber({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.duration = const Duration(milliseconds: 900),
  });

  final int value;
  final TextStyle style;
  final String prefix;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        final digits = value.toString().length;
        final children = <Widget>[if (prefix.isNotEmpty) Text(prefix, style: style)];
        for (var i = digits - 1; i >= 0; i--) {
          children.add(_Wheel(position: odometerPosition(v, i), style: style));
          if (i > 0 && i % 3 == 0) children.add(Text(',', style: style));
        }
        return Semantics(
          label: '$prefix$value',
          child: ExcludeSemantics(
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        );
      },
    );
  }
}

/// Continuous wheel position (0..10) for digit [place] of value [v].
double odometerPosition(double v, int place) {
  var p = 1.0;
  for (var i = 0; i < place; i++) {
    p *= 10;
  }
  final whole = (v / p).floor();
  final digit = whole % 10;
  if (place == 0) return v % 10;
  // Carry only during the final unit of the lower wheel.
  final lower = v % p;
  final carry = smoothstep(p - 1, p, lower);
  return (digit + carry) % 10;
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.position, required this.style});

  final double position;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final d = position.floor() % 10;
    final f = position - position.floor();
    final h = (style.fontSize ?? 14) * 1.2;
    return ClipRect(
      child: SizedBox(
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Opacity(opacity: 0, child: Text('0', style: style)),
            Positioned(
              left: 0,
              right: 0,
              top: -f * h,
              child: Text('$d', style: style, textAlign: TextAlign.center),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: (1 - f) * h,
              child: Text('${(d + 1) % 10}', style: style, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}
