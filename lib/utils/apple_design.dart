import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Whether this host should render Kazumi's Apple (iOS HIG) design language.
bool get isAppleDesignPlatform =>
    !kIsWeb && (Platform.isIOS || Platform.isMacOS);

/// True when the active [Theme] carries the Apple design language.
///
/// Read from the theme rather than the host so widget tests and previews can
/// opt in on any platform.
bool usesAppleDesign(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

/// True on touch-first Apple platforms (iOS / iPadOS), where iOS conventions
/// such as bottom action sheets apply. macOS shares the Apple design language
/// but keeps pointer-driven desktop menus and hover affordances.
bool usesAppleTouchUI(BuildContext context) =>
    usesAppleDesign(context) &&
    Theme.of(context).platform != TargetPlatform.macOS;

/// Apple Human Interface Guidelines system colors.
///
/// Values mirror the HIG Color reference (iOS 18+ / iOS 26) in sRGB. Opaque
/// labels are pre-composited over their expected backgrounds because Flutter
/// paints text without the system's vibrancy blending.
abstract final class AppleSystemColors {
  // Light
  static const Color lightLabel = Color(0xFF000000);
  static const Color lightSecondaryLabel = Color(0x993C3C43);
  static const Color lightTertiaryLabel = Color(0x4D3C3C43);
  static const Color lightQuaternaryLabel = Color(0x2E3C3C43);
  static const Color lightSeparator = Color(0x4A3C3C43);
  static const Color lightOpaqueSeparator = Color(0xFFC6C6C8);
  static const Color lightSystemBackground = Color(0xFFFFFFFF);
  static const Color lightSecondarySystemBackground = Color(0xFFF2F2F7);
  static const Color lightTertiarySystemBackground = Color(0xFFFFFFFF);
  static const Color lightGroupedBackground = Color(0xFFF2F2F7);
  static const Color lightSecondaryGroupedBackground = Color(0xFFFFFFFF);
  static const Color lightTertiaryGroupedBackground = Color(0xFFF2F2F7);
  static const Color lightFill = Color(0x33787880);
  static const Color lightSecondaryFill = Color(0x29787880);
  static const Color lightTertiaryFill = Color(0x1F787880);
  static const Color lightQuaternaryFill = Color(0x14787880);

  // Dark
  static const Color darkLabel = Color(0xFFFFFFFF);
  static const Color darkSecondaryLabel = Color(0x99EBEBF5);
  static const Color darkTertiaryLabel = Color(0x4DEBEBF5);
  static const Color darkQuaternaryLabel = Color(0x2EEBEBF5);
  static const Color darkSeparator = Color(0xA6545458);
  static const Color darkOpaqueSeparator = Color(0xFF38383A);
  static const Color darkSystemBackground = Color(0xFF000000);
  static const Color darkSecondarySystemBackground = Color(0xFF1C1C1E);
  static const Color darkTertiarySystemBackground = Color(0xFF2C2C2E);
  static const Color darkGroupedBackground = Color(0xFF000000);
  static const Color darkSecondaryGroupedBackground = Color(0xFF1C1C1E);
  static const Color darkTertiaryGroupedBackground = Color(0xFF2C2C2E);
  static const Color darkFill = Color(0x5C787880);
  static const Color darkSecondaryFill = Color(0x52787880);
  static const Color darkTertiaryFill = Color(0x3D787880);
  static const Color darkQuaternaryFill = Color(0x2E787880);

  // System accents (light / dark pairs)
  static const Color systemBlue = Color(0xFF007AFF);
  static const Color systemGreen = Color(0xFF34C759);
  static const Color systemTeal = Color(0xFF30B0C7);
  static const Color systemIndigo = Color(0xFF5856D6);
  static const Color systemPurple = Color(0xFFAF52DE);
  static const Color systemPink = Color(0xFFFF2D55);
  static const Color systemYellow = Color(0xFFFFCC00);
  static const Color systemOrange = Color(0xFFFF9500);
  static const Color systemRed = Color(0xFFFF3B30);

  static Color label(Brightness brightness) =>
      brightness == Brightness.dark ? darkLabel : lightLabel;

  static Color secondaryLabel(Brightness brightness) =>
      brightness == Brightness.dark ? darkSecondaryLabel : lightSecondaryLabel;

  static Color tertiaryLabel(Brightness brightness) =>
      brightness == Brightness.dark ? darkTertiaryLabel : lightTertiaryLabel;

  static Color quaternaryLabel(Brightness brightness) =>
      brightness == Brightness.dark ? darkQuaternaryLabel : lightQuaternaryLabel;

  static Color separator(Brightness brightness) =>
      brightness == Brightness.dark ? darkSeparator : lightSeparator;

  static Color opaqueSeparator(Brightness brightness) =>
      brightness == Brightness.dark
          ? darkOpaqueSeparator
          : lightOpaqueSeparator;

  static Color systemBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? darkSystemBackground
          : lightSystemBackground;

  static Color secondarySystemBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? darkSecondarySystemBackground
          : lightSecondarySystemBackground;

  static Color groupedBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? darkGroupedBackground
          : lightGroupedBackground;

  static Color secondaryGroupedBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? darkSecondaryGroupedBackground
          : lightSecondaryGroupedBackground;

  static Color fill(Brightness brightness) =>
      brightness == Brightness.dark ? darkFill : lightFill;

  static Color secondaryFill(Brightness brightness) =>
      brightness == Brightness.dark ? darkSecondaryFill : lightSecondaryFill;

  static Color tertiaryFill(Brightness brightness) =>
      brightness == Brightness.dark ? darkTertiaryFill : lightTertiaryFill;

  static Color quaternaryFill(Brightness brightness) =>
      brightness == Brightness.dark ? darkQuaternaryFill : lightQuaternaryFill;
}

/// Maps Kazumi's Material seed presets onto Apple's system accents so the
/// default green and the theme picker read as native iOS colors.
const Map<int, (Color light, Color dark)> _appleAccentPresets = {
  0xFF4CAF50: (AppleSystemColors.systemGreen, Color(0xFF30D158)),
  0xFF009688: (AppleSystemColors.systemTeal, Color(0xFF40C8E0)),
  0xFF2196F3: (AppleSystemColors.systemBlue, Color(0xFF0A84FF)),
  0xFF3F51B5: (AppleSystemColors.systemIndigo, Color(0xFF5E5CE6)),
  0xFF6750A4: (AppleSystemColors.systemPurple, Color(0xFFBF5AF2)),
  0xFFE91E63: (AppleSystemColors.systemPink, Color(0xFFFF375F)),
  0xFFF44336: (AppleSystemColors.systemRed, Color(0xFFFF453A)),
  0xFFFFEB3B: (AppleSystemColors.systemYellow, Color(0xFFFFD60A)),
  0xFFFF9800: (AppleSystemColors.systemOrange, Color(0xFFFF9F0A)),
  0xFFFF5722: (Color(0xFFFF6B22), Color(0xFFFF7A1A)),
};

/// Resolves a user seed into the Apple accent used for this brightness.
Color appleAccentFor(Color seed, Brightness brightness) {
  final preset = _appleAccentPresets[seed.toARGB32()];
  if (preset != null) {
    return brightness == Brightness.dark ? preset.$2 : preset.$1;
  }
  if (brightness == Brightness.dark) {
    return seed.computeLuminance() < 0.32
        ? Color.lerp(seed, const Color(0xFFFFFFFF), 0.28)!
        : seed;
  }
  return seed.computeLuminance() > 0.72
      ? Color.lerp(seed, const Color(0xFF000000), 0.18)!
      : seed;
}

/// WCAG 2.1 contrast ratio between two opaque colors.
double appleContrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Returns [accent] adjusted toward black or white until it reaches
/// [minRatio] contrast against [background].
///
/// Apple's semantic system accents are tuned for large glyphs and filled
/// controls; painted as body text or toolbar labels on light surfaces they
/// fall well below WCAG AA (systemGreen on white is ~1.9:1). Foregrounds use
/// this accessible variant while fills keep the brand accent.
Color appleAccessibleAccent(
  Color accent,
  Color background, {
  double minRatio = 4.5,
}) {
  if (appleContrastRatio(accent, background) >= minRatio) return accent;
  final backgroundIsLight = background.computeLuminance() > 0.5;
  final target =
      backgroundIsLight ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  var low = 0.0;
  var high = 1.0;
  var best = target;
  for (var i = 0; i < 14; i++) {
    final mid = (low + high) / 2;
    final candidate = Color.lerp(accent, target, mid)!;
    if (appleContrastRatio(candidate, background) >= minRatio) {
      best = candidate;
      high = mid;
    } else {
      low = mid;
    }
  }
  return best;
}

/// Text color that stays legible on top of [background].
Color appleContrastingColor(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);

/// [appleAccessibleAccent] that stays readable on every listed [backgrounds].
///
/// Accents are painted on both inset cards and the grouped page background;
/// adjusting against the harder of the two guarantees contrast everywhere.
Color _appleAccessibleAccentOn(
  Color accent,
  List<Color> backgrounds,
  double minRatio,
) {
  var candidate = accent;
  for (var pass = 0; pass < 2; pass++) {
    for (final background in backgrounds) {
      candidate = appleAccessibleAccent(
        candidate,
        background,
        minRatio: minRatio,
      );
    }
  }
  return candidate;
}

/// Apple's Dynamic Type ramp mapped onto Material's [TextTheme] slots.
TextTheme appleTextTheme() {
  TextStyle style(
    double size,
    double lineHeight,
    FontWeight weight, [
    double tracking = 0,
  ]) =>
      TextStyle(
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        letterSpacing: tracking,
        leadingDistribution: TextLeadingDistribution.even,
      );

  return TextTheme(
    // Large Title / Title 1 / Title 2
    displayLarge: style(34, 41, FontWeight.w700, -0.4),
    displayMedium: style(28, 34, FontWeight.w700, -0.3),
    displaySmall: style(34, 41, FontWeight.w700, -0.4),
    headlineLarge: style(28, 34, FontWeight.w700, -0.3),
    headlineMedium: style(22, 28, FontWeight.w700, -0.2),
    // Title 3 / Headline / Subheadline
    headlineSmall: style(20, 25, FontWeight.w600, -0.1),
    titleLarge: style(20, 25, FontWeight.w600),
    titleMedium: style(17, 22, FontWeight.w600),
    titleSmall: style(15, 20, FontWeight.w600),
    // Body / Callout / Subheadline / Footnote
    bodyLarge: style(17, 22, FontWeight.w400),
    bodyMedium: style(15, 20, FontWeight.w400),
    bodySmall: style(13, 18, FontWeight.w400),
    // Buttons & labels
    labelLarge: style(17, 22, FontWeight.w600),
    labelMedium: style(15, 20, FontWeight.w500),
    labelSmall: style(13, 18, FontWeight.w500),
  );
}

/// Semantic design tokens shared by Kazumi's Apple-styled widgets.
///
/// On non-Apple platforms [KazumiDesignTokens.of] derives fallback values from
/// the Material [ColorScheme], so widgets can always read tokens.
@immutable
class KazumiDesignTokens extends ThemeExtension<KazumiDesignTokens> {
  const KazumiDesignTokens({
    required this.apple,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.quaternaryLabel,
    required this.separator,
    required this.opaqueSeparator,
    required this.groupedBackground,
    required this.cardBackground,
    required this.fill,
    required this.secondaryFill,
    required this.tertiaryFill,
    required this.quaternaryFill,
    this.pageInset = 16,
    this.sectionSpacing = 28,
    this.cardRadius = 16,
    this.controlRadius = 14,
    this.sheetRadius = 32,
  });

  /// Kazumi's Apple design tokens for [brightness].
  factory KazumiDesignTokens.apple({required Brightness brightness}) {
    final card = AppleSystemColors.secondaryGroupedBackground(brightness);
    return KazumiDesignTokens(
      apple: true,
      secondaryLabel: AppleSystemColors.secondaryLabel(brightness),
      tertiaryLabel: AppleSystemColors.tertiaryLabel(brightness),
      quaternaryLabel: AppleSystemColors.quaternaryLabel(brightness),
      separator: AppleSystemColors.separator(brightness),
      opaqueSeparator: AppleSystemColors.opaqueSeparator(brightness),
      groupedBackground: AppleSystemColors.groupedBackground(brightness),
      cardBackground: card,
      fill: AppleSystemColors.fill(brightness),
      secondaryFill: AppleSystemColors.secondaryFill(brightness),
      tertiaryFill: AppleSystemColors.tertiaryFill(brightness),
      quaternaryFill: AppleSystemColors.quaternaryFill(brightness),
    );
  }

  final bool apple;
  final Color secondaryLabel;
  final Color tertiaryLabel;
  final Color quaternaryLabel;
  final Color separator;
  final Color opaqueSeparator;
  final Color groupedBackground;
  final Color cardBackground;
  final Color fill;
  final Color secondaryFill;
  final Color tertiaryFill;
  final Color quaternaryFill;

  /// Horizontal margin for grouped content.
  final double pageInset;

  /// Vertical gap between grouped sections.
  final double sectionSpacing;

  /// Corner radius for cards and inset grouped surfaces.
  final double cardRadius;

  /// Corner radius for filled buttons and controls.
  final double controlRadius;

  /// Top corner radius for sheets and alerts.
  final double sheetRadius;

  static KazumiDesignTokens of(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<KazumiDesignTokens>();
    if (tokens != null) return tokens;
    final scheme = theme.colorScheme;
    return KazumiDesignTokens(
      apple: false,
      secondaryLabel: scheme.onSurfaceVariant,
      tertiaryLabel: scheme.onSurfaceVariant.withValues(alpha: 0.7),
      quaternaryLabel: scheme.onSurfaceVariant.withValues(alpha: 0.5),
      separator: scheme.outlineVariant,
      opaqueSeparator: scheme.outline,
      groupedBackground: theme.scaffoldBackgroundColor,
      cardBackground: scheme.surfaceContainerLow,
      fill: scheme.surfaceContainerHighest,
      secondaryFill: scheme.surfaceContainerHigh,
      tertiaryFill: scheme.surfaceContainer,
      quaternaryFill: scheme.surfaceContainerLow,
      cardRadius: 16,
    );
  }

  /// Pressed/hover overlay for list rows: a flat system fill on Apple
  /// platforms instead of a ripple, `null` elsewhere so Material keeps its
  /// default ink response.
  static WidgetStateProperty<Color?>? rowOverlay(BuildContext context) {
    if (!usesAppleDesign(context)) return null;
    final tokens = of(context);
    return WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return null;
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.focused)) {
        return tokens.fill;
      }
      if (states.contains(WidgetState.hovered)) return tokens.quaternaryFill;
      return null;
    });
  }

  /// Continuous-curve rounded rectangle (Apple squircles).
  static ShapeBorder superellipse(double radius) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius));

  @override
  KazumiDesignTokens copyWith({
    bool? apple,
    Color? secondaryLabel,
    Color? tertiaryLabel,
    Color? quaternaryLabel,
    Color? separator,
    Color? opaqueSeparator,
    Color? groupedBackground,
    Color? cardBackground,
    Color? fill,
    Color? secondaryFill,
    Color? tertiaryFill,
    Color? quaternaryFill,
    double? pageInset,
    double? sectionSpacing,
    double? cardRadius,
    double? controlRadius,
    double? sheetRadius,
  }) {
    return KazumiDesignTokens(
      apple: apple ?? this.apple,
      secondaryLabel: secondaryLabel ?? this.secondaryLabel,
      tertiaryLabel: tertiaryLabel ?? this.tertiaryLabel,
      quaternaryLabel: quaternaryLabel ?? this.quaternaryLabel,
      separator: separator ?? this.separator,
      opaqueSeparator: opaqueSeparator ?? this.opaqueSeparator,
      groupedBackground: groupedBackground ?? this.groupedBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      fill: fill ?? this.fill,
      secondaryFill: secondaryFill ?? this.secondaryFill,
      tertiaryFill: tertiaryFill ?? this.tertiaryFill,
      quaternaryFill: quaternaryFill ?? this.quaternaryFill,
      pageInset: pageInset ?? this.pageInset,
      sectionSpacing: sectionSpacing ?? this.sectionSpacing,
      cardRadius: cardRadius ?? this.cardRadius,
      controlRadius: controlRadius ?? this.controlRadius,
      sheetRadius: sheetRadius ?? this.sheetRadius,
    );
  }

  @override
  KazumiDesignTokens lerp(
    covariant ThemeExtension<KazumiDesignTokens>? other,
    double t,
  ) {
    if (other is! KazumiDesignTokens) return this;
    return KazumiDesignTokens(
      apple: t < 0.5 ? apple : other.apple,
      secondaryLabel: Color.lerp(secondaryLabel, other.secondaryLabel, t)!,
      tertiaryLabel: Color.lerp(tertiaryLabel, other.tertiaryLabel, t)!,
      quaternaryLabel: Color.lerp(quaternaryLabel, other.quaternaryLabel, t)!,
      separator: Color.lerp(separator, other.separator, t)!,
      opaqueSeparator: Color.lerp(opaqueSeparator, other.opaqueSeparator, t)!,
      groupedBackground:
          Color.lerp(groupedBackground, other.groupedBackground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      secondaryFill: Color.lerp(secondaryFill, other.secondaryFill, t)!,
      tertiaryFill: Color.lerp(tertiaryFill, other.tertiaryFill, t)!,
      quaternaryFill: Color.lerp(quaternaryFill, other.quaternaryFill, t)!,
      pageInset: lerpDouble(pageInset, other.pageInset, t)!,
      sectionSpacing: lerpDouble(sectionSpacing, other.sectionSpacing, t)!,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t)!,
      controlRadius: lerpDouble(controlRadius, other.controlRadius, t)!,
      sheetRadius: lerpDouble(sheetRadius, other.sheetRadius, t)!,
    );
  }
}

