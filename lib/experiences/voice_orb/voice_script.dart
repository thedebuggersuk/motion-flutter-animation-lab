import 'dart:math' as math;

import '../../core/motion_math.dart';

enum VoiceState { idle, listening, processing, speaking }

/// A deterministic conversation: timings, transcript and an amplitude
/// envelope synthesised from syllable "bumps". No microphone, no network,
/// no AI service — every run is identical, which makes the orb testable and
/// recordable.
class VoiceScript {
  VoiceScript()
    : _user = _syllables(seed: 11, duration: listenDuration, rate: 4.6, words: userText.split(' ').length),
      _assistant = _syllables(seed: 29, duration: speakDuration, rate: 5.2, words: assistantText.split(' ').length);

  static const double listenDuration = 3.4;
  static const double processDuration = 1.7;
  static const double speakDuration = 5.6;
  static const double total = listenDuration + processDuration + speakDuration;

  static const String userText = 'Where can I watch the sunrise this weekend?';
  static const String assistantText =
      'Try Calton Hill on Saturday. Sunrise is at 8:21, skies look clear, and the walk up takes ten minutes.';

  final List<_Syllable> _user;
  final List<_Syllable> _assistant;

  VoiceState stateAt(double t) {
    if (t < 0) return VoiceState.idle;
    if (t < listenDuration) return VoiceState.listening;
    if (t < listenDuration + processDuration) return VoiceState.processing;
    if (t < total) return VoiceState.speaking;
    return VoiceState.idle;
  }

  /// Raw amplitude 0..1 at script time [t].
  double amplitudeAt(double t) {
    switch (stateAt(t)) {
      case VoiceState.idle:
        return 0;
      case VoiceState.listening:
        return _envelope(_user, t, 0.9);
      case VoiceState.processing:
        final p = t - listenDuration;
        return 0.08 + 0.05 * math.sin(p * 9);
      case VoiceState.speaking:
        return _envelope(_assistant, t - listenDuration - processDuration, 0.8);
    }
  }

  /// Fraction of the transcript revealed so far, for word-by-word display.
  double userReveal(double t) => clamp01(t / (listenDuration * 0.92));

  double assistantReveal(double t) => clamp01((t - listenDuration - processDuration) / (speakDuration * 0.94));

  static double _envelope(List<_Syllable> syl, double t, double gain) {
    var v = 0.0;
    for (final s in syl) {
      final d = (t - s.time) / s.width;
      if (d.abs() > 3) continue;
      v += s.amp * math.exp(-d * d);
    }
    // Fine voice texture.
    v *= 0.85 + 0.15 * math.sin(t * 43) * math.sin(t * 17.3);
    return clamp01(v * gain);
  }

  static List<_Syllable> _syllables({
    required int seed,
    required double duration,
    required double rate,
    required int words,
  }) {
    final rng = Seeded(seed);
    final out = <_Syllable>[];
    var t = 0.18;
    var sinceWord = 0;
    final pauseEvery = math.max(3, words ~/ 3);
    while (t < duration - 0.25) {
      out.add(_Syllable(t, rng.range(0.045, 0.09), rng.range(0.45, 1.0)));
      t += 1 / rate * rng.range(0.7, 1.3);
      sinceWord++;
      if (sinceWord > pauseEvery && rng.next() < 0.35) {
        t += rng.range(0.16, 0.32); // phrase pause
        sinceWord = 0;
      }
    }
    return out;
  }
}

class _Syllable {
  const _Syllable(this.time, this.width, this.amp);
  final double time;
  final double width;
  final double amp;
}

/// Attack/release smoothing for amplitude, as a VU meter would apply.
double smoothAmplitude(double current, double target, double dt, {double attack = 18, double release = 5}) {
  final rate = target > current ? attack : release;
  return current + (target - current) * (1 - math.exp(-rate * dt));
}
