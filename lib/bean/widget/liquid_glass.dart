import 'dart:io';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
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
    this.useNativeViews = false,
    required super.child,
  });

  final bool enabled;
  final bool useNativeViews;

  static LiquidGlassScope? maybeScopeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<LiquidGlassScope>();
  }

  static bool? maybeOf(BuildContext context) => maybeScopeOf(context)?.enabled;

  @override
  bool updateShouldNotify(LiquidGlassScope oldWidget) =>
      enabled != oldWidget.enabled ||
      useNativeViews != oldWidget.useNativeViews;
}

/// Returns true when iOS Liquid Glass styling should be active.
bool isLiquidGlassEnabled(BuildContext context) {
  return LiquidGlassScope.maybeOf(context) ?? (!kIsWeb && Platform.isIOS);
}

/// Returns true when real UIKit iOS 26/27 Liquid Glass `UiKitView` bridges
/// should be rendered instead of the Flutter fallback.
bool useNativeLiquidGlassViews(BuildContext context) {
  final scope = LiquidGlassScope.maybeScopeOf(context);
  if (scope != null) return scope.enabled && scope.useNativeViews;
  return !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      Platform.isIOS;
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
    return Theme.of(context).colorScheme.surfaceContainerHigh;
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

/// Core Liquid Glass container.
///
/// On iOS 26/27 devices, backs the widget with Apple's real native UIKit
/// `UIVisualEffectView(effect: UIGlassEffect)` (true optical lens refraction,
/// dynamic luminosity adaptation, and `UICornerConfiguration`). Falls back to
/// an opaque high-contrast surface when `MediaQuery.highContrastOf(context)` is
/// enabled, or to a Flutter `BackdropFilter` surface in tests / non-iOS hosts.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.regular,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.capsule = false,
    this.interactive = false,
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
  final bool capsule;
  final bool interactive;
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
    final effectiveRadius = shape == BoxShape.circle
        ? null
        : (borderRadius ?? BorderRadius.circular(24));

    if (!highContrast && useNativeLiquidGlassViews(context)) {
      final paddedChild =
          padding != null ? Padding(padding: padding!, child: child) : child;
      final tl = effectiveRadius?.topLeft.x ?? 24.0;
      final tr = effectiveRadius?.topRight.x ?? 24.0;
      final bl = effectiveRadius?.bottomLeft.x ?? 24.0;
      final br = effectiveRadius?.bottomRight.x ?? 24.0;

      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: _NativeLiquidGlassBackdrop(
                variant: variant,
                interactive: interactive,
                tint: tint,
                capsule: capsule || shape == BoxShape.circle,
                topLeftRadius: tl,
                topRightRadius: tr,
                bottomLeftRadius: bl,
                bottomRightRadius: br,
              ),
            ),
          ),
          if (dimBrightBackground && variant == LiquidGlassVariant.clear)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: shape,
                    borderRadius: effectiveRadius,
                    color: Colors.black.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          paddedChild,
        ],
      );
    }

    return _buildFallbackGlass(
      context,
      highContrast: highContrast,
      effectiveRadius: effectiveRadius,
    );
  }

  Widget _buildFallbackGlass(
    BuildContext context, {
    required bool highContrast,
    required BorderRadius? effectiveRadius,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

class _NativeLiquidGlassBackdrop extends StatefulWidget {
  const _NativeLiquidGlassBackdrop({
    required this.variant,
    required this.interactive,
    required this.tint,
    required this.capsule,
    required this.topLeftRadius,
    required this.topRightRadius,
    required this.bottomLeftRadius,
    required this.bottomRightRadius,
  });

  final LiquidGlassVariant variant;
  final bool interactive;
  final Color? tint;
  final bool capsule;
  final double topLeftRadius;
  final double topRightRadius;
  final double bottomLeftRadius;
  final double bottomRightRadius;

  @override
  State<_NativeLiquidGlassBackdrop> createState() =>
      _NativeLiquidGlassBackdropState();
}

class _NativeLiquidGlassBackdropState
    extends State<_NativeLiquidGlassBackdrop> {
  MethodChannel? _channel;
  bool? _lastIsDark;
  int? _lastTint;
  String? _lastStyle;
  bool? _lastInteractive;
  bool? _lastCapsule;

  Map<String, dynamic> _propsFor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return <String, dynamic>{
      'style': widget.variant == LiquidGlassVariant.clear ? 'clear' : 'regular',
      'interactive': widget.interactive,
      'tint': widget.tint?.toARGB32(),
      'isDark': isDark,
      'capsule': widget.capsule,
      'topLeftRadius': widget.topLeftRadius,
      'topRightRadius': widget.topRightRadius,
      'bottomLeftRadius': widget.bottomLeftRadius,
      'bottomRightRadius': widget.bottomRightRadius,
    };
  }

  void _syncIfNeeded() {
    final ch = _channel;
    if (ch == null || !mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tintArgb = widget.tint?.toARGB32();
    final style =
        widget.variant == LiquidGlassVariant.clear ? 'clear' : 'regular';
    if (_lastIsDark == isDark &&
        _lastTint == tintArgb &&
        _lastStyle == style &&
        _lastInteractive == widget.interactive &&
        _lastCapsule == widget.capsule) {
      return;
    }
    _lastIsDark = isDark;
    _lastTint = tintArgb;
    _lastStyle = style;
    _lastInteractive = widget.interactive;
    _lastCapsule = widget.capsule;
    ch.invokeMethod<void>('setProps', _propsFor(context));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _NativeLiquidGlassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType: 'kazumi/native_glass_surface',
      creationParams: _propsFor(context),
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: (id) {
        _channel = MethodChannel('kazumi/native_glass_surface_$id');
        _lastIsDark = Theme.of(context).brightness == Brightness.dark;
        _lastTint = widget.tint?.toARGB32();
        _lastStyle =
            widget.variant == LiquidGlassVariant.clear ? 'clear' : 'regular';
        _lastInteractive = widget.interactive;
        _lastCapsule = widget.capsule;
      },
    );
  }
}

/// Destination metadata for [LiquidGlassTabBar].
class LiquidGlassTabItem {
  const LiquidGlassTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.sfSymbol,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Native iOS SF Symbol name rendered by `UITabBar` on iOS 26/27.
  final String? sfSymbol;
}

/// Floating iOS 26/27 Liquid Glass tab bar.
///
/// On real iOS devices, hosts Apple's genuine UIKit `UITabBar` via
/// `UiKitView`, delivering authentic optical refraction, interactive
/// finger-drag magnifying liquid lens, and native SF Symbols (matching
/// native SwiftUI/UIKit iOS 26/27 apps). On non-iOS hosts and unit tests,
/// renders a faithful Flutter fallback capsule.
class LiquidGlassTabBar extends StatefulWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<LiquidGlassTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Total vertical clearance from the bottom edge of the viewport so
  /// scrolling lists pass underneath the floating bar yet clear it at rest.
  static double totalHeightFor(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomMargin =
        safeBottom > 0 ? (safeBottom * 0.55).clamp(12.0, 26.0) : 12.0;
    return LiquidGlassTokens.tabBarHeight +
        bottomMargin +
        LiquidGlassTokens.tabBarBottomGap;
  }

  @override
  State<LiquidGlassTabBar> createState() => _LiquidGlassTabBarState();
}

