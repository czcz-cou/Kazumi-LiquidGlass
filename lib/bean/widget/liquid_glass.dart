import 'dart:io';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Variants aligned with Apple's Liquid Glass material specification:
/// - [regular]: For navigation bars, tab bars, sheets, and text-bearing chrome.
/// - [clear]: For compact controls floating over rich imagery/media.
enum LiquidGlassVariant { regular, clear }

/// Allows overriding Liquid Glass availability (primarily for widget tests and
/// previewing iOS 27 appearance on non-iOS hosts).
class LiquidGlassScope extends InheritedWidget {
  const LiquidGlassScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<LiquidGlassScope>()
        ?.enabled;
  }

  @override
  bool updateShouldNotify(LiquidGlassScope oldWidget) =>
      enabled != oldWidget.enabled;
}

/// Returns true when iOS Liquid Glass styling should be active.
bool isLiquidGlassEnabled(BuildContext context) {
  return LiquidGlassScope.maybeOf(context) ?? Platform.isIOS;
}

/// Design tokens for the iOS 27 Liquid Glass functional layer.
///
/// Mirrors the two-layer discipline from Apple's Materials & Color guidelines:
/// Liquid Glass is reserved exclusively for floating controls and navigation,
/// never for content cards, list rows, or full-screen backgrounds.
abstract final class LiquidGlassTokens {
  static const double regularBlurSigma = 26.0;
  static const double clearBlurSigma = 14.0;
  static const double saturationBoost = 1.32;

  static const double tabBarHeight = 62.0;
  static const double tabBarHorizontalInset = 18.0;
  static const double tabBarBottomGap = 8.0;
  static const double tabBarInnerPadding = 5.0;
  static const double minTouchTarget = 44.0;

  static const double sheetTopRadius = 32.0;
  static const double grabberWidth = 36.0;
  static const double grabberHeight = 5.0;

  static const double specularBorderWidth = 0.75;
  static const double highContrastBorderWidth = 1.25;

  static const Duration morphDuration = Duration(milliseconds: 280);
  static const Curve morphCurve = Curves.easeOutCubic;

  static double blurSigmaOf(LiquidGlassVariant variant) => switch (variant) {
        LiquidGlassVariant.regular => regularBlurSigma,
        LiquidGlassVariant.clear => clearBlurSigma,
      };

