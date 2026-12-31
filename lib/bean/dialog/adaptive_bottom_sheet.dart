// Adapted from m3e_core 1.1.2's M3EBottomSheet (MIT).
// Copyright (c) 2026 Mudit Purohit. See licenses/m3e_core.txt.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/utils/apple_design.dart';

BoxConstraints _adaptiveBottomSheetConstraints(
  BuildContext context, {
  required double maxHeightFactor,
  required double compactLandscapeMaxHeightFactor,
}) {
  final size = MediaQuery.sizeOf(context);
  final isLandscape = size.width > size.height;
  final useFullWidth = !isLandscape && size.width < 600;
  final maxWidth =
      useFullWidth ? size.width : math.min(size.width * 0.72, 640.0);
  final useExpandedLandscapeHeight = isLandscape && size.height < 600;
  final maxHeight = size.height *
      (useExpandedLandscapeHeight
          ? compactLandscapeMaxHeightFactor
          : maxHeightFactor);

  return BoxConstraints(
    maxWidth: maxWidth,
    maxHeight: maxHeight,
  );
}

const ShapeBorder _materialSheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

const AnimationStyle _materialSheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 250),
  reverseDuration: Duration(milliseconds: 200),
  curve: Easing.legacyDecelerate,
  reverseCurve: Easing.legacyDecelerate,
);

/// The route owns the entire sheet transition. On Apple touch platforms
/// (iOS / iPadOS) it uses a critically damped, fast-settling ease without
/// overshoot; adding a second entrance spring inside the sheet made the
/// surface fight the route and stutter. macOS shares the Apple theme but
/// keeps the pointer-oriented Material sheet animation.
AnimationStyle _sheetAnimationStyle(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return AnimationStyle.noAnimation;
  }
  if (usesAppleTouchUI(context)) {
    return const AnimationStyle(
      duration: Duration(milliseconds: 380),
      reverseDuration: Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }
  return _materialSheetAnimationStyle;
}

ModalBottomSheetRoute<T> adaptiveBottomSheetRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxHeightFactor = 0.75,
  double compactLandscapeMaxHeightFactor = 0.9,
  bool enableDrag = true,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final localizations = MaterialLocalizations.of(context);
  return ModalBottomSheetRoute<T>(
    builder: (context) => _MaterialSheetSurface(
      showDragHandle: enableDrag,
      child: Builder(builder: builder),
    ),
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    isScrollControlled: true,
    barrierLabel: localizations.scrimLabel,
    barrierOnTapHint:
        localizations.scrimOnTapHint(localizations.bottomSheetLabel),
    // A single surface owns the handle and background to avoid a second cap.
    backgroundColor: Colors.transparent,
    elevation: 0,
    shape: const RoundedRectangleBorder(),
    clipBehavior: Clip.none,
    constraints: _adaptiveBottomSheetConstraints(
      context,
      maxHeightFactor: maxHeightFactor,
      compactLandscapeMaxHeightFactor: compactLandscapeMaxHeightFactor,
    ),
    modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
    enableDrag: enableDrag,
    showDragHandle: false,
    useSafeArea: true,
    settings: routeSettings,
    sheetAnimationStyle: _sheetAnimationStyle(context),
  );
}

Future<T?> showAdaptiveBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxHeightFactor = 0.75,
  double compactLandscapeMaxHeightFactor = 0.9,
  bool enableDrag = true,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
}) {
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    adaptiveBottomSheetRoute<T>(
      context: context,
      builder: builder,
      maxHeightFactor: maxHeightFactor,
      compactLandscapeMaxHeightFactor: compactLandscapeMaxHeightFactor,
      enableDrag: enableDrag,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
    ),
  );
}

class _MaterialSheetSurface extends StatelessWidget {
  const _MaterialSheetSurface({
    required this.showDragHandle,
    required this.child,
  });

  final bool showDragHandle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final liquidGlass = isLiquidGlassEnabled(context);

    final background = colors.surface;
    final innerColumn = Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDragHandle)
              Semantics(
                label:
                    MaterialLocalizations.of(context).modalBarrierDismissLabel,
                onDismiss: () => Navigator.of(context).maybePop(),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: liquidGlass ? 14 : 22,
                  ),
                  child: Center(
                    child: Container(
                      width: liquidGlass ? LiquidGlassTokens.grabberWidth : 32,
                      height: liquidGlass ? LiquidGlassTokens.grabberHeight : 4,
                      decoration: BoxDecoration(
                        color: colors.onSurfaceVariant
                            .withValues(alpha: liquidGlass ? 0.45 : 1.0),
                        borderRadius: BorderRadius.circular(
                          liquidGlass ? LiquidGlassTokens.grabberHeight / 2 : 2,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 16),
            Flexible(child: child),
          ],
        ),
      ),
    );

    if (liquidGlass) {
      // Modal sheets animate in/out; keep them in the Flutter scene instead of
      // compositing a hybrid UiKitView through the 380 ms route animation.
      return LiquidGlassSurface(
        useNative: false,
        variant: LiquidGlassVariant.regular,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(LiquidGlassTokens.sheetTopRadius),
        ),
        child: Material(
          color: Colors.transparent,
          elevation: 0,
          // Clip the inner column to the 32pt top corner so the scrolling
          // list cannot poke square corners past the glass surface.
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(LiquidGlassTokens.sheetTopRadius),
            ),
            child: innerColumn,
          ),
        ),
      );
    }

    return Material(
      color: background,
      elevation: 0,
      shape: _materialSheetShape,
      clipBehavior: Clip.antiAlias,
      child: innerColumn,
    );
  }
}
