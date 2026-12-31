import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:kazumi/utils/system_colors.dart';

export 'package:kazumi/utils/system_colors.dart'
    show AppleColorSet, AppleSystemPalette;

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

/// WCAG 2.1 contrast ratio between two opaque colors.
double appleContrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Text color that stays legible on top of [background].
Color appleContrastingColor(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? const Color(0xFFFFFFFF)
    : const Color(0xFF000000);

/// Apple's SF Pro text styles (HIG Typography, default "Large" Dynamic Type
/// sizes).
///
/// Sizes, line heights and tracking mirror UIKit's text styles. Widgets that
/// need a specific SF style read these directly instead of hard-coding sizes;
/// scaling still comes from the ambient [MediaQuery] text scaler, so every
/// style participates in Dynamic Type.
abstract final class AppleTextStyles {
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    height: 41 / 34,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle largeTitleEmphasized = TextStyle(
    fontSize: 34,
    height: 41 / 34,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.36,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.35,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    height: 25 / 20,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.38,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle title3Emphasized = TextStyle(
    fontSize: 20,
    height: 25 / 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.38,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle headline = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle body = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.41,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle bodyEmphasized = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle callout = TextStyle(
    fontSize: 16,
    height: 21 / 16,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.32,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle subheadline = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.24,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle subheadlineEmphasized = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.24,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle subheadlineMedium = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.24,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.08,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle footnoteMedium = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.08,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle caption1 = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const TextStyle caption2 = TextStyle(
    fontSize: 11,
    height: 13 / 11,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.07,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

/// Apple's SF Pro ramp mapped onto Material's [TextTheme] slots.
///
/// [boldText] mirrors the iOS "Bold Text" accessibility setting (emphasized
/// weights bump one step); sizes stay untouched so Dynamic Type still scales
/// them from the ambient text scaler.
TextTheme appleTextTheme({bool boldText = false}) {
  TextStyle styleOf(TextStyle base) {
    if (!boldText) return base;
    final weight = base.fontWeight ?? FontWeight.w400;
    final bumped = switch (weight) {
      FontWeight.w400 || FontWeight.w500 => FontWeight.w600,
      FontWeight.w600 => FontWeight.w700,
      _ => weight,
    };
    return base.copyWith(fontWeight: bumped);
  }

  return TextTheme(
    displayLarge: styleOf(AppleTextStyles.largeTitleEmphasized),
    displayMedium: styleOf(AppleTextStyles.title1),
    displaySmall: styleOf(AppleTextStyles.title2),
    headlineLarge: styleOf(AppleTextStyles.title2),
    headlineMedium: styleOf(AppleTextStyles.title3Emphasized),
    headlineSmall: styleOf(AppleTextStyles.title3Emphasized),
    titleLarge: styleOf(AppleTextStyles.headline),
    titleMedium: styleOf(AppleTextStyles.headline),
    titleSmall: styleOf(AppleTextStyles.subheadlineEmphasized),
    bodyLarge: styleOf(AppleTextStyles.body),
    bodyMedium: styleOf(AppleTextStyles.subheadline),
    bodySmall: styleOf(AppleTextStyles.footnote),
    labelLarge: styleOf(AppleTextStyles.bodyEmphasized),
    labelMedium: styleOf(AppleTextStyles.subheadlineMedium),
    labelSmall: styleOf(AppleTextStyles.footnoteMedium),
  );
}

/// Semantic design tokens shared by Kazumi's Apple-styled widgets.
///
/// Every colour is read from [AppleColorSet] (iOS semantic dynamic colours),
/// so light mode, dark mode and increased contrast come from one palette
/// instead of per-widget hex values.
///
/// On non-Apple platforms [KazumiDesignTokens.of] derives fallback values from
/// the Material [ColorScheme], so widgets can always read tokens.
@immutable
class KazumiDesignTokens extends ThemeExtension<KazumiDesignTokens> {
  const KazumiDesignTokens({
    required this.apple,
    required this.palette,
    this.pageInset = 16,
    this.sectionSpacing = 28,
    this.cardRadius = 16,
    this.controlRadius = 14,
    this.sheetRadius = 32,
  });

  /// Kazumi's Apple design tokens for [brightness] via the active system
  /// palette (UIKit colors on iOS, Cupertino fallback elsewhere).
  factory KazumiDesignTokens.apple({
    required Brightness brightness,
    bool highContrast = false,
  }) => KazumiDesignTokens(
    apple: true,
    palette: AppleSystemPalette.current.resolve(
      brightness,
      highContrast: highContrast,
    ),
  );

  final bool apple;
  final AppleColorSet palette;

  // Foreground semantics.
  Color get label => palette.label;
  Color get secondaryLabel => palette.secondaryLabel;
  Color get tertiaryLabel => palette.tertiaryLabel;
  Color get quaternaryLabel => palette.quaternaryLabel;
  Color get placeholderText => palette.placeholderText;
  Color get separator => palette.separator;
  Color get opaqueSeparator => palette.opaqueSeparator;
  Color get link => palette.link;

  // Background semantics.
  Color get groupedBackground => palette.systemGroupedBackground;
  Color get cardBackground => palette.secondarySystemGroupedBackground;
  Color get systemBackground => palette.systemBackground;
  Color get secondarySystemBackground => palette.secondarySystemBackground;
  Color get tertiarySystemBackground => palette.tertiarySystemBackground;
  Color get tertiaryGroupedBackground =>
      palette.tertiarySystemGroupedBackground;

  // Fill semantics.
  Color get fill => palette.systemFill;
  Color get secondaryFill => palette.secondarySystemFill;
  Color get tertiaryFill => palette.tertiarySystemFill;
  Color get quaternaryFill => palette.quaternarySystemFill;

  /// The single accent colour of the Apple design language.
  Color get accent => palette.systemBlue;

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
      palette: AppleColorSet.fromColorScheme(
        scheme,
        theme.scaffoldBackgroundColor,
      ),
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
    AppleColorSet? palette,
    double? pageInset,
    double? sectionSpacing,
    double? cardRadius,
    double? controlRadius,
    double? sheetRadius,
  }) {
    return KazumiDesignTokens(
      apple: apple ?? this.apple,
      palette: palette ?? this.palette,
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
      palette: AppleColorSet.lerp(palette, other.palette, t),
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

  static ColorScheme _colorScheme(Brightness brightness, AppleColorSet c) {
    final dark = brightness == Brightness.dark;
    final resolvedAccent = c.systemBlue;
    final onAccent = appleContrastingColor(resolvedAccent);
    final card = c.secondarySystemGroupedBackground;
    final accentSoft = Color.alphaBlend(
      resolvedAccent.withValues(alpha: dark ? 0.24 : 0.14),
      card,
    );
    final error = c.systemRed;
    return ColorScheme(
      brightness: brightness,
      primary: resolvedAccent,
      onPrimary: onAccent,
      primaryContainer: accentSoft,
      onPrimaryContainer: c.label,
      secondary: resolvedAccent,
      onSecondary: onAccent,
      secondaryContainer: accentSoft,
      onSecondaryContainer: c.label,
      tertiary: resolvedAccent,
      onTertiary: onAccent,
      tertiaryContainer: accentSoft,
      onTertiaryContainer: c.label,
      error: error,
      onError: appleContrastingColor(error),
      errorContainer: Color.alphaBlend(
        error.withValues(alpha: dark ? 0.22 : 0.14),
        card,
      ),
      onErrorContainer: error,
      surface: card,
      onSurface: c.label,
      onSurfaceVariant: c.secondaryLabel,
      surfaceDim: dark ? c.systemBackground : c.systemGray5,
      surfaceBright: c.tertiarySystemBackground,
      surfaceContainerLowest: c.systemBackground,
      surfaceContainerLow: card,
      surfaceContainer: dark ? c.secondarySystemBackground : c.systemGray6,
      surfaceContainerHigh: dark ? c.tertiarySystemBackground : c.systemGray5,
      surfaceContainerHighest: dark ? c.systemGray4 : c.systemGray5,
      outline: c.opaqueSeparator,
      outlineVariant: c.separator,
      surfaceTint: Colors.transparent,
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface: c.label,
      onInverseSurface: c.systemBackground,
      inversePrimary: resolvedAccent,
    );
  }

  /// Resolves the Apple [ColorScheme] without building a full [ThemeData]
  /// (used by theme previews).
  static ColorScheme colorSchemeFor({
    required Brightness brightness,
    bool highContrast = false,
  }) {
    final palette = AppleSystemPalette.current.resolve(
      brightness,
      highContrast: highContrast,
    );
    return _colorScheme(brightness, palette);
  }

  static ThemeData build({
    required Brightness brightness,
    bool highContrast = false,
    bool boldText = false,
  }) {
    final dark = brightness == Brightness.dark;
    final palette = AppleSystemPalette.current.resolve(
      brightness,
      highContrast: highContrast,
    );
    final accent = palette.systemBlue;
    final scheme = _colorScheme(brightness, palette);
    final label = palette.label;
    final text = appleTextTheme(
      boldText: boldText,
    ).apply(bodyColor: label, displayColor: label);
    final design = KazumiDesignTokens(apple: true, palette: palette);
    final onAccent = scheme.onPrimary;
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
    }) => ButtonStyle(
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
      elevation: elevation == 0 ? null : WidgetStatePropertyAll(elevation),
      textStyle: WidgetStatePropertyAll(buttonTextStyle),
      shape: WidgetStatePropertyAll(superellipseControls),
      visualDensity: VisualDensity.standard,
    );

    final cardSurface = design.cardBackground;
    final alertSurface = palette.tertiarySystemBackground;
    // Toast surfaces are UIKit-like dark HUDs in light mode and elevated
    // tertiary surfaces in dark mode; text flips to stay legible.
    final toastSurface = dark
        ? palette.tertiarySystemBackground
        : palette.label;
    final toastForeground = dark ? palette.label : palette.systemBackground;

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
        primaryColor: accent,
        primaryContrastingColor: appleContrastingColor(accent),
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
        iconTheme: IconThemeData(color: accent, size: 24),
        actionsIconTheme: IconThemeData(color: accent, size: 24),
      ),
      dividerTheme: DividerThemeData(color: design.separator, thickness: 0.5),
      listTileTheme: ListTileThemeData(
        iconColor: accent,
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
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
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
        backgroundColor: toastSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: toastForeground),
        actionTextColor: accent,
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
        inactiveTrackColor: dark ? palette.systemGray4 : palette.systemGray5,
        // The knob is the physical slider thumb: white in both appearances,
        // as in UIKit.
        thumbColor: Colors.white,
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
          color: toastSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: text.bodySmall?.copyWith(
          color: toastForeground,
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
        floatingLabelStyle: text.bodyMedium?.copyWith(color: accent),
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
          borderSide: BorderSide(color: accent, width: 1.5),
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
        shape: const StadiumBorder(side: BorderSide.none),
        labelStyle: text.bodyMedium?.copyWith(color: label),
        secondaryLabelStyle: text.bodyMedium?.copyWith(color: accent),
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
                : accent,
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
          foreground: accent,
          elevation: 1,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle(
          background: Colors.transparent,
          foreground: accent,
          side: BorderSide(color: accent.withValues(alpha: 0.6)),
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
          if (states.contains(WidgetState.selected)) return accent;
          return design.tertiaryLabel;
        }),
        overlayColor: WidgetStatePropertyAll(accent.withValues(alpha: 0.12)),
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
        // UISwitch's thumb stays white in both appearances.
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return design.fill;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    );
  }
}
