import 'package:flutter/services.dart';

/// Thin semantic wrapper over [HapticFeedback].
///
/// Haptics are fire-and-forget: on platforms or simulators without a Taptic
/// Engine the calls are silently ignored by the engine.
abstract final class Haptics {
  /// A detent, tick or notch.
  static void tick() => HapticFeedback.selectionClick();

  /// A light physical contact (paper lands, coin touches glass).
  static void light() => HapticFeedback.lightImpact();

  /// A firm mechanical event (switch toggles, shutter fires).
  static void medium() => HapticFeedback.mediumImpact();

  /// A heavy mechanical event (bolts retract, stamp lands).
  static void heavy() => HapticFeedback.heavyImpact();

  /// Two-beat success pattern.
  static Future<void> success() async {
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await HapticFeedback.lightImpact();
  }

  /// Three-beat rejection pattern.
  static Future<void> error() async {
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 70));
    }
  }
}
