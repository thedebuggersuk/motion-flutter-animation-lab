import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'order_timeline.dart';

enum LiveActivityAvailability {
  /// iOS with ActivityKit and Live Activities enabled.
  available,

  /// iOS, but the OS version, device or user settings prevent it.
  disabled,

  /// Not iOS (Android, tests): only the in-app preview is offered.
  unsupportedPlatform,
}

/// Dart side of the native ActivityKit integration (see
/// `ios/Runner/LiveActivityChannel.swift` and the `OrderActivity` widget
/// extension). Every call degrades gracefully when the native side is
/// missing.
class LiveActivityBridge {
  LiveActivityBridge({MethodChannel? channel}) : _channel = channel ?? const MethodChannel('motion/live_activity');

  final MethodChannel _channel;

  Future<LiveActivityAvailability> availability() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return LiveActivityAvailability.unsupportedPlatform;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('isSupported');
      return ok == true ? LiveActivityAvailability.available : LiveActivityAvailability.disabled;
    } on MissingPluginException {
      return LiveActivityAvailability.unsupportedPlatform;
    } on PlatformException {
      return LiveActivityAvailability.disabled;
    }
  }

  Future<bool> start({
    required String dish,
    required DateTime startedAt,
    required DateTime endsAt,
    required OrderPhase phase,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('start', {
        'dish': dish,
        'startEpochMs': startedAt.millisecondsSinceEpoch,
        'endEpochMs': endsAt.millisecondsSinceEpoch,
        'phase': OrderTimeline.wireName(phase),
      });
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> update(OrderPhase phase) async {
    try {
      await _channel.invokeMethod<void>('update', {'phase': OrderTimeline.wireName(phase)});
    } on MissingPluginException {
      // No native side.
    } on PlatformException {
      // Activity may have been dismissed by the user.
    }
  }

  Future<void> end() async {
    try {
      await _channel.invokeMethod<void>('end');
    } on MissingPluginException {
      // No native side.
    } on PlatformException {
      // Nothing to end.
    }
  }
}
