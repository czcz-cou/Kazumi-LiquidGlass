import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Tracks the one accessibility switch Flutter does not expose in
/// [MediaQuery]: iOS **Reduce Transparency**.
///
/// Reduced Motion and Bold Text come from `MediaQuery.disableAnimationsOf` and
/// `MediaQuery.boldTextOf`; only `UIAccessibility.isReduceTransparencyEnabled`
/// needs a native bridge. The iOS side registers the channel and observes
/// `UIAccessibility.reduceTransparencyStatusDidChangeNotification` on the main
/// thread (see `ios/Runner/AppDelegate.swift`), pushing updates so toggling the
/// setting applies immediately without restarting the app.
class SystemAccessibility extends ChangeNotifier {
  SystemAccessibility._();

  static final SystemAccessibility instance = SystemAccessibility._();

  static const MethodChannel _channel = MethodChannel(
    'com.predidit.kazumi/accessibility',
  );

  bool _reduceTransparency = false;

  bool get reduceTransparency => _reduceTransparency;

  bool _listening = false;

  /// Loads the initial value and registers the push handler. Safe to call on
  /// every platform; non-iOS hosts keep the default (off).
  Future<void> load() async {
    if (kIsWeb || !Platform.isIOS) return;
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler(_handleNativeCall);
    }
    try {
      final value = await _channel.invokeMethod<bool>(
        'isReduceTransparencyEnabled',
      );
      _set(value == true);
    } catch (_) {
      // Keep the default (off) when the native side is unavailable.
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'reduceTransparencyChanged') {
      _set(call.arguments == true);
    }
  }

  void _set(bool value) {
    if (value == _reduceTransparency) return;
    _reduceTransparency = value;
    notifyListeners();
  }

  @visibleForTesting
  void debugSetReduceTransparency(bool value) => _set(value);
}

/// Makes [SystemAccessibility.reduceTransparency] available to the widget
/// tree and rebuilds dependants when the native switch changes.
class SystemAccessibilityScope extends InheritedWidget {
  const SystemAccessibilityScope({
    super.key,
    required this.reduceTransparency,
    required super.child,
  });

  final bool reduceTransparency;

  static bool reduceTransparencyOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SystemAccessibilityScope>();
    return scope?.reduceTransparency ??
        SystemAccessibility.instance.reduceTransparency;
  }

  @override
  bool updateShouldNotify(SystemAccessibilityScope oldWidget) =>
      reduceTransparency != oldWidget.reduceTransparency;
}