class _LiquidGlassTabBarState extends State<LiquidGlassTabBar> {
  MethodChannel? _channel;
  int? _lastSelectedIndex;
  bool? _lastIsDark;
  int? _lastTint;
  double? _nativeHeight;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncStyle();
  }

  @override
  void didUpdateWidget(covariant LiquidGlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSelection();
    _syncStyle();
  }

  void _syncSelection() {
    final ch = _channel;
    if (ch == null || _lastSelectedIndex == widget.selectedIndex) return;
    _lastSelectedIndex = widget.selectedIndex;
    ch.invokeMethod<void>('setSelectedIndex', {'index': widget.selectedIndex});
  }

  void _syncStyle() {
    final ch = _channel;
    if (ch == null || !mounted) return;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary.toARGB32();
    if (_lastIsDark == isDark && _lastTint == tint) return;
    _lastIsDark = isDark;
    _lastTint = tint;
    ch.invokeMethod<void>('setStyle', {
      'isDark': isDark,
      'tint': tint,
    });
  }

  Future<void> _fetchIntrinsicHeight() async {
    final ch = _channel;
    if (ch == null) return;
    try {
      final result = await ch.invokeMethod<Map<Object?, Object?>>(
        'getIntrinsicSize',
      );
      final h = (result?['height'] as num?)?.toDouble();
      if (mounted && h != null && h > 0) {
        setState(() => _nativeHeight = h);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (useNativeLiquidGlassViews(context)) {
      return _buildNativeTabBar(context);
    }
    return _buildFallbackTabBar(context);
  }

  Widget _buildNativeTabBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary.toARGB32();
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final baseHeight = _nativeHeight ?? (62.0 + (safeBottom > 0 ? safeBottom : 12.0));
    // Extra transparent headroom above UITabBar so the iOS 26/27 interactive
    // liquid magnifying lens never clips vertically during drag/press.
    final containerHeight =
        (baseHeight < 76.0 ? baseHeight + safeBottom : baseHeight) + 18.0;

    final creationParams = <String, dynamic>{
      'labels': widget.items.map((e) => e.label).toList(),
      'sfSymbols': widget.items.map((e) => e.sfSymbol ?? 'circle.fill').toList(),
      'selectedIndex': widget.selectedIndex,
      'isDark': isDark,
      'tint': tint,
    };

    return SizedBox(
      height: containerHeight,
      width: double.infinity,
      child: UiKitView(
        viewType: 'kazumi/native_tab_bar',
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
          Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
        },
        onPlatformViewCreated: (id) {
          final ch = MethodChannel('kazumi/native_tab_bar_$id');
          _channel = ch;
          _lastSelectedIndex = widget.selectedIndex;
          _lastIsDark = isDark;
          _lastTint = tint;
          ch.setMethodCallHandler((call) async {
            if (call.method == 'valueChanged') {
              final args = call.arguments as Map<Object?, Object?>?;
              final index = (args?['index'] as num?)?.toInt();
              if (index != null && mounted) {
                _lastSelectedIndex = index;
                widget.onDestinationSelected(index);
              }
            }
          });
          _fetchIntrinsicHeight();
        },
      ),
    );
  }

  Widget _buildFallbackTabBar(BuildContext context) {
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
              capsule: true,
              borderRadius: BorderRadius.circular(
                LiquidGlassTokens.tabBarHeight / 2,
              ),
              padding: const EdgeInsets.all(
                LiquidGlassTokens.tabBarInnerPadding,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemCount = widget.items.length;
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
                          left: widget.selectedIndex.clamp(0, itemCount - 1) *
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
                                item: widget.items[i],
                                selected: i == widget.selectedIndex,
                                selectedColor: selectedColor,
                                unselectedColor: unselectedColor,
                                onTap: () {
                                  if (i != widget.selectedIndex) {
                                    HapticFeedback.selectionClick();
                                  }
                                  widget.onDestinationSelected(i);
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

/// Prominent or neutral Liquid Glass button.
///
/// On real iOS 26/27 devices, renders Apple's authentic UIKit
/// `UIButton(configuration: .glass())` or `.prominentGlass()` with real optical
/// refraction, specular rim highlights, and tactile liquid bounce on tap.
class LiquidGlassCapsuleButton extends StatefulWidget {
  const LiquidGlassCapsuleButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.sfSymbol,
    this.label,
    this.tooltip,
    this.prominent = false,
    this.width,
    this.height,
    this.iconSize,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  /// Native iOS SF Symbol name rendered inside `UIButton` on iOS 26/27.
  final String? sfSymbol;
  final String? label;
  final String? tooltip;

  /// When true, uses `UIButton.Configuration.prominentGlass()` tinted with
  /// `colorScheme.primary` (limit to 1–2 prominent controls per screen).
  final bool prominent;

  final double? width;
  final double? height;
  final double? iconSize;

  @override
  State<LiquidGlassCapsuleButton> createState() =>
      _LiquidGlassCapsuleButtonState();
}

class _LiquidGlassCapsuleButtonState extends State<LiquidGlassCapsuleButton> {
  MethodChannel? _channel;
  bool? _lastIsDark;
  int? _lastTint;
  String? _lastTitle;
  String? _lastSymbol;
  bool? _lastEnabled;

  Map<String, dynamic> _propsFor(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = widget.prominent ? theme.colorScheme.primary.toARGB32() : null;
    final isCircular = widget.label == null || widget.label!.isEmpty;
    return <String, dynamic>{
      'title': widget.label,
      'iconName': widget.sfSymbol ?? 'circle.fill',
      'iconSize': widget.iconSize ?? (isCircular ? 18.0 : 16.0),
      'style': widget.prominent ? 'prominentGlass' : 'glass',
      'tint': tint,
      'isDark': isDark,
      'enabled': widget.onPressed != null,
    };
  }

  void _syncIfNeeded() {
    final ch = _channel;
    if (ch == null || !mounted) return;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tint = widget.prominent ? theme.colorScheme.primary.toARGB32() : null;
    final enabled = widget.onPressed != null;
    if (_lastIsDark == isDark &&
        _lastTint == tint &&
        _lastTitle == widget.label &&
        _lastSymbol == widget.sfSymbol &&
        _lastEnabled == enabled) {
      return;
    }
    _lastIsDark = isDark;
    _lastTint = tint;
    _lastTitle = widget.label;
    _lastSymbol = widget.sfSymbol;
    _lastEnabled = enabled;
    ch.invokeMethod<void>('setProps', _propsFor(context));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncIfNeeded();
  }

  @override
  void didUpdateWidget(covariant LiquidGlassCapsuleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    if (useNativeLiquidGlassViews(context) &&
        !MediaQuery.highContrastOf(context)) {
      return _buildNativeButton(context);
    }
    return _buildFallbackButton(context);
  }

  Widget _buildNativeButton(BuildContext context) {
    final isCircular = widget.label == null || widget.label!.isEmpty;
    final effectiveHeight = widget.height ?? (isCircular ? 44.0 : 50.0);
    final effectiveWidth = widget.width ??
        (isCircular ? effectiveHeight : (widget.label!.length * 18.0 + 72.0));

    final nativeView = Semantics(
      button: true,
      label: widget.tooltip ?? widget.label,
      child: SizedBox(
        width: effectiveWidth,
        height: effectiveHeight,
        child: UiKitView(
          viewType: 'kazumi/native_glass_button',
          creationParams: _propsFor(context),
          creationParamsCodec: const StandardMessageCodec(),
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
          },
          onPlatformViewCreated: (id) {
            final ch = MethodChannel('kazumi/native_glass_button_$id');
            _channel = ch;
            final theme = Theme.of(context);
            _lastIsDark = theme.brightness == Brightness.dark;
            _lastTint =
                widget.prominent ? theme.colorScheme.primary.toARGB32() : null;
            _lastTitle = widget.label;
            _lastSymbol = widget.sfSymbol;
            _lastEnabled = widget.onPressed != null;
            ch.setMethodCallHandler((call) async {
              if (call.method == 'pressed' && mounted) {
                widget.onPressed?.call();
              }
            });
          },
        ),
      ),
    );

    return nativeView;
  }

  Widget _buildFallbackButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = widget.prominent ? colors.primary : null;
    final foreground = widget.prominent ? colors.onPrimary : colors.onSurface;
    final isCircular = widget.label == null;

    final button = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(LiquidGlassTokens.minTouchTarget),
      onPressed: widget.onPressed == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onPressed!();
            },
      child: LiquidGlassSurface(
        variant: LiquidGlassVariant.regular,
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        capsule: true,
        borderRadius: isCircular ? null : BorderRadius.circular(28),
        tint: tint,
        padding: isCircular
            ? const EdgeInsets.all(12)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              size: widget.iconSize ?? (isCircular ? 22 : 20),
              color: foreground,
            ),
            if (widget.label != null) ...[
              const SizedBox(width: 8),
              Text(
                widget.label!,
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

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Soft top scroll-edge fade matching iOS 26/27 `scrollEdgeEffectStyle(.soft)`
/// (used in `MD16Politics`). Avoids painting a flat frosted rectangle behind
/// the navigation bar so circular native Liquid Glass buttons float freely.
class LiquidGlassBarBackground extends StatelessWidget {
  const LiquidGlassBarBackground({super.key, this.scrolled = true});

  final bool scrolled;

  @override
  Widget build(BuildContext context) {
    if (!scrolled) return const SizedBox.shrink();
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              bg.withValues(alpha: 0.92),
              bg.withValues(alpha: 0.62),
              bg.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.62, 1.0],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
