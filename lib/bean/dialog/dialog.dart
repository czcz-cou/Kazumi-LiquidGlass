import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:kazumi/navigation.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/constants.dart';

/// Single-use ownership of a route, including before its first frame.
class KazumiDialogHandle<T> {
  Route<T>? _route;
  bool _used = false;
  bool _dismissed = false;

  bool get isActive => !_dismissed && (_route?.isActive ?? false);

  void dismiss({T? popWith}) {
    if (_dismissed) return;
    _dismissed = true;
    final route = _route;
    if (route != null) KazumiDialog._dismissRoute(route, popWith);
  }

  void _attach(Route<T> route) {
    _used = true;
    _route = route;
  }

  void _finish() {
    _dismissed = true;
    _route = null;
  }
}

class KazumiDialog {
  static final KazumiDialogObserver observer = KazumiDialogObserver();
  // Allows modal sheets to use the same dismissal and route tracking.
  static const routeSettings = RouteSettings(name: 'KazumiDialog');
  static int _toastRevision = 0;
  static OverlayEntry? _appleToastEntry;
  static Timer? _appleToastTimer;

  KazumiDialog._internal();

  static Future<T?> show<T>({
    BuildContext? context,
    KazumiDialogHandle<T>? handle,
    bool clickMaskDismiss = true,
    FutureOr<void> Function()? onDismiss,
    Duration? transitionDuration,
    RouteTransitionsBuilder? transitionBuilder,
    required WidgetBuilder builder,
  }) async {
    final dialog = handle ?? KazumiDialogHandle<T>();
    if (dialog._used) {
      throw StateError('A dialog handle can only be used once.');
    }
    final ctx = context ??
        rootNavigatorKey.currentContext ??
        observer.navigator?.context;
    if (ctx == null || !ctx.mounted || dialog._dismissed) {
      dialog._finish();
      await onDismiss?.call();
      return null;
    }
    final navigator = Navigator.of(ctx, rootNavigator: true);
    final route = _KazumiDialogRoute<T>(
      context: ctx,
      builder: builder,
      themes: InheritedTheme.capture(from: ctx, to: navigator.context),
      barrierColor: DialogTheme.of(ctx).barrierColor ??
          Theme.of(ctx).dialogTheme.barrierColor ??
          Colors.black54,
      barrierDismissible: clickMaskDismiss,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      settings: routeSettings,
      animationStyle: transitionDuration == null
          ? null
          : AnimationStyle(duration: transitionDuration),
      transitionBuilder: transitionBuilder,
    );
    return push<T>(
      navigator: navigator,
      route: route,
      handle: dialog,
      onDismiss: onDismiss,
    );
  }

  static Future<T?> push<T>({
    required NavigatorState navigator,
    required Route<T> route,
    KazumiDialogHandle<T>? handle,
    FutureOr<void> Function()? onDismiss,
  }) async {
    final dialog = handle ?? KazumiDialogHandle<T>();
    if (dialog._used) {
      throw StateError('A dialog handle can only be used once.');
    }
    try {
      if (!navigator.mounted || dialog._dismissed) return null;
      dialog._attach(route);
      return await navigator.push<T>(route);
    } catch (e) {
      debugPrint('Kazumi Dialog Error: Failed to show dialog: $e');
      return null;
    } finally {
      dialog._finish();
      await onDismiss?.call();
    }
  }

  static void showToast({
    required String message,
    BuildContext? context,
    bool showActionButton = false,
    String? actionLabel,
    VoidCallback? onActionPressed,
    Duration? duration,
  }) {
    final messenger = _resolveScaffoldMessenger(context);
    final toastContext =
        context != null && context.mounted ? context : messenger?.context;
    if (toastContext == null || !toastContext.mounted) {
      debugPrint(
          'Kazumi Dialog Error: No ScaffoldMessenger available to show Toast');
      return;
    }
    try {
      _toastRevision++;
      final revision = _toastRevision;
      if (usesAppleDesign(toastContext)) {
        // Apple HIG has no Material SnackBar: show a dark capsule HUD that
        // fades out on its own and never takes keyboard focus. Action toasts
        // keep the exact SnackBarAction behavior: tapping the action replaces
        // the toast and schedules the callback after the current frame/tap.
        // Without an explicit duration an actionable HUD stays up 5 seconds so
        // users have time to tap it (plain toasts keep 2 seconds).
        final appleDuration = duration ??
            (showActionButton
                ? const Duration(seconds: 5)
                : const Duration(seconds: 2));
        _showAppleToast(
          toastContext,
          revision: revision,
          message: message,
          actionLabel: showActionButton ? (actionLabel ?? 'Dismiss') : null,
          onActionPressed: onActionPressed,
          duration: appleDuration,
        );
        return;
      }
      if (messenger != null && messenger.mounted) {
        messenger
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
              width: MediaQuery.sizeOf(toastContext).width >
                      LayoutBreakpoint.medium['width']!
                  ? 600
                  : null,
              duration: duration ?? const Duration(seconds: 2),
              persist: false,
              action: showActionButton
                  ? SnackBarAction(
                      label: actionLabel ?? 'Dismiss',
                      onPressed: () {
                        // Let SnackBarAction close the old toast before replacing it.
                        if (onActionPressed != null) {
                          scheduleMicrotask(onActionPressed);
                        }
                      },
                    )
                  : null,
            ),
          );
        return;
      }
      debugPrint(
          'Kazumi Dialog Error: No ScaffoldMessenger available to show Toast');
    } catch (e) {
      debugPrint('Kazumi Dialog Error: Failed to show toast: $e');
    }
  }

  static void _showAppleToast(
    BuildContext context, {
    required int revision,
    required String message,
    String? actionLabel,
    VoidCallback? onActionPressed,
    required Duration duration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      debugPrint(
          'Kazumi Dialog Error: No Overlay available to show Toast');
      return;
    }
    _dismissAppleToast();
    final entry = OverlayEntry(
      builder: (_) => _AppleToast(
        message: message,
        actionLabel: actionLabel,
        onAction: actionLabel == null
            ? null
            : () {
                _dismissAppleToast();
                if (onActionPressed != null) {
                  scheduleMicrotask(onActionPressed);
                }
              },
      ),
    );
    _appleToastEntry = entry;
    overlay.insert(entry);
    _appleToastTimer = Timer(duration, () {
      if (revision == _toastRevision) _dismissAppleToast();
    });
  }

  static void _dismissAppleToast() {
    _appleToastTimer?.cancel();
    _appleToastTimer = null;
    _appleToastEntry?.remove();
    _appleToastEntry = null;
  }

  static void dismiss<T>({BuildContext? context, T? popWith}) {
    if (context != null && !context.mounted) return;
    final route =
        context == null ? observer._lastDialogRoute : ModalRoute.of(context);
    if (route != null && route.settings.name == routeSettings.name) {
      _dismissRoute(route, popWith);
    }
  }

  static void _dismissRoute<T>(Route<T> route, T? result) {
    if (!route.isActive) return;
    // Owners may be disposed while Navigator is reconciling its routes.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _dismissRoute(route, result);
      });
      return;
    }
    final navigator = route.navigator;
    if (navigator == null || !navigator.mounted) return;
    if (route.isCurrent) {
      navigator.pop<T>(result);
    } else {
      navigator.removeRoute<T>(route, result);
    }
  }

  static ScaffoldMessengerState? _resolveScaffoldMessenger(
    BuildContext? context,
  ) {
    if (context != null && context.mounted) {
      final scopedMessenger = ScaffoldMessenger.maybeOf(context);
      if (scopedMessenger != null) {
        return scopedMessenger;
      }
    }
    return rootScaffoldMessengerKey.currentState;
  }
}