  static Color fillColorOf(
    BuildContext context, {
    required LiquidGlassVariant variant,
    Color? tint,
  }) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    if (tint != null) {
      return tint.withValues(alpha: isDark ? 0.86 : 0.90);
    }
    return switch (variant) {
      LiquidGlassVariant.regular => isDark
          ? const Color(0xFF1C1C1E).withValues(alpha: 0.68)
          : const Color(0xFFFFFFFF).withValues(alpha: 0.72),
      LiquidGlassVariant.clear => isDark
          ? const Color(0xFF141416).withValues(alpha: 0.36)
          : const Color(0xFFFFFFFF).withValues(alpha: 0.32),
    };
  }

  static Color opaqueFallbackOf(
    BuildContext context, {
    Color? tint,
  }) {
    if (tint != null) return tint;
    final colors = Theme.of(context).colorScheme;
    return colors.surfaceContainerHigh;
  }

  static Color borderColorOf(
    BuildContext context, {
    required bool highContrast,
    Color? tint,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (tint != null) {
      return Colors.white.withValues(alpha: highContrast ? 0.6 : 0.28);
    }
    if (highContrast) {
      return isDark
          ? Colors.white.withValues(alpha: 0.48)
          : Colors.black.withValues(alpha: 0.32);
    }
    return isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.78);
  }

  static ColorFilter saturationFilter(double saturation) {
    final inv = 1.0 - saturation;
    final r = 0.2126 * inv;
    final g = 0.7152 * inv;
    final b = 0.0722 * inv;
    return ColorFilter.matrix(<double>[
      r + saturation, g, b, 0, 0,
      r, g + saturation, b, 0, 0,
      r, g, b + saturation, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }
}

/// Core Liquid Glass container using a single backdrop blur + saturation pass,
/// adaptive translucent fill, subtle top specular sheen, and crisp hairline
/// border. Automatically degrades to an opaque high-contrast surface when
/// `MediaQuery.highContrastOf(context)` is true.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.regular,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.tint,
    this.showShadow = true,
    this.showBorder = true,
    this.padding,
    this.dimBrightBackground = false,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final Color? tint;
  final bool showShadow;
  final bool showBorder;
  final EdgeInsetsGeometry? padding;

  /// Adds Apple's recommended 35% dark dimming scrim behind clear glass over
  /// bright media backgrounds.
  final bool dimBrightBackground;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveRadius = shape == BoxShape.circle
        ? null
        : (borderRadius ?? BorderRadius.circular(24));

    final borderColor = LiquidGlassTokens.borderColorOf(
      context,
      highContrast: highContrast,
      tint: tint,
    );
    final fillColor = highContrast
        ? LiquidGlassTokens.opaqueFallbackOf(context, tint: tint)
        : LiquidGlassTokens.fillColorOf(
            context,
            variant: variant,
            tint: tint,
          );

    final shadows = !showShadow || highContrast
        ? null
        : <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ];

    final specularGradient = highContrast || tint != null
        ? null
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: isDark ? 0.12 : 0.36),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45],
          );

    final innerContent = DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: effectiveRadius,
        color: specularGradient == null ? fillColor : null,
        gradient: specularGradient == null
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    specularGradient.colors.first,
                    fillColor,
                  ),
                  fillColor,
                ],
                stops: const [0.0, 0.55],
              ),
        border: showBorder
            ? Border.all(
                color: borderColor,
                width: highContrast
                    ? LiquidGlassTokens.highContrastBorderWidth
                    : LiquidGlassTokens.specularBorderWidth,
              )
            : null,
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    final clippedBody = highContrast
        ? innerContent
        : BackdropFilter(
            filter: ImageFilter.compose(
              outer: LiquidGlassTokens.saturationFilter(
                LiquidGlassTokens.saturationBoost,
              ),
              inner: ImageFilter.blur(
                sigmaX: LiquidGlassTokens.blurSigmaOf(variant),
                sigmaY: LiquidGlassTokens.blurSigmaOf(variant),
              ),
            ),
            child: dimBrightBackground && variant == LiquidGlassVariant.clear
                ? ColoredBox(
                    color: Colors.black.withValues(alpha: 0.35),
                    child: innerContent,
                  )
                : innerContent,
          );

    final clipped = shape == BoxShape.circle
        ? ClipOval(child: clippedBody)
        : ClipRRect(
            borderRadius: effectiveRadius!,
            child: clippedBody,
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: effectiveRadius,
        boxShadow: shadows,
      ),
      child: clipped,
    );
  }
}

