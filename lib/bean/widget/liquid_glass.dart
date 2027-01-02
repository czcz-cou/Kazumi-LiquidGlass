import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';
import 'package:kazumi/utils/system_accessibility.dart';

/// Variants aligned with Apple's Liquid Glass material specification:
/// - [regular]: For navigation bars, tab bars, sheets, and text-bearing chrome.
/// - [clear]: For compact controls floating over rich imagery/media.
enum LiquidGlassVariant { regular, clear }

/// First iOS major version that ships UIKit's Liquid Glass APIs
/// (`UIGlassEffect` / `UICornerConfiguration`).
const int minNativeLiquidGlassIosMajorVersion = 26;

int? _cachedIosMajorVersion;

/// Extracts the major version from [Platform.operatingSystemVersion] strings
/// such as `Version 26.1 (Build 23B77)` or `iPhone OS 18.5`.
@visibleForTesting
int parseIosMajorVersion(String operatingSystemVersion) {
  final match = RegExp(r'\d+').firstMatch(operatingSystemVersion);
  return match == null ? 0 : int.parse(match.group(0)!);
}

/// Whether this host runs an iOS version that provides native Liquid Glass.
///
/// Parsed once from [Platform.operatingSystemVersion] and cached. False on
/// non-iOS hosts (including macOS and the web) and on iOS < 26, where the
/// Flutter-rendered Liquid Glass fallback is used instead.
bool get isNativeLiquidGlassSupported {
  if (kIsWeb || !Platform.isIOS) return false;
  final major = _cachedIosMajorVersion ??= parseIosMajorVersion(
    Platform.operatingSystemVersion,
  );
  return major >= minNativeLiquidGlassIosMajorVersion;
}

/// Allows overriding Liquid Glass availability (primarily for widget tests and
/// previewing iOS 27 appearance on non-iOS hosts).
///
/// Production wraps the app once in [AppWidget]; the scope carries the user's
/// "Liquid Glass" preference ([enabled]), whether native platform views are
/// permitted ([useNativeViews]) and whether this OS provides native Liquid
/// Glass at all ([nativeAvailable], iOS 26+). Tests can override any of them.
class LiquidGlassScope extends InheritedWidget {
  const LiquidGlassScope({
    super.key,
    required this.enabled,
    this.useNativeViews = false,
    this.nativeAvailable = true,
    required super.child,
  });

  /// Master switch for Liquid Glass styling. When false, surfaces fall back to
  /// opaque platform chrome.
  final bool enabled;

  /// Whether native `UiKitView` Liquid Glass bridges may be used when the OS
  /// supports them.
  final bool useNativeViews;

  /// Whether the host OS provides native Liquid Glass (iOS 26+). Kept explicit
  /// so widget tests can exercise the iOS < 26 gating on any host.
  final bool nativeAvailable;

  static LiquidGlassScope? maybeScopeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<LiquidGlassScope>();
  }

  static bool? maybeOf(BuildContext context) => maybeScopeOf(context)?.enabled;

  @override
  bool updateShouldNotify(LiquidGlassScope oldWidget) =>
      enabled != oldWidget.enabled ||
      useNativeViews != oldWidget.useNativeViews ||
      nativeAvailable != oldWidget.nativeAvailable;
}

/// Whether this host renders Liquid Glass chrome by default: iOS only, since
/// macOS keeps the Apple design language without glass chrome and every other
/// platform stays Material.
bool get isLiquidGlassHostPlatform => !kIsWeb && Platform.isIOS;

/// Returns true when iOS Liquid Glass styling should be active.
///
/// Every iOS version keeps the Flutter-rendered Liquid Glass appearance; only
/// the native `UiKitView` bridge is gated to iOS 26+ (see
/// [useNativeLiquidGlassViews]).
bool isLiquidGlassEnabled(BuildContext context) {
  return LiquidGlassScope.maybeOf(context) ?? isLiquidGlassHostPlatform;
}