/// Builds the Apple-styled [ThemeData] used on iOS and macOS.
abstract final class KazumiAppleTheme {
  static const BorderRadius _controlShapeRadius = BorderRadius.all(
    Radius.circular(14),
  );

  static ColorScheme _colorScheme(Brightness brightness, Color accent) {
    final dark = brightness == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final label = AppleSystemColors.label(brightness);
    final card = AppleSystemColors.secondaryGroupedBackground(brightness);
    final accentSoft = Color.alphaBlend(
      accent.withValues(alpha: dark ? 0.24 : 0.14),
      card,
    );
    final accentOnSoft = appleAccessibleAccent(accent, accentSoft);
    final error = dark
        ? const Color(0xFFFF453A)
        : const Color(0xFFFF3B30);
    return base.copyWith(
      primary: accent,
      onPrimary: appleContrastingColor(accent),
      secondary: accent,
      onSecondary: appleContrastingColor(accent),
      tertiary: accent,
      onTertiary: appleContrastingColor(accent),
      error: error,
      onError: const Color(0xFFFFFFFF),
      errorContainer: Color.alphaBlend(
        error.withValues(alpha: dark ? 0.22 : 0.14),
        card,
      ),
      onErrorContainer: error,
      surface: card,
      onSurface: label,
      onSurfaceVariant: AppleSystemColors.secondaryLabel(brightness),
      surfaceDim: dark ? const Color(0xFF000000) : const Color(0xFFE5E5EA),
      surfaceBright: card,
      surfaceContainerLowest:
          dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      surfaceContainerLow: card,
      surfaceContainer: dark
          ? const Color(0xFF1C1C1E)
          : const Color(0xFFF2F2F7),
      surfaceContainerHigh:
          dark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA),
      surfaceContainerHighest:
          dark ? const Color(0xFF3A3A3C) : const Color(0xFFE5E5EA),
      outline: AppleSystemColors.opaqueSeparator(brightness),
      outlineVariant: AppleSystemColors.separator(brightness),
      surfaceTint: Colors.transparent,
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface:
          dark ? const Color(0xFFF2F2F7) : const Color(0xFF1C1C1E),
      onInverseSurface:
          dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
      inversePrimary: accent,
      primaryContainer: accentSoft,
      onPrimaryContainer: accentOnSoft,
      secondaryContainer: accentSoft,
      onSecondaryContainer: accentOnSoft,
      tertiaryContainer: accentSoft,
      onTertiaryContainer: accentOnSoft,
    );
  }

  /// Resolves the Apple [ColorScheme] for [seedColor] without building a
  /// full [ThemeData] (used by theme previews).
  static ColorScheme colorSchemeFor({
    required Brightness brightness,
    required Color seedColor,
  }) =>
      _colorScheme(brightness, appleAccentFor(seedColor, brightness));

  static ThemeData build({
    required Brightness brightness,
    required Color seedColor,
  }) {
    final dark = brightness == Brightness.dark;
    final accent = appleAccentFor(seedColor, brightness);
    final scheme = _colorScheme(brightness, accent);
    final label = AppleSystemColors.label(brightness);
    final text = appleTextTheme().apply(bodyColor: label, displayColor: label);
    final design = KazumiDesignTokens.apple(brightness: brightness);
    final onAccent = scheme.onPrimary;
    // Accents used as text / glyph colours: Apple's system accents are tuned
    // for large glyphs and fail WCAG AA on light surfaces, so darken (or
    // lighten in dark mode) until they reach 4.5:1 for text and 3:1 for icons.
    final accentText = _appleAccessibleAccentOn(
      accent,
      [design.cardBackground, design.groupedBackground],
      4.5,
    );
    final accentUi = _appleAccessibleAccentOn(
      accent,
      [design.cardBackground, design.groupedBackground],
      3.0,
    );
    final superellipseControls = RoundedSuperellipseBorder(
      borderRadius: _controlShapeRadius,
    );
    final buttonTextStyle = text.labelLarge;
    final plainTextStyle = text.labelLarge?.copyWith(
      fontWeight: FontWeight.w400,
    );

    ButtonStyle buttonStyle({
      required Color background,
      required Color foreground,
      BorderSide? side,
      double elevation = 0,
    }) =>
        ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.12)
                : background,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : foreground,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? foreground.withValues(alpha: 0.12)
                : null,
          ),
          side: side == null ? null : WidgetStatePropertyAll(side),
          elevation:
              elevation == 0 ? null : WidgetStatePropertyAll(elevation),
          textStyle: WidgetStatePropertyAll(buttonTextStyle),
          shape: WidgetStatePropertyAll(superellipseControls),
          visualDensity: VisualDensity.standard,
        );

    final cardSurface = dark ? const Color(0xFF1C1C1E) : Colors.white;
    final alertSurface = dark ? const Color(0xFF2C2C2E) : Colors.white;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      // Keep macOS hosts on the desktop platform (text selection, keyboard
      // navigation, scroll physics); the Apple design language is detected
      // through the theme platform, which accepts both iOS and macOS.
      platform: Platform.isMacOS ? TargetPlatform.macOS : TargetPlatform.iOS,
      colorScheme: scheme,
      scaffoldBackgroundColor: design.groupedBackground,
      canvasColor: design.cardBackground,
      cardColor: design.cardBackground,
      dividerColor: design.separator,
      textTheme: text,
      primaryColor: accent,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: <ThemeExtension<dynamic>>[design],
      iconTheme: IconThemeData(color: label, size: 24),
      primaryIconTheme: IconThemeData(color: label),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: accentText,
        primaryContrastingColor: appleContrastingColor(accentText),
        scaffoldBackgroundColor: design.groupedBackground,
        barBackgroundColor: design.cardBackground,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: design.groupedBackground,
        foregroundColor: label,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: text.titleMedium,
        toolbarTextStyle: text.bodyMedium,
        iconTheme: IconThemeData(color: accentUi, size: 24),
        actionsIconTheme: IconThemeData(color: accentUi, size: 24),
      ),
      dividerTheme: DividerThemeData(
        color: design.separator,
        thickness: 0.5,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: accentUi,
        textColor: label,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall?.copyWith(
          color: design.secondaryLabel,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      cardTheme: CardThemeData(
        color: design.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(design.cardRadius - 4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: alertSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(design.sheetRadius - 4),
        ),
        titleTextStyle: text.titleMedium,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: design.secondaryLabel,
        ),
        barrierColor: Colors.black.withValues(alpha: 0.32),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 40,
          vertical: 24,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardSurface,
        modalBackgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(design.sheetRadius),
          ),
        ),
        modalBarrierColor: Colors.black.withValues(alpha: 0.32),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark
            ? const Color(0xFF2C2C2E)
            : const Color(0xFF1C1C1E),
        contentTextStyle: text.bodyMedium?.copyWith(
          color: const Color(0xFFFFFFFF),
        ),
        actionTextColor: appleAccessibleAccent(accent, const Color(0xFF1C1C1E)),
        elevation: 0,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: label.withValues(alpha: 0.12),
        circularTrackColor: Colors.transparent,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: accent,
        inactiveTrackColor: dark
            ? const Color(0xFF3A3A3C)
            : const Color(0xFFE5E5EA),
        thumbColor: const Color(0xFFFFFFFF),
        overlayColor: accent.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 13,
          elevation: 3,
          pressedElevation: 6,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark
              ? const Color(0xFF3A3A3C)
              : const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: text.bodySmall?.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(design.cardRadius),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        textStyle: text.bodyLarge,
        labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: design.tertiaryFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: text.bodyLarge?.copyWith(color: design.tertiaryLabel),
        labelStyle: text.bodyLarge?.copyWith(color: design.secondaryLabel),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: accentText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(design.controlRadius - 2),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(design.controlRadius - 2),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(design.controlRadius - 2),
          borderSide: BorderSide(color: accentUi, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(design.controlRadius - 2),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(design.controlRadius - 2),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        brightness: brightness,
        backgroundColor: design.secondaryFill,
        selectedColor: scheme.primaryContainer,
        disabledColor: design.quaternaryFill,
        side: BorderSide.none,
        shape: StadiumBorder(side: BorderSide.none),
        labelStyle: text.bodyMedium?.copyWith(color: label),
        secondaryLabelStyle: text.bodyMedium?.copyWith(color: accentText),
        pressElevation: 0,
        elevation: 0,
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : accentText,
          ),
          // Ink splash is disabled on iOS, so the pressed state needs an
          // explicit Apple-style tint highlight on touch-down.
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? accent.withValues(alpha: 0.14)
                : states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.focused)
                    ? accent.withValues(alpha: 0.06)
                    : null,
          ),
          textStyle: WidgetStatePropertyAll(plainTextStyle),
          shape: WidgetStatePropertyAll(superellipseControls),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: buttonStyle(background: accent, foreground: onAccent),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: buttonStyle(
          background: cardSurface,
          foreground: accentText,
          elevation: 1,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle(
          background: Colors.transparent,
          foreground: accentText,
          side: BorderSide(color: accentUi.withValues(alpha: 0.6)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size.square(44)),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : null,
          ),
          // No Material ripple on iOS: a soft circular label tint marks the
          // touch-down state instead.
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? label.withValues(alpha: 0.10)
                : states.contains(WidgetState.hovered) ||
                        states.contains(WidgetState.focused)
                    ? label.withValues(alpha: 0.05)
                    : null,
          ),
          shape: WidgetStatePropertyAll(
            const RoundedSuperellipseBorder(
              borderRadius: BorderRadius.all(Radius.circular(22)),
            ),
          ),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.30),
        selectionHandleColor: accent,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onAccent,
        elevation: 0,
        highlightElevation: 0,
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return design.tertiaryLabel;
          }
          if (states.contains(WidgetState.selected)) return accentUi;
          return design.tertiaryLabel;
        }),
        overlayColor: WidgetStatePropertyAll(
          accent.withValues(alpha: 0.12),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return design.tertiaryFill;
          }
          if (states.contains(WidgetState.selected)) return accent;
          return scheme.surface;
        }),
        checkColor: WidgetStatePropertyAll(onAccent),
        side: BorderSide(color: design.tertiaryLabel, width: 1.5),
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(6)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFFFFFFFF);
          }
          return const Color(0xFFF4F4F4);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return design.fill;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    );
  }
}