/// Destination metadata for [LiquidGlassTabBar].
class LiquidGlassTabItem {
  const LiquidGlassTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating iOS 27 Liquid Glass capsule tab bar.
///
/// Follows Apple's Tab Bar & Liquid Glass guidelines:
/// - Single floating regular glass capsule above scrolling content.
/// - Monochrome unselected labels; subtle tonal pill behind the selected tab
///   with a restrained accent icon/label.
/// - 44pt+ tap targets, haptic selection feedback, full Semantics support.
/// - Respects `MediaQuery.disableAnimationsOf` and `highContrastOf`.
class LiquidGlassTabBar extends StatelessWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<LiquidGlassTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Total vertical space occupied from the bottom edge of the screen
  /// (including safe-area bottom inset).
  static double totalHeightFor(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomMargin =
        safeBottom > 0 ? (safeBottom * 0.5).clamp(8.0, 20.0) : 12.0;
    return LiquidGlassTokens.tabBarHeight +
        bottomMargin +
        LiquidGlassTokens.tabBarBottomGap;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomMargin =
        safeBottom > 0 ? (safeBottom * 0.5).clamp(8.0, 20.0) : 12.0;

    final activePillColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);
    final selectedColor = colors.primary;
    final unselectedColor = isDark
        ? Colors.white.withValues(alpha: 0.78)
        : Colors.black.withValues(alpha: 0.72);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        LiquidGlassTokens.tabBarHorizontalInset,
        0,
        LiquidGlassTokens.tabBarHorizontalInset,
        bottomMargin,
      ),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            height: LiquidGlassTokens.tabBarHeight,
            child: LiquidGlassSurface(
              variant: LiquidGlassVariant.regular,
              borderRadius: BorderRadius.circular(
                LiquidGlassTokens.tabBarHeight / 2,
              ),
              padding: const EdgeInsets.all(
                LiquidGlassTokens.tabBarInnerPadding,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemCount = items.length;
                  final slotWidth =
                      itemCount > 0 ? constraints.maxWidth / itemCount : 0.0;
                  final duration = disableAnimations
                      ? Duration.zero
                      : LiquidGlassTokens.morphDuration;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (itemCount > 0)
                        AnimatedPositioned(
                          duration: duration,
                          curve: LiquidGlassTokens.morphCurve,
                          left: selectedIndex.clamp(0, itemCount - 1) *
                              slotWidth,
                          top: 0,
                          bottom: 0,
                          width: slotWidth,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: activePillColor,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          for (var i = 0; i < itemCount; i++)
                            Expanded(
                              child: _LiquidGlassTabSlot(
                                item: items[i],
                                selected: i == selectedIndex,
                                selectedColor: selectedColor,
                                unselectedColor: unselectedColor,
                                onTap: () {
                                  if (i != selectedIndex) {
                                    HapticFeedback.selectionClick();
                                  }
                                  onDestinationSelected(i);
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassTabSlot extends StatelessWidget {
  const _LiquidGlassTabSlot({
    required this.item,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  final LiquidGlassTabItem item;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: LiquidGlassTokens.minTouchTarget,
            minHeight: LiquidGlassTokens.minTouchTarget,
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: selected ? 1.06 : 1.0,
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    selected ? item.selectedIcon : item.icon,
                    size: 22,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler:
                      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Prominent or neutral Liquid Glass capsule button for key floating actions
/// (such as "开始观看" on detail pages or circular scroll-to-top actions).
class LiquidGlassCapsuleButton extends StatelessWidget {
  const LiquidGlassCapsuleButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.label,
    this.tooltip,
    this.prominent = false,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String? label;
  final String? tooltip;

  /// When true, applies the app's accent color to the capsule background
  /// (limit to 1–2 prominent controls per screen per Apple HIG).
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = prominent ? colors.primary : null;
    final foreground = prominent ? colors.onPrimary : colors.onSurface;
    final isCircular = label == null;

    final button = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(LiquidGlassTokens.minTouchTarget),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onPressed!();
            },
      child: LiquidGlassSurface(
        variant: LiquidGlassVariant.regular,
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(28),
        tint: tint,
        padding: isCircular
            ? const EdgeInsets.all(13)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isCircular ? 22 : 20, color: foreground),
            if (label != null) ...[
              const SizedBox(width: 8),
              Text(
                label!,
                style: TextStyle(
                  color: foreground,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Subtle translucent backdrop for iOS AppBars / SliverAppBars so scrolling
/// content gently blurs underneath instead of colliding with a solid bar.
class LiquidGlassBarBackground extends StatelessWidget {
  const LiquidGlassBarBackground({super.key, this.scrolled = true});

  final bool scrolled;

  @override
  Widget build(BuildContext context) {
    if (!scrolled) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);

    return LiquidGlassSurface(
      variant: LiquidGlassVariant.regular,
      borderRadius: BorderRadius.zero,
      showShadow: false,
      showBorder: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: dividerColor, width: 0.5),
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
