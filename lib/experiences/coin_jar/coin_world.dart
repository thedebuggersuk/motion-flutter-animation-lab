import 'dart:math' as math;

import '../../core/motion_math.dart';

/// A coin body. Positions are in *physics space* (see [CoinWorld]).
class Coin {
  Coin({
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    this.flipVelocity = 0,
    required this.tilt,
    required this.shade,
  });

  double x;
  double y;
  double vx;
  double vy;

  /// Rotation about the coin's horizontal axis (tumbling while it falls).
  double flip = 0;
  double flipVelocity;

  /// In-plane resting tilt, radians.
  double tilt;

  /// Per-coin tint variation 0..1.
  final double shade;

  /// 0 while falling freely, 1 once at rest in the pile.
  double settled = 0;

  /// True once the coin has crossed below the rim into the jar.
  bool inside = false;

  /// True after the first contact with glass or another coin.
  bool landed = false;

  double get speed => math.sqrt(vx * vx + vy * vy);
}

/// An impact reported to the UI for haptics and sound-free feedback.
class CoinImpact {
  const CoinImpact(this.strength, this.isNewCoin);
  final double strength;
  final bool isNewCoin;
}

/// Deterministic 2D rigid-disc simulation of coins in a glass jar.
///
/// Coins in a jar are flat discs seen from slightly above, so on screen they
/// are ellipses. Rather than simulate ellipses, the world runs in a
/// vertically stretched *physics space* where each coin is a circle:
/// `screenY = physicsY * verticalScale`. Circle-circle contacts there are
/// exactly ellipse-ellipse contacts on screen.
class CoinWorld {
  CoinWorld({
    required this.left,
    required this.right,
    required this.bottom,
    required this.rim,
    required this.radius,
    this.verticalScale = 0.5,
    this.gravity = 5600,
    this.restitution = 0.32,
    this.cornerRadius = 40,
  });

  /// Interior walls in physics space.
  final double left;
  final double right;
  final double bottom;
  final double rim;

  /// Collider radius in physics space.
  final double radius;
  final double verticalScale;
  final double gravity;
  final double restitution;
  final double cornerRadius;

  final List<Coin> coins = [];
  final List<CoinImpact> impacts = [];

  /// The coin dropped most recently by the user, if still moving.
  Coin? active;

  static const double lipRadius = 3;

  bool get isSettled => coins.every((c) => c.settled > 0.99 || !c.inside && c.y > bottom * 4);

  /// Fills the jar with [count] coins and runs the simulation until they
  /// come to rest. Fully deterministic for a given [seed].
  void prefill(int count, {int seed = 7}) {
    final rng = Seeded(seed);
    for (var i = 0; i < count; i++) {
      final c = Coin(
        x: rng.range(left + radius, right - radius),
        y: rim - 40 - i * radius * 1.1,
        tilt: rng.range(-0.28, 0.28),
        shade: rng.next(),
      )..inside = true;
      coins.add(c);
    }
    for (var i = 0; i < 60 * 8; i++) {
      step(1 / 60);
    }
    for (final c in coins) {
      c
        ..vx = 0
        ..vy = 0
        ..settled = 1
        ..landed = true
        ..flipVelocity = 0;
    }
    impacts.clear();
  }

  /// Launches a coin from [x], [y] on a ballistic arc that reaches the jar
  /// mouth after [flightTime] seconds.
  Coin drop({
    required double x,
    required double y,
    required double targetX,
    double flightTime = 0.62,
    required int seed,
  }) {
    final rng = Seeded(seed);
    final ty = rim - radius * 0.4;
    final vx = (targetX - x) / flightTime;
    final vy = (ty - y - 0.5 * gravity * flightTime * flightTime) / flightTime;
    final c = Coin(
      x: x,
      y: y,
      vx: vx,
      vy: vy,
      flipVelocity: rng.range(13, 17),
      tilt: rng.range(-0.25, 0.25),
      shade: rng.next(),
    );
    coins.add(c);
    active = c;
    return c;
  }

  void step(double dt) {
    const substeps = 6;
    final h = math.min(dt, 1 / 30) / substeps;
    for (var s = 0; s < substeps; s++) {
      _integrate(h);
      for (var i = 0; i < 3; i++) {
        _solve(i == 0);
      }
    }
    _updateSleep(dt);
  }

  void _integrate(double h) {
    final drag = math.exp(-0.25 * h);
    for (final c in coins) {
      if (c.settled >= 1) continue;
      c.vy += gravity * h;
      c.vx *= drag;
      c.vy *= drag;
      c.x += c.vx * h;
      c.y += c.vy * h;
      c.flip += c.flipVelocity * h;
      if (!c.inside && c.y > rim && c.x > left && c.x < right) c.inside = true;
    }
  }