/// Returns true when real UIKit iOS 26+ Liquid Glass `UiKitView` bridges
/// should be rendered instead of the Flutter fallback.
///
/// Requires Liquid Glass to be enabled, native views to be permitted by the
/// scope (or by default on iOS), and the host to run iOS 26 or newer.
bool useNativeLiquidGlassViews(BuildContext context) {
  final scope = LiquidGlassScope.maybeScopeOf(context);
  if (scope != null) {
    return scope.enabled && scope.useNativeViews && scope.nativeAvailable;
  }
  return isLiquidGlassEnabled(context) && isNativeLiquidGlassSupported;
}

/// Design tokens for the iOS 27 Liquid Glass functional layer.
///
/// Mirrors the two-layer discipline from Apple's Materials & Color guidelines:
/// Liquid Glass is reserved exclusively for floating controls and navigation,
/// never for content cards, list rows, or full-screen backgrounds.
abstract final class LiquidGlassTokens {
  static const double regularBlurSigma = 26.0;
  static const double clearBlurSigma = 16.0;

  static const double tabBarHeight = 62.0;
  static const double tabBarHorizontalInset = 18.0;
  static const double tabBarBottomGap = 8.0;
  static const double tabBarInnerPadding = 5.0;
  static const double minTouchTarget = 44.0;

  static const double sheetTopRadius = 32.0;
  static const double grabberWidth = 36.0;
  static const double grabberHeight = 5.0;

  /// Hairline glass outline; Increase Contrast uses a solid 1.25 pt stroke.
  static const double hairlineBorderWidth = 0.5;
  static const double highContrastBorderWidth = 1.25;

  /// Fill opacities over the blurred backdrop.
  static const double regularFillAlphaLight = 0.72;
  static const double regularFillAlphaDark = 0.60;
  static const double clearFillAlphaLight = 0.30;
  static const double clearFillAlphaDark = 0.26;
  static const double tintFillAlphaLight = 0.90;
  static const double tintFillAlphaDark = 0.86;

  /// Clear glass over media always carries Apple's 35% dark dimming scrim.
  static const double clearDimAlpha = 0.35;

  /// Outline opacities (neutral hairline in normal contrast, stronger stroke
  /// in Increase Contrast).
  static const double borderAlphaLight = 0.10;
  static const double borderAlphaDark = 0.14;
  static const double borderAlphaHighContrastLight = 0.55;
  static const double borderAlphaHighContrastDark = 0.50;

  /// Soft single elevation shadow; dark mode uses roughly half the light
  /// mode's intensity (no stacked double shadows, no top specular gradient).
  static const double shadowAlphaLight = 0.10;
  static const double shadowAlphaDark = 0.18;
  static const double shadowBlurRadius = 18.0;
  static const double shadowOffsetY = 6.0;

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
    final palette = KazumiDesignTokens.of(context).palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (tint != null) {
      return tint.withValues(
        alpha: isDark ? tintFillAlphaDark : tintFillAlphaLight,
      );
    }
    return switch (variant) {
      LiquidGlassVariant.regular =>
        palette.secondarySystemGroupedBackground.withValues(
          alpha: isDark ? regularFillAlphaDark : regularFillAlphaLight,
        ),
      LiquidGlassVariant.clear =>
        palette.systemBackground.withValues(
          alpha: isDark ? clearFillAlphaDark : clearFillAlphaLight,
        ),
    };
  }

  static Color opaqueFallbackOf(BuildContext context, {Color? tint}) {
    if (tint != null) return tint;
    return KazumiDesignTokens.of(context).palette
        .secondarySystemGroupedBackground;
  }

  static Color borderColorOf(
    BuildContext context, {
    required bool highContrast,
    Color? tint,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (tint != null) {
      return Colors.white.withValues(alpha: highContrast ? 0.60 : 0.22);
    }
    if (highContrast) {
      return isDark
          ? Colors.white.withValues(alpha: borderAlphaHighContrastDark)
          : Colors.black.withValues(alpha: borderAlphaHighContrastLight);
    }
    return isDark
        ? Colors.white.withValues(alpha: borderAlphaDark)
        : Colors.black.withValues(alpha: borderAlphaLight);
  }
}

