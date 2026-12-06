import 'dart:math' as math;
import 'dart:ui';

/// Shared numeric helpers. Pure functions only, so they are unit-testable.

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

double lerp(double a, double b, double t) => a + (b - a) * t;

/// Maps [v] from [a]..[b] onto 0..1 and clamps.
double interval(double v, double a, double b) => clamp01((v - a) / (b - a));

double smoothstep(double a, double b, double v) {
  final t = interval(v, a, b);
  return t * t * (3 - 2 * t);
}

double easeOutCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();

double easeInOutCubic(double t) => t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;

double easeOutBack(double t, [double s = 1.70158]) {
  final c = s + 1;
  return 1 + c * math.pow(t - 1, 3) + s * math.pow(t - 1, 2);
}

/// Wraps an angle to (-pi, pi].
double wrapAngle(double a) {
  var r = a % (2 * math.pi);
  if (r > math.pi) r -= 2 * math.pi;
  if (r <= -math.pi) r += 2 * math.pi;
  return r;
}

/// A damped harmonic oscillator response for a unit step, used for
/// "settle" motions where an AnimationController drives normalised time.
/// Returns displacement that starts at 0 and converges on 1.
double dampedStep(double t, {double zeta = 0.35, double omega = 14}) {
  if (t <= 0) return 0;
  final wd = omega * math.sqrt(1 - zeta * zeta);
  final e = math.exp(-zeta * omega * t);
  return 1 - e * (math.cos(wd * t) + (zeta * omega / wd) * math.sin(wd * t));
}

/// Damped sine used for sways and wobbles: starts at 0, decays to 0.
double dampedSine(double t, {double decay = 4, double freq = 12}) => math.exp(-decay * t) * math.sin(freq * t);

/// Deterministic pseudo-random generator (mulberry32). Used everywhere a
/// "random" visual is needed so that every run, test and recording matches.
class Seeded {
  Seeded(int seed) : _state = seed & 0xFFFFFFFF;
  int _state;

  double next() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= t + _imul(t ^ (t >> 7), t | 61);
    t &= 0xFFFFFFFF;
    return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0;
  }

  double range(double a, double b) => a + (b - a) * next();

  int nextInt(int max) => (next() * max).floor() % max;

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;
}

/// Cheap smooth 1D value noise in -1..1, deterministic.
double noise1(double x, [int seed = 0]) {
  final i = x.floor();
  final f = x - i;
  final u = f * f * (3 - 2 * f);
  return lerp(_hash(i, seed), _hash(i + 1, seed), u) * 2 - 1;
}

double _hash(int i, int seed) {
  var h = (i * 374761393 + seed * 668265263) & 0xFFFFFFFF;
  h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF;
  return (h ^ (h >> 16)) / 4294967296.0;
}

Offset offsetFromAngle(double angle, double radius) => Offset(math.cos(angle) * radius, math.sin(angle) * radius);
