import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/experience_shell.dart';
import '../../core/haptics.dart';
import '../../core/typefaces.dart';
import 'voice_script.dart';

const _violet = Color(0xFF8C6BFF);

/// 07 — Voice Orb.
///
/// A fluid orb rendered by a custom GLSL fragment shader. Amplitude from a
/// deterministic local conversation drives its size, surface distortion,
/// internal flow speed and glow; the listening, processing and speaking
/// states blend smoothly into one another.
class VoiceOrbPage extends StatefulWidget {
  const VoiceOrbPage({super.key, required this.info});

  final ExperienceInfo info;

  @override
  State<VoiceOrbPage> createState() => _VoiceOrbPageState();
}

class _VoiceOrbPageState extends State<VoiceOrbPage> with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram>? _program;

  final VoiceScript _script = VoiceScript();
  late final Ticker _ticker;
  ui.FragmentShader? _shader;
  bool _shaderFailed = false;

  Duration _last = Duration.zero;
  double _time = 0;
  double? _scriptStart;
  double _amp = 0;
  double _processing = 0;
  double _speaking = 0;
  final List<double> _history = List<double>.filled(36, 0, growable: true);
  int _historyTick = 0;
  VoiceState _lastState = VoiceState.idle;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _program ??= ui.FragmentProgram.fromAsset('shaders/voice_orb.frag');
    _program!
        .then((p) {
          if (mounted) setState(() => _shader = p.fragmentShader());
        })
        .catchError((Object _) {
          if (mounted) setState(() => _shaderFailed = true);
        });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  double get _scriptTime => _scriptStart == null ? -1 : _time - _scriptStart!;

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _time += dt;
    final st = _scriptTime;
    final state = _script.stateAt(st);
    if (state != _lastState) {
      _lastState = state;
      if (state != VoiceState.idle) Haptics.tick();
      if (state == VoiceState.idle) _scriptStart = null;
    }
    final target = _script.amplitudeAt(st);
    // A gentle idle breath keeps the orb alive between turns.
    _amp = smoothAmplitude(_amp, state == VoiceState.idle ? 0.03 : target, dt);
    _processing += ((state == VoiceState.processing ? 1 : 0) - _processing) * (1 - math.exp(-dt * 4));
    _speaking += ((state == VoiceState.speaking ? 1 : 0) - _speaking) * (1 - math.exp(-dt * 4));
    if (++_historyTick % 3 == 0) {
      _history
        ..removeAt(0)
        ..add(_amp);
    }
    setState(() {});
  }

  void _talk() {
    if (_scriptStart != null && _script.stateAt(_scriptTime) != VoiceState.idle) return;
    Haptics.medium();
    setState(() => _scriptStart = _time);
  }

  void _replay() {
    setState(() {
      _scriptStart = _time;
      _lastState = VoiceState.idle;
    });
  }

  String get _label => switch (_script.stateAt(_scriptTime)) {
    VoiceState.idle => 'Ask about your weekend',
    VoiceState.listening => 'Listening…',
    VoiceState.processing => 'Thinking…',
    VoiceState.speaking => 'Answering',
  };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = shellTopInset(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final orbSize = math.min(size.width * 0.92, size.height * 0.46);
    final st = _scriptTime;
    final state = _script.stateAt(st);

    return ExperienceShell(
      info: widget.info,
      onReplay: _replay,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.1,
            colors: [Color(0xFF16112E), Color(0xFF07060D)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, top, 24, bottom + 20),
          child: Column(
            children: [
              Text('MURMUR', style: eyebrow(Colors.white70, size: 11, spacing: 5)),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final side = math.min(orbSize, c.maxHeight);
                    return Center(
                      child: Semantics(
                        button: true,
                        label: 'Voice assistant. $_label',
                        child: GestureDetector(
                          key: const ValueKey('orb'),
                          onTap: _talk,
                          child: SizedBox(
                            width: side,
                            height: side,
                            child: CustomPaint(
                              painter: _shader != null && !_shaderFailed
                                  ? _OrbShaderPainter(
                                      shader: _shader!,
                                      time: _time,
                                      amp: _amp,
                                      processing: _processing,
                                      speaking: _speaking,
                                    )
                                  : _OrbFallbackPainter(time: _time, amp: _amp),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  _label,
                  key: ValueKey(_label),
                  style: Typeface.sans.style(size: 14, color: Colors.white.withValues(alpha: 0.7), letterSpacing: 0.3),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 92,
                child: _Transcript(
                  user: VoiceScript.userText,
                  userReveal: state == VoiceState.idle && st < 0 ? 0 : _script.userReveal(st),
                  assistant: VoiceScript.assistantText,
                  assistantReveal: _script.assistantReveal(st),
                  visible: _scriptStart != null,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: CustomPaint(size: Size(size.width - 48, 44), painter: _WavePainter(_history, _speaking)),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                key: const ValueKey('orb-mic'),
                onTap: _talk,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state == VoiceState.listening ? _violet : Colors.white.withValues(alpha: 0.08),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: const Icon(Icons.mic_none_rounded, color: Colors.white, size: 26),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Transcript extends StatelessWidget {
  const _Transcript({
    required this.user,
    required this.userReveal,
    required this.assistant,
    required this.assistantReveal,
    required this.visible,
  });

  final String user;
  final double userReveal;
  final String assistant;
  final double assistantReveal;
  final bool visible;

  String _words(String s, double f) {
    final words = s.split(' ');
    final n = (words.length * f).ceil().clamp(0, words.length);
    return words.take(n).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final showAssistant = assistantReveal > 0;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 400),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        child: showAssistant
            ? Text(
                _words(assistant, assistantReveal),
                key: const ValueKey('a'),
                textAlign: TextAlign.center,
                style: Typeface.sans.style(size: 17, color: Colors.white, height: 1.4),
              )
            : Text(
                _words(user, userReveal),
                key: const ValueKey('u'),
                textAlign: TextAlign.center,
                style: Typeface.serif.style(
                  size: 19,
                  color: Colors.white.withValues(alpha: 0.6),
                  height: 1.35,
                  fontStyle: FontStyle.italic,
                ),
              ),
      ),
    );
  }
}

class _OrbShaderPainter extends CustomPainter {
  _OrbShaderPainter({
    required this.shader,
    required this.time,
    required this.amp,
    required this.processing,
    required this.speaking,
  });

  final ui.FragmentShader shader;
  final double time;
  final double amp;
  final double processing;
  final double speaking;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, amp)
      ..setFloat(4, processing)
      ..setFloat(5, speaking)
      ..setFloat(6, 0.29);
    // Concentric halo rings behind the orb.
    final c = size.center(Offset.zero);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 2; i++) {
      final r = size.width * (0.39 + i * 0.07) * (1 + amp * 0.08 * (i + 1));
      ring.color = _violet.withValues(alpha: 0.12 - i * 0.04 + amp * 0.1);
      canvas.drawCircle(c, r, ring);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_OrbShaderPainter old) => true;
}

/// Used only if the platform cannot load fragment programs.
class _OrbFallbackPainter extends CustomPainter {
  _OrbFallbackPainter({required this.time, required this.amp});

  final double time;
  final double amp;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.29 * (1 + amp * 0.1);
    canvas.drawCircle(
      c,
      r * 1.5,
      Paint()..shader = ui.Gradient.radial(c, r * 1.5, const [Color(0x667A4DFF), Color(0x007A4DFF)]),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.sweep(
          c,
          const [Color(0xFF2B3BFF), Color(0xFFB04DFF), Color(0xFFFF5FA8), Color(0xFF2BD6C8), Color(0xFF2B3BFF)],
          const [0, 0.25, 0.5, 0.75, 1],
          TileMode.clamp,
          time,
          time + math.pi * 2,
        ),
    );
  }

  @override
  bool shouldRepaint(_OrbFallbackPainter old) => true;
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.history, this.speaking);

  final List<double> history;
  final double speaking;

  @override
  void paint(Canvas canvas, Size size) {
    final n = history.length;
    final gap = size.width / n;
    final mid = size.height / 2;
    final color = Color.lerp(const Color(0xFF9F8BFF), const Color(0xFFFF7EB6), speaking)!;
    for (var i = 0; i < n; i++) {
      final fade = math.sin(i / (n - 1) * math.pi);
      final h = math.max(3.0, history[i] * size.height * 0.95 * fade);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(gap * (i + 0.5), mid), width: gap * 0.42, height: h),
          const Radius.circular(3),
        ),
        Paint()..color = color.withValues(alpha: 0.3 + 0.6 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