class _KazumiDialogRoute<T> extends DialogRoute<T> {
  _KazumiDialogRoute({
    required super.context,
    required super.builder,
    super.themes,
    super.barrierColor,
    super.barrierDismissible,
    super.traversalEdgeBehavior,
    super.settings,
    super.animationStyle,
    this.transitionBuilder,
  });

  final RouteTransitionsBuilder? transitionBuilder;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      transitionBuilder?.call(context, animation, secondaryAnimation, child) ??
      super.buildTransitions(context, animation, secondaryAnimation, child);
}

class KazumiDialogObserver extends NavigatorObserver {
  final List<Route<dynamic>> _kazumiDialogRoutes = [];
  bool _snackBarClearScheduled = false;

  bool get hasKazumiDialog => _kazumiDialogRoutes.isNotEmpty;

  Route<dynamic>? get _lastDialogRoute =>
      _kazumiDialogRoutes.isEmpty ? null : _kazumiDialogRoutes.last;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (_isKazumiDialogRoute(route)) {
      _kazumiDialogRoutes.add(route);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route is PageRoute) _scheduleSnackBarClear();
    if (_isKazumiDialogRoute(route)) {
      _kazumiDialogRoutes.remove(route);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute is PageRoute) _scheduleSnackBarClear();
    if (_isKazumiDialogRoute(oldRoute)) {
      _kazumiDialogRoutes.remove(oldRoute);
    }
    if (newRoute != null && _isKazumiDialogRoute(newRoute)) {
      _kazumiDialogRoutes.add(newRoute);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    if (route is PageRoute) _scheduleSnackBarClear();

    if (_isKazumiDialogRoute(route)) {
      _kazumiDialogRoutes.remove(route);
    }
  }

  bool _isKazumiDialogRoute(Route<dynamic>? route) =>
      route?.settings.name == KazumiDialog.routeSettings.name;

  void _scheduleSnackBarClear() {
    if (_snackBarClearScheduled) return;
    _snackBarClearScheduled = true;
    final revision = KazumiDialog._toastRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _snackBarClearScheduled = false;
      // Only clear the old page's toast, never one posted after navigation.
      if (revision == KazumiDialog._toastRevision) {
        rootScaffoldMessengerKey.currentState?.removeCurrentSnackBar();
        KazumiDialog._dismissAppleToast();
      }
    });
  }
}

/// iOS-style HUD toast: a dark capsule with SF Subheadline text, an optional
/// trailing action button, and no blur (so it never interferes with video or
/// route transitions).
class _AppleToast extends StatelessWidget {
  const _AppleToast({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Light mode uses the near-black label color as the capsule; dark mode
    // lifts the capsule to tertiarySystemBackground (#2C2C2E) with a hairline
    // separator so it stays distinct from the black background.
    final background =
        dark ? design.palette.tertiarySystemBackground : design.palette.label;
    final foreground =
        dark ? design.palette.label : design.palette.systemBackground;
    final hasAction = actionLabel != null;
    final content = DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: StadiumBorder(
          side: dark
              ? BorderSide(color: design.separator, width: 0.5)
              : BorderSide.none,
        ),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.18 : 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, hasAction ? 6 : 12, hasAction ? 6 : 18,
            hasAction ? 6 : 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: hasAction ? 6 : 0),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppleTextStyles.subheadline.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            if (hasAction) ...[
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: actionLabel,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          actionLabel!,
                          style: AppleTextStyles.subheadlineEmphasized
                              .copyWith(color: foreground),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    return Positioned(
      left: 24,
      right: 24,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 56),
          child: Center(
            child: Semantics(
              liveRegion: true,
              label: message,
              child: IgnorePointer(
                ignoring: !hasAction,
                child: Material(
                  type: MaterialType.transparency,
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
