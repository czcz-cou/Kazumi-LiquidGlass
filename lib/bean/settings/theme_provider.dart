import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/settings/color_type.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/theme.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeProvider() {
    _derive();
    _loadSystemSchemes();
  }

  late ThemeMode themeMode;
  late Color seedColor;
  late ThemeData light;
  late ThemeData dark;

  /// Apple-only increased-contrast variants, picked up by
  /// `MaterialApp.highContrastTheme` when the system accessibility setting is
  /// enabled.
  late ThemeData highContrastLight;
  late ThemeData highContrastDark;

  /// Always false when the system offers no palette.
  late bool useDynamicColor;

  /// User preference for Liquid Glass chrome on iOS (defaults to true).
  late bool liquidGlassEnabled;

  ({ColorScheme light, ColorScheme dark})? _systemSchemes;

  ColorScheme? systemScheme(Brightness brightness) =>
      brightness == Brightness.light
      ? _systemSchemes?.light
      : _systemSchemes?.dark;

  /// Returns true if the effective theme is dark mode.
  /// Automatically gets platform brightness when themeMode is ThemeMode.system.
  bool isEffectiveDark() {
    if (themeMode == ThemeMode.dark) return true;
    if (themeMode == ThemeMode.light) return false;
    final platformBrightness =
        SchedulerBinding.instance.platformDispatcher.platformBrightness;
    return platformBrightness == Brightness.dark;
  }

  /// Call after writing an appearance setting.
  void refresh() {
    _derive();
    notifyListeners();
  }

  void _derive() {
    themeMode = switch (GStorage.getSetting(SettingsKeys.themeMode)) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
    final storedColor = GStorage.getSetting(SettingsKeys.themeColor);
    seedColor = storedColor == 'default'
        ? defaultThemeSeed
        : Color(int.parse(storedColor, radix: 16));
    useDynamicColor =
        _systemSchemes != null &&
        GStorage.getSetting(SettingsKeys.useDynamicColor);
    liquidGlassEnabled = GStorage.getSetting(SettingsKeys.liquidGlassEnabled);

    if (isAppleDesignPlatform) {
      // Apple platforms use the iOS HIG design system: UIKit semantic colors
      // (light/dark, normal/increased contrast), the SF Pro type ramp with
      // Dynamic Type, and system-blue as the single accent. The Material
      // OLED override and user seeds are intentionally ignored here.
      final boldText = SchedulerBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .boldText;
      light = _appleTheme(Brightness.light, boldText: boldText);
      dark = _appleTheme(Brightness.dark, boldText: boldText);
      highContrastLight = _appleTheme(
        Brightness.light,
        highContrast: true,
        boldText: boldText,
      );
      highContrastDark = _appleTheme(
        Brightness.dark,
        highContrast: true,
        boldText: boldText,
      );
      return;
    }

    light = _themeOf(Brightness.light);
    final darkTheme = _themeOf(Brightness.dark);
    // Apple dark surfaces are already pure black (#000000 grouped background),
    // and the Material-oriented OLED override rewrites onPrimary to black,
    // which destroys contrast on the Apple theme's filled buttons. Only apply
    // the OLED optimisation to the Material theme.
    dark = GStorage.getSetting(SettingsKeys.oledEnhance)
        ? oledDarkTheme(darkTheme)
        : darkTheme;
    highContrastLight = light;
    highContrastDark = dark;
  }

  ThemeData _appleTheme(
    Brightness brightness, {
    bool highContrast = false,
    bool boldText = false,
  }) {
    return KazumiAppleTheme.build(
      brightness: brightness,
      highContrast: highContrast,
      boldText: boldText,
    ).copyWith(pageTransitionsTheme: pageTransitionsTheme2024);
  }

  ThemeData _themeOf(Brightness brightness) {
    // Non-Apple platforms keep the Material 3 appearance.
    return ThemeData(
      useMaterial3: true,
      fontFamily: GStorage.getSetting(SettingsKeys.useSystemFont)
          ? null
          : customAppFontFamily,
      brightness: brightness,
      colorScheme:
          (useDynamicColor ? systemScheme(brightness) : null) ??
          ColorScheme.fromSeed(seedColor: seedColor, brightness: brightness),
      progressIndicatorTheme: progressIndicatorTheme2024,
      sliderTheme: sliderTheme2024,
      pageTransitionsTheme: pageTransitionsTheme2024,
    );
  }

  Future<void> _loadSystemSchemes() async {
    // Apple themes use UIKit semantic colors and never use dynamic_color;
    // non-Apple platforms keep loading the system palette/accent as before.
    if (isAppleDesignPlatform) return;
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (palette != null) {
        _systemSchemes = (
          light: palette.toColorScheme(),
          dark: palette.toColorScheme(brightness: Brightness.dark),
        );
      } else {
        final accent = await DynamicColorPlugin.getAccentColor();
        if (accent == null) return;
        _systemSchemes = (
          light: ColorScheme.fromSeed(seedColor: accent),
          dark: ColorScheme.fromSeed(
            seedColor: accent,
            brightness: Brightness.dark,
          ),
        );
      }
      refresh();
    } on PlatformException catch (e) {
      KazumiLogger().w('Theme: load system palette failed', error: e);
    }
  }
}