Future<void> _invokeNativeChannel(
  MethodChannel channel,
  String method, [
  Object? arguments,
]) async {
  try {
    await channel.invokeMethod<void>(method, arguments);
  } catch (_) {
    // The native platform view may already be disposed; ignore late updates.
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
    this.useNative = true,
    this.fillOpacity = 1.0,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final bool capsule;
  final bool interactive;
  final Color? tint;

  /// Custom drop shadow. Only applies to the Flutter fallback surface;
  /// ignored by the native UIKit branch (`useNative` on iOS 26+).
  final bool showShadow;

  /// Custom hairline border. Only applies to the Flutter fallback surface;
  /// ignored by the native UIKit branch (`useNative` on iOS 26+).
  final bool showBorder;
  final EdgeInsetsGeometry? padding;

  /// Adds Apple's recommended 35% dark dimming scrim behind clear glass over
  /// bright media backgrounds.
  ///
  /// Currently the scrim is drawn whenever `variant` is `LiquidGlassVariant.clear`
  /// in both native and fallback branches; this flag itself is not read.
  final bool dimBrightBackground;

  /// When false, renders the Flutter glass surface even on iOS devices.
  /// Used by small floating buttons so page transitions never composite
  /// multiple UIKit platform views per frame.
  final bool useNative;

  /// Multiplier applied to the glass fill alpha. Disabled controls use a
  /// lighter fill instead of wrapping the whole surface in an [Opacity] layer.
  /// Ignored by the native UIKit branch (`useNative` on iOS 26+).
  final double fillOpacity;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final reduceTransparency =
        SystemAccessibilityScope.reduceTransparencyOf(context);
    final opaque = highContrast || reduceTransparency;
    final effectiveRadius = shape == BoxShape.circle
        ? null
        : (borderRadius ?? BorderRadius.circular(24));

    // Native UIGlassEffect is intentionally reserved for the persistent
    // LiquidGlassTabBar (UiKitView `kazumi/native_tab_bar`). Floating controls
    // always render in the Flutter scene (`useNative: false`) so route
    // transitions never composite several UIKit platform views and regress
    // the search-transition animation.
    if (useNative && !opaque && useNativeLiquidGlassViews(context)) {
      final paddedChild = padding != null
          ? Padding(padding: padding!, child: child)
          : child;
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
          if (variant == LiquidGlassVariant.clear)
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
          // Clip the body to the glass shape so opaque children cannot paint
          // square corners outside the native rounded backdrop.
          if (shape == BoxShape.circle)
            ClipOval(child: paddedChild)
          else
            ClipRRect(borderRadius: effectiveRadius!, child: paddedChild),
        ],
      );
    }

    return _buildFallbackGlass(
      context,
      opaque: opaque,
      highContrast: highContrast,
      effectiveRadius: effectiveRadius,
    );
  }

  Widget _buildFallbackGlass(
    BuildContext context, {
    required bool opaque,
    required bool highContrast,
    required BorderRadius? effectiveRadius,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = LiquidGlassTokens.borderColorOf(
      context,
      highContrast: highContrast,
      tint: tint,
    );
    final baseFill = opaque
        ? LiquidGlassTokens.opaqueFallbackOf(context, tint: tint)
        : LiquidGlassTokens.fillColorOf(context, variant: variant, tint: tint);
    final fillColor = fillOpacity >= 1.0
        ? baseFill
        : baseFill.withValues(alpha: baseFill.a * fillOpacity);

    final shadows = !showShadow || opaque
        ? null
        : <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark
                    ? LiquidGlassTokens.shadowAlphaDark
                    : LiquidGlassTokens.shadowAlphaLight,
              ),
              blurRadius: LiquidGlassTokens.shadowBlurRadius,
              offset: const Offset(0, LiquidGlassTokens.shadowOffsetY),
            ),
          ];

    final innerContent = DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: effectiveRadius,
        color: fillColor,
        border: showBorder
            ? Border.all(
                color: borderColor,
                width: highContrast
                    ? LiquidGlassTokens.highContrastBorderWidth
                    : LiquidGlassTokens.hairlineBorderWidth,
              )
            : null,
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    final clippedBody = opaque
        ? innerContent
        : BackdropFilter.grouped(
            filter: ImageFilter.blur(
              sigmaX: LiquidGlassTokens.blurSigmaOf(variant),
              sigmaY: LiquidGlassTokens.blurSigmaOf(variant),
            ),
            child: variant == LiquidGlassVariant.clear
                ? ColoredBox(
                    color: Colors.black.withValues(
                      alpha: LiquidGlassTokens.clearDimAlpha,
                    ),
                    child: innerContent,
                  )
                : innerContent,
          );

    final clipped = shape == BoxShape.circle
        ? ClipOval(child: clippedBody)
        : ClipRRect(borderRadius: effectiveRadius!, child: clippedBody);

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

  /// Props most recently sent to (or created with) the native view. Compared
  /// as a whole so every field, including all four corner radii, stays in sync.
  Map<String, dynamic>? _lastSentProps;

  /// Props captured during build/didChangeDependencies. The async
  /// `onPlatformViewCreated` callback only reads this cache, never the
  /// (possibly deactivated) widget context.
  Map<String, dynamic> _cachedProps = const <String, dynamic>{};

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
    final props = _propsFor(context);
    _cachedProps = props;
    final last = _lastSentProps;
    if (last != null && mapEquals(last, props)) return;
    _lastSentProps = props;
    unawaited(_invokeNativeChannel(ch, 'setProps', props));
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
    final props = _propsFor(context);
    _cachedProps = props;
    return UiKitView(
      viewType: 'kazumi/native_glass_surface',
      creationParams: props,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: (id) {
        if (!mounted) return;
        _channel = MethodChannel('kazumi/native_glass_surface_$id');
        _lastSentProps = _cachedProps;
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
    final bottomMargin = safeBottom > 0
        ? (safeBottom * 0.55).clamp(12.0, 26.0)
        : 12.0;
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

  @override
  void dispose() {
    // MethodChannel handlers stay registered in the binding's messenger until
    // they are cleared; without this the closure keeps this State (and its
    // widget subtree) alive after the tab bar is rebuilt, e.g. on rotation.
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  void _syncSelection() {
    final ch = _channel;
    if (ch == null || _lastSelectedIndex == widget.selectedIndex) return;
    _lastSelectedIndex = widget.selectedIndex;
    unawaited(
      _invokeNativeChannel(ch, 'setSelectedIndex', {
        'index': widget.selectedIndex,
      }),
    );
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
    unawaited(
      _invokeNativeChannel(ch, 'setStyle', {'isDark': isDark, 'tint': tint}),
    );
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
    final baseHeight =
        _nativeHeight ?? (62.0 + (safeBottom > 0 ? safeBottom : 12.0));
    // Extra transparent headroom above UITabBar so the iOS 26/27 interactive
    // liquid magnifying lens never clips vertically during drag/press.
    final containerHeight =
        (baseHeight < 76.0 ? baseHeight + safeBottom : baseHeight) + 18.0;

    final creationParams = <String, dynamic>{
      'labels': widget.items.map((e) => e.label).toList(),
      'sfSymbols': widget.items
          .map((e) => e.sfSymbol ?? 'circle.fill')
          .toList(),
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
          if (!mounted) return;
          final ch = MethodChannel('kazumi/native_tab_bar_$id');
          if (_channel != null && _channel != ch) {
            _channel!.setMethodCallHandler(null);
          }
          _channel = ch;
          _lastSelectedIndex = widget.selectedIndex;
          _lastIsDark = isDark;
          _lastTint = tint;
          ch.setMethodCallHandler((call) async {
            if (!mounted) return;
            if (call.method == 'valueChanged') {
              final args = call.arguments as Map<Object?, Object?>?;
              final index = (args?['index'] as num?)?.toInt();
              if (index != null) {
                if (index != _lastSelectedIndex) {
                  KazumiHaptics.play(KazumiHaptic.selection);
                }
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
    final bottomMargin = safeBottom > 0
        ? (safeBottom * 0.5).clamp(8.0, 20.0)
        : 12.0;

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
              // Fallback path only; the native tab bar is built separately.
              useNative: false,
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
                  final slotWidth = itemCount > 0
                      ? constraints.maxWidth / itemCount
                      : 0.0;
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
                          left:
                              widget.selectedIndex.clamp(0, itemCount - 1) *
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
                                    KazumiHaptics.play(KazumiHaptic.selection);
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
    final design = KazumiDesignTokens.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: IosPressFeedback(
        onTap: onTap,
        includeSemantics: false,
        // iOS tab bars emphasize a subtle fill/value change over large scale.
        pressedScale: 0.98,
        pressedFillColor: design.fill,
        pressedBorderRadius: BorderRadius.circular(18),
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
                  // HIG Tab bars: tab labels keep their fixed 11 pt caption
                  // size and do not grow with Dynamic Type; the icon and
                  // selection state carry the accessibility signal instead.
                  textScaler: TextScaler.noScaling,
                  style: AppleTextStyles.caption2.copyWith(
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

/// Gives the shell body extra bottom padding for the floating Liquid Glass
/// tab bar.
///
/// Must be built *below* the owning [Scaffold] (e.g. as its `body`): it reads
/// the caller's [MediaQuery] so the Scaffold has already removed the bottom
/// keyboard inset. Snapshotting the shell-level MediaQuery instead would hand
/// the keyboard inset to pages a second time, collapsing any nested page
/// Scaffold to zero height while a text field is focused.
class LiquidGlassTabBarInset extends StatelessWidget {
  const LiquidGlassTabBarInset({
    super.key,
    required this.bottomInset,
    required this.child,
  });

  final double bottomInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(
        padding: mediaQuery.padding.copyWith(
          bottom: bottomInset > mediaQuery.padding.bottom
              ? bottomInset
              : mediaQuery.padding.bottom,
        ),
      ),
      child: child,
    );
  }
}

/// Prominent or neutral Liquid Glass button.
///
/// Floating controls render the Liquid Glass material entirely inside
/// Flutter's scene. Using one UIKit platform view per button causes hybrid
/// composition lag during page transitions and sheet animations, so only the
/// persistent tab bar and large glass surfaces use the native bridge.
class LiquidGlassCapsuleButton extends StatelessWidget {
  const LiquidGlassCapsuleButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.label,
    this.tooltip,
    this.prominent = false,
    this.variant = LiquidGlassVariant.regular,
    this.width,
    this.height,
    this.iconSize,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String? label;
  final String? tooltip;

  /// When true, tints the glass with `colorScheme.primary`. HIG Color: at most
  /// one colored primary control per screen (currently the detail page's
  /// "开始观看" action).
  final bool prominent;

  /// `clear` is reserved for controls floating over cover art/media; it
  /// automatically carries a 35% dark dimming scrim inside the surface.
  final LiquidGlassVariant variant;

  final double? width;
  final double? height;
  final double? iconSize;

  static const double _horizontalPadding = 14;
  static const double _iconGap = 7;
  static const double _verticalPadding = 8;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenLimit = MediaQuery.sizeOf(context).width - 16;
        final availableWidth = constraints.hasBoundedWidth
            ? math.min(screenLimit, constraints.maxWidth)
            : screenLimit;
        return _buildButton(context, availableWidth);
      },
    );
  }

  Widget _buildButton(BuildContext context, double availableWidth) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final isCircular = label == null || label!.isEmpty;
    final tint = prominent ? colors.primary : null;
    final disabled = onPressed == null;
    final foreground = disabled
        ? design.tertiaryLabel
        : (prominent ? colors.onPrimary : design.label);
    final baseHeight = height ?? (isCircular ? 44.0 : 50.0);
    final effectiveIconSize = iconSize ?? (isCircular ? 18.0 : 16.0);
    // Full Dynamic Type scaling: the pill grows and its label wraps onto
    // additional lines instead of being clamped and ellipsized.
    final textScaler = MediaQuery.textScalerOf(context);
    final labelStyle = AppleTextStyles.callout.copyWith(
      fontWeight: FontWeight.w600,
    );
    final maxWidth = math.max(baseHeight, availableWidth);

    // Measure the real label instead of estimating from character count so
    // Latin labels get a snug pill while long CJK labels wrap cleanly.
    final double visualWidth;
    final double visualHeight;
    if (isCircular) {
      visualWidth = width != null
          ? math.min(width!, availableWidth)
          : baseHeight;
      visualHeight = baseHeight;
    } else {
      final chrome = _horizontalPadding * 2 + effectiveIconSize + _iconGap;
      final singleLine = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: textScaler,
      )..layout();
      try {
        final singleWidth = chrome + singleLine.width.ceilToDouble();
        final preferredWidth = width != null
            ? math.max(width!, singleWidth)
            : math.max(singleWidth, baseHeight);
        if (preferredWidth <= maxWidth) {
          visualWidth = preferredWidth;
          visualHeight = math.max(
            baseHeight,
            singleLine.height + _verticalPadding * 2,
          );
        } else {
          // The label no longer fits on one line at the current text size:
          // use the available width and let the height follow the wrapped text.
          visualWidth = maxWidth;
          final labelWidth = math.max(1.0, maxWidth - chrome);
          final wrapped = TextPainter(
            text: TextSpan(text: label, style: labelStyle),
            textDirection: Directionality.of(context),
            textScaler: textScaler,
          )..layout(maxWidth: labelWidth);
          try {
            visualHeight = math.max(
              baseHeight,
              wrapped.height + _verticalPadding * 2,
            );
          } finally {
            wrapped.dispose();
          }
        }
      } finally {
        singleLine.dispose();
      }
    }
    // Visual height can be as small as 40 pt (compact toolbar buttons), but
    // the tappable surface always stays at Apple's 44 pt minimum.
    const minTarget = LiquidGlassTokens.minTouchTarget;
    final targetWidth = math.max(visualWidth, minTarget);
    final targetHeight = math.max(visualHeight, minTarget);

    final surface = SizedBox(
      width: visualWidth,
      height: visualHeight,
      child: LiquidGlassSurface(
        useNative: false,
        variant: variant,
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        capsule: true,
        borderRadius: isCircular
            ? null
            : BorderRadius.circular(visualHeight / 2),
        tint: tint,
        fillOpacity: disabled ? 0.55 : 1.0,
        padding: EdgeInsets.zero,
        child: Center(
          child: Padding(
            padding: isCircular
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: _horizontalPadding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: effectiveIconSize, color: foreground),
                if (!isCircular) ...[
                  const SizedBox(width: _iconGap),
                  Flexible(
                    child: Text(
                      label!,
                      textAlign: TextAlign.center,
                      softWrap: true,
                      textScaler: textScaler,
                      style: labelStyle.copyWith(color: foreground),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    final semanticLabel = tooltip ?? label;
    Widget button = IosPressFeedback(
      pressedScale: 0.96,
      semanticLabel: semanticLabel == null || semanticLabel.isEmpty
          ? null
          : semanticLabel,
      // Buttons do not play haptics (stage 4 haptic table).
      onTap: onPressed == null ? null : onPressed!,
      child: SizedBox(
        width: targetWidth,
        height: targetHeight,
        child: Center(child: surface),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      button = Tooltip(
        message: tooltip!,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return button;
  }
}

/// Adaptive top-bar icon action that renders a neutral circular
/// [LiquidGlassCapsuleButton] when Liquid Glass is active and falls back to a
/// standard [IconButton] (or [fallbackBuilder]) otherwise.
class LiquidGlassActionButton extends StatelessWidget {
  const LiquidGlassActionButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.glassIconSize = 17,
    this.fallbackIconSize,
    this.fallbackColor,
    this.variant = LiquidGlassVariant.regular,
    this.padding = const EdgeInsets.symmetric(horizontal: 2),
    this.fallbackBuilder,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double glassIconSize;
  final double? fallbackIconSize;
  final Color? fallbackColor;
  final LiquidGlassVariant variant;
  final EdgeInsetsGeometry padding;
  final WidgetBuilder? fallbackBuilder;

  @override
  Widget build(BuildContext context) {
    if (isLiquidGlassEnabled(context)) {
      return Center(
        child: Padding(
          padding: padding,
          child: LiquidGlassCapsuleButton(
            tooltip: tooltip,
            onPressed: onPressed,
            icon: icon,
            variant: variant,
            width: 40,
            height: 40,
            iconSize: glassIconSize,
          ),
        ),
      );
    }
    if (fallbackBuilder != null) {
      return fallbackBuilder!(context);
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: fallbackIconSize),
      color: fallbackColor,
    );
  }
}

/// Unified Apple navigation-bar background.
///
/// * At rest it is fully transparent, so content scrolls under a clear bar.
/// * Once content scrolls beneath the bar (`scrolledUnder`) it switches to the
///   regular glass material: 26 pt backdrop blur with a 72% (light) / 60%
///   (dark) `secondarySystemGroupedBackground` fill and a 0.5 pt hairline
///   separator along the bottom edge.
/// * When Reduce Transparency or Increase Contrast is enabled it becomes fully
///   opaque `systemBackground` with no blur and no shadow; Increase Contrast
///   uses a 1.25 pt separator line.
///
/// Scroll state is read from the enclosing [Scaffold]'s
/// [ScrollNotificationObserver] using the same predicate as [AppBar], so the
/// background stays in sync with the bar's `scrolledUnder` state without
/// threading controllers through every page. Non-Apple platforms never build
/// this widget (their top bars keep the original Material chrome).
class KazumiNavBarBackground extends StatefulWidget {
  const KazumiNavBarBackground({
    super.key,
    this.notificationPredicate = defaultScrollNotificationPredicate,
  });

  final ScrollNotificationPredicate notificationPredicate;

  @override
  State<KazumiNavBarBackground> createState() => _KazumiNavBarBackgroundState();
}

class _KazumiNavBarBackgroundState extends State<KazumiNavBarBackground> {
  ScrollNotificationObserverState? _observer;
  bool _scrolledUnder = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_handleScrollNotification);
    _observer = ScrollNotificationObserver.maybeOf(context);
    _observer?.addListener(_handleScrollNotification);
  }

  @override
  void dispose() {
    _observer?.removeListener(_handleScrollNotification);
    _observer = null;
    super.dispose();
  }

  void _handleScrollNotification(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification ||
        !widget.notificationPredicate(notification)) {
      return;
    }
    final metrics = notification.metrics;
    bool next = _scrolledUnder;
    switch (metrics.axisDirection) {
      case AxisDirection.up:
        next = metrics.extentAfter > 0;
      case AxisDirection.down:
        next = metrics.extentBefore > 0;
      case AxisDirection.left:
      case AxisDirection.right:
        break;
    }
    if (next != _scrolledUnder && mounted) {
      setState(() => _scrolledUnder = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_scrolledUnder) return const SizedBox.expand();
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final dark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final reduceTransparency =
        SystemAccessibilityScope.reduceTransparencyOf(context);

    if (highContrast || reduceTransparency) {
      return ColoredBox(
        color: design.palette.systemBackground,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: highContrast
                ? LiquidGlassTokens.highContrastBorderWidth
                : LiquidGlassTokens.hairlineBorderWidth,
            width: double.infinity,
            child: ColoredBox(color: design.palette.separator),
          ),
        ),
      );
    }

    final fill = design.palette.secondarySystemGroupedBackground.withValues(
      alpha: dark
          ? LiquidGlassTokens.regularFillAlphaDark
          : LiquidGlassTokens.regularFillAlphaLight,
    );
    return ClipRect(
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(
          sigmaX: LiquidGlassTokens.regularBlurSigma,
          sigmaY: LiquidGlassTokens.regularBlurSigma,
        ),
        child: ColoredBox(
          color: fill,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: LiquidGlassTokens.hairlineBorderWidth,
              width: double.infinity,
              child: ColoredBox(
                color: design.palette.separator.withValues(alpha: 0.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