  void _solve(bool record) {
    final r2 = radius * 2;
    for (var i = 0; i < coins.length; i++) {
      final a = coins[i];
      for (var j = i + 1; j < coins.length; j++) {
        final b = coins[j];
        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final d2 = dx * dx + dy * dy;
        if (d2 >= r2 * r2 || d2 < 1e-9) continue;
        final d = math.sqrt(d2);
        final nx = dx / d;
        final ny = dy / d;
        final overlap = r2 - d;
        // Resting coins are much "heavier" so the pile is not shoved about.
        final wa = a.settled >= 1 ? 0.1 : 1.0;
        final wb = b.settled >= 1 ? 0.1 : 1.0;
        final wsum = wa + wb;
        a.x -= nx * overlap * wa / wsum;
        a.y -= ny * overlap * wa / wsum;
        b.x += nx * overlap * wb / wsum;
        b.y += ny * overlap * wb / wsum;
        final rvx = b.vx - a.vx;
        final rvy = b.vy - a.vy;
        final vn = rvx * nx + rvy * ny;
        if (vn < 0) {
          final imp = -(1 + restitution) * vn / wsum;
          a.vx -= nx * imp * wa;
          a.vy -= ny * imp * wa;
          b.vx += nx * imp * wb;
          b.vy += ny * imp * wb;
          // Coulomb-ish friction on the tangential component.
          final tx = -ny;
          final ty = nx;
          final vt = rvx * tx + rvy * ty;
          final f = vt * 0.12;
          a.vx += tx * f * wa;
          a.vy += ty * f * wa;
          b.vx -= tx * f * wb;
          b.vy -= ty * f * wb;
          _touch(a, -vn, record);
          _touch(b, -vn, record);
          if (b.settled >= 1 && -vn > 220) b.settled = 0.9;
          if (a.settled >= 1 && -vn > 220) a.settled = 0.9;
        }
      }
      if (a.inside) _walls(a, record);
      _lips(a, record);
    }
  }

  void _walls(Coin c, bool record) {
    final r = radius;
    if (c.x - r < left) {
      c.x = left + r;
      if (c.vx < 0) {
        _touch(c, -c.vx, record);
        c.vx = -c.vx * restitution;
      }
    } else if (c.x + r > right) {
      c.x = right - r;
      if (c.vx > 0) {
        _touch(c, c.vx, record);
        c.vx = -c.vx * restitution;
      }
    }
    // Rounded inner corners.
    final cr = cornerRadius;
    for (final cx in [left + cr, right - cr]) {
      final inCornerZone = cx < (left + right) / 2 ? c.x < cx : c.x > cx;
      if (inCornerZone && c.y > bottom - cr) {
        final dx = c.x - cx;
        final dy = c.y - (bottom - cr);
        final d = math.sqrt(dx * dx + dy * dy);
        final maxD = cr - r;
        if (d > maxD && d > 1e-6) {
          final nx = dx / d;
          final ny = dy / d;
          c.x = cx + nx * maxD;
          c.y = bottom - cr + ny * maxD;
          final vn = c.vx * nx + c.vy * ny;
          if (vn > 0) {
            _touch(c, vn, record);
            c.vx -= (1 + restitution) * vn * nx;
            c.vy -= (1 + restitution) * vn * ny;
          }
        }
      }
    }
    if (c.y + r > bottom) {
      c.y = bottom - r;
      if (c.vy > 0) {
        _touch(c, c.vy, record);
        c.vy = -c.vy * restitution;
        c.vx *= 0.82;
      }
    }
  }

  /// The glass lip at either side of the mouth: a coin can clip the rim
  /// and bounce in (or ride over it).
  void _lips(Coin c, bool record) {
    for (final lx in [left - 2, right + 2]) {
      final dx = c.x - lx;
      final dy = c.y - rim;
      final minD = radius + lipRadius;
      final d2 = dx * dx + dy * dy;
      if (d2 < minD * minD && d2 > 1e-9) {
        final d = math.sqrt(d2);
        final nx = dx / d;
        final ny = dy / d;
        c.x = lx + nx * minD;
        c.y = rim + ny * minD;
        final vn = c.vx * nx + c.vy * ny;
        if (vn < 0) {
          _touch(c, -vn, record);
          c.vx -= (1 + 0.45) * vn * nx;
          c.vy -= (1 + 0.45) * vn * ny;
        }
      }
    }
  }

  void _touch(Coin c, double strength, bool record) {
    if (!c.landed) c.landed = true;
    // Contact bleeds off the tumble so the coin lies flat.
    c.flipVelocity *= 0.55;
    if (record && strength > 160 && c.settled < 1) {
      impacts.add(CoinImpact(strength, identical(c, active)));
    }
  }

  void _updateSleep(double dt) {
    for (final c in coins) {
      if (c.settled >= 1) continue;
      if (c.landed && c.speed < 45) {
        c.settled = math.min(1, c.settled + dt * 2.2);
        final damp = math.exp(-dt * 10);
        c.vx *= damp;
        c.vy *= damp;
        c.flipVelocity *= damp;
        if (c.settled >= 1) {
          c
            ..vx = 0
            ..vy = 0
            ..flipVelocity = 0;
          if (identical(c, active)) active = null;
        }
      } else if (c.speed > 120) {
        c.settled = math.max(0, c.settled - dt * 4);
      }
    }
  }

  /// Visual squash of a coin's face: 1 = face-on, ~0 = edge-on.
  static double faceRatio(Coin c, {double resting = 0.42}) {
    final tumbling = math.cos(c.flip).abs();
    final settled = smoothstep(0, 1, c.settled);
    return lerp(0.12 + tumbling * 0.88, resting, settled);
  }
}
