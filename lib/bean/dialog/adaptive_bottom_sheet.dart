// Adapted from m3e_core 1.1.2's M3EBottomSheet (MIT).
// Copyright (c) 2026 Mudit Purohit. See licenses/m3e_core.txt.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'package:kazumi/bean/widget/expressive_motion.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';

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

// Native route motion and the extra surface entrance spring are separate.
const AnimationStyle _materialSheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 250),
  reverseDuration: Duration(milliseconds: 200),
  curve: Easing.legacyDecelerate,
  reverseCurve: Easing.legacyDecelerate,
);

/// iOS 26/27 sheets ride Apple's sheet spring (damping 0.8, response 0.3);
/// every other platform keeps the Material 3 Expressive motion.
AnimationStyle _sheetAnimationStyle(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return AnimationStyle.noAnimation;
  }
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final springCurve = IosSpring.sheet.curve;
    return AnimationStyle(
      duration: const Duration(milliseconds: 500),
      reverseDuration: const Duration(milliseconds: 400),
      curve: springCurve,
      reverseCurve: springCurve,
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

class _MaterialSheetSurface extends StatefulWidget {
  const _MaterialSheetSurface({
    required this.showDragHandle,
    required this.child,
  });

  final bool showDragHandle;
  final Widget child;

  @override
  State<_MaterialSheetSurface> createState() => _MaterialSheetSurfaceState();
}

class _MaterialSheetSurfaceState extends State<_MaterialSheetSurface>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController.unbounded(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _entrance.value = 1;
    } else if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
        _entrance.animateWith(SpringSimulation(
          defaultTargetPlatform == TargetPlatform.iOS
              ? IosSpring.sheet.description
              : ExpressiveMotion.defaultSpatial,
          0,
          1,
          0,
          snapToEnd: false,
        ));
      });
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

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
            if (widget.showDragHandle)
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
            Flexible(child: widget.child),
          ],
        ),
      ),
    );

    final surface = liquidGlass
        ? LiquidGlassSurface(
            variant: LiquidGlassVariant.regular,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(LiquidGlassTokens.sheetTopRadius),
            ),
            child: Material(
              color: Colors.transparent,
              elevation: 0,
              child: innerColumn,
            ),
          )
        : Material(
            color: background,
            elevation: 0,
            shape: _materialSheetShape,
            clipBehavior: Clip.antiAlias,
            child: innerColumn,
          );

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        if (!liquidGlass)
          // Cover the bottom gap during spring overshoot.
          Positioned(
            left: 0,
            right: 0,
            bottom: -400,
            height: 450,
            child: ColoredBox(color: background),
          ),
        AnimatedBuilder(
          animation: _entrance,
          child: surface,
          builder: (context, child) {
            final translated = Transform.translate(
              offset: Offset(0, (1 - _entrance.value) * 200),
              child: child,
            );
            // iOS 26/27 UIKit skips installing UIGlassEffect when an ancestor
            // starts at opacity <= 0.02; slide the sheet cleanly at full alpha.
            if (liquidGlass) return translated;
            return Opacity(
              opacity: _entrance.value.clamp(0.0, 1.0),
              child: translated,
            );
          },
        ),
      ],
    );
  }
}
