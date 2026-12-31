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
  final size = MediaQuery.sizeOf(context);
  // iPadOS presents sheets as centered form sheets (max width 540 pt).
  // Detents are not part of ModalBottomSheetRoute in this Flutter version,
  // so this keeps the existing route and only applies the light form-sheet
  // skin (width, four 32 pt corners, grabber, grouped fill, drag-to-dismiss).
  final formSheet =
      usesAppleTouchUI(context) && size.shortestSide >= 600;
  final constraints = formSheet
      ? BoxConstraints(
          maxWidth: 540,
          maxHeight: size.height * maxHeightFactor,
        )
      : _adaptiveBottomSheetConstraints(
          context,
          maxHeightFactor: maxHeightFactor,
          compactLandscapeMaxHeightFactor: compactLandscapeMaxHeightFactor,
        );
  return ModalBottomSheetRoute<T>(
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: formSheet ? 16 : 0),
      child: _MaterialSheetSurface(
        showDragHandle: enableDrag,
        formSheet: formSheet,
        child: Builder(builder: builder),
      ),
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
    constraints: constraints,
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
    this.formSheet = false,
    required this.child,
  });

  final bool showDragHandle;
  final bool formSheet;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = usesAppleDesign(context);

    final background = apple
        ? design.palette.secondarySystemGroupedBackground
        : colors.surface;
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
                  padding: EdgeInsets.symmetric(vertical: apple ? 14 : 22),
                  child: Center(
                    child: Container(
                      width: apple
                          ? LiquidGlassTokens.grabberWidth
                          : 32,
                      height: apple
                          ? LiquidGlassTokens.grabberHeight
                          : 4,
                      decoration: BoxDecoration(
                        color: apple
                            ? design.palette.systemGray3
                            : colors.onSurfaceVariant,
                        borderRadius: BorderRadius.circular(
                          apple ? LiquidGlassTokens.grabberHeight / 2 : 2,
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

    if (apple) {
      // HIG Materials: sheets are standard material, never Liquid Glass.
      // The opaque grouped surface keeps scrolling lists readable, clips
      // cleanly to the 32 pt top corners, and grows no backdrop blur.
      final highContrast = MediaQuery.highContrastOf(context);
      final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
      final sheet = Material(
        key: const ValueKey('kazumi-adaptive-sheet-surface'),
        color: background,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: formSheet
              ? BorderRadius.circular(LiquidGlassTokens.sheetTopRadius)
              : const BorderRadius.vertical(
                  top: Radius.circular(LiquidGlassTokens.sheetTopRadius),
                ),
          side: highContrast
              ? BorderSide(color: design.separator, width: 1.25)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: innerColumn,
      );
      if (keyboardInset <= 0) return sheet;
      // Keep the sheet above the software keyboard (respecting Reduce Motion)
      // so search fields and inputs inside it stay visible.
      return AnimatedPadding(
        padding: EdgeInsets.only(bottom: keyboardInset),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: sheet,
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
