import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Haptic vocabulary named after the UIKit feedback generators that back it.
enum KazumiHaptic { selection, light, medium, heavy, success, warning, error }

/// Small haptics bridge that speaks UIKit's vocabulary.
///
/// On iOS the call is forwarded to a native channel that drives
/// `UISelectionFeedbackGenerator` / `UIImpactFeedbackGenerator` /
/// `UINotificationFeedbackGenerator`, so commit, success and error can sound
/// like a native app (`success`, `warning`, `error` have no Flutter
/// equivalent). Everything else falls back to [HapticFeedback].
///
/// Apple's *Designing Audio-Haptic Experiences*: fire on the event that
/// caused it, on the same frame as the visual change, and only where it earns
/// its place — meaningful moments such as commit, success or snap.
abstract final class KazumiHaptics {
  static const MethodChannel _channel = MethodChannel(
    'com.predidit.kazumi/haptics',
  );

  static bool get _supported =>
      !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  static bool _prepared = false;

  /// Warms the native Taptic Engine generators so the first haptic does not
  /// wait for them to spin up. Call once at app launch; [play] also calls it
  /// as a safety net. Subsequent calls are no-ops.
  static Future<void> prepare() async {
    if (!_supported || !Platform.isIOS || _prepared) return;
    _prepared = true;
    try {
      await _channel.invokeMethod<void>('prepare');
    } on MissingPluginException {
      // No native handler (unit tests, flutter_test host) — ignore.
    } catch (_) {
      // Haptics must never break an interaction.
    }
  }

  static Future<void> play(KazumiHaptic haptic) async {
    if (!_supported) return;

    if (Platform.isIOS) {
      // Only warm up on the very first call; once prepared, skip the await so
      // the hot path stays synchronous up to the channel invoke.
      if (!_prepared) await prepare();
      try {
        await _channel.invokeMethod<void>('play', haptic.name);
        return;
      } on MissingPluginException {
        // No native handler (unit tests, flutter_test host) — fall through.
      } catch (_) {
        return;
      }
    }

    switch (haptic) {
      case KazumiHaptic.selection:
        await HapticFeedback.selectionClick();
      case KazumiHaptic.light:
        await HapticFeedback.lightImpact();
      case KazumiHaptic.medium:
      case KazumiHaptic.success:
        await HapticFeedback.mediumImpact();
      case KazumiHaptic.heavy:
      case KazumiHaptic.warning:
      case KazumiHaptic.error:
        await HapticFeedback.heavyImpact();
    }
  }
}
