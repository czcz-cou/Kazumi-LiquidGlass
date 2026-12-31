import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show ColorScheme;
import 'package:flutter/services.dart';

/// One fully resolved set of Apple semantic (dynamic) colors.
///
/// A set is created for each combination of light/dark appearance and
/// normal/increased contrast. On iOS the values come from UIKit itself
/// (`UIColor.resolvedColor(with:)`), so they always match the running OS,
/// including its high-contrast variants. The fallback mirrors Flutter's
/// [CupertinoColors] dynamic colors for tests and non-iOS hosts.
@immutable
class AppleColorSet {
  const AppleColorSet(this._colors);

  final Map<String, Color> _colors;

  Color _c(String key) => _colors[key]!;

  bool get isComplete => keys.every(_colors.containsKey);

  static const List<String> keys = <String>[
    'label',
    'secondaryLabel',
    'tertiaryLabel',
    'quaternaryLabel',
    'placeholderText',
    'separator',
    'opaqueSeparator',
    'link',
    'systemBackground',
    'secondarySystemBackground',
    'tertiarySystemBackground',
    'systemGroupedBackground',
    'secondarySystemGroupedBackground',
    'tertiarySystemGroupedBackground',
    'systemFill',
    'secondarySystemFill',
    'tertiarySystemFill',
    'quaternarySystemFill',
    'systemRed',
    'systemOrange',
    'systemYellow',
    'systemGreen',
    'systemMint',
    'systemTeal',
    'systemCyan',
    'systemBlue',
    'systemIndigo',
    'systemPurple',
    'systemPink',
    'systemBrown',
    'systemGray',
    'systemGray2',
    'systemGray3',
    'systemGray4',
    'systemGray5',
    'systemGray6',
  ];

  // Foreground semantics.
  Color get label => _c('label');
  Color get secondaryLabel => _c('secondaryLabel');
  Color get tertiaryLabel => _c('tertiaryLabel');
  Color get quaternaryLabel => _c('quaternaryLabel');
  Color get placeholderText => _c('placeholderText');
  Color get separator => _c('separator');
  Color get opaqueSeparator => _c('opaqueSeparator');
  Color get link => _c('link');

  // Background semantics.
  Color get systemBackground => _c('systemBackground');
  Color get secondarySystemBackground => _c('secondarySystemBackground');
  Color get tertiarySystemBackground => _c('tertiarySystemBackground');
  Color get systemGroupedBackground => _c('systemGroupedBackground');
  Color get secondarySystemGroupedBackground =>
      _c('secondarySystemGroupedBackground');
  Color get tertiarySystemGroupedBackground =>
      _c('tertiarySystemGroupedBackground');

  // Fill semantics.
  Color get systemFill => _c('systemFill');
  Color get secondarySystemFill => _c('secondarySystemFill');
  Color get tertiarySystemFill => _c('tertiarySystemFill');
  Color get quaternarySystemFill => _c('quaternarySystemFill');

  // System accents and grays.
  Color get systemRed => _c('systemRed');
  Color get systemOrange => _c('systemOrange');
  Color get systemYellow => _c('systemYellow');
  Color get systemGreen => _c('systemGreen');
  Color get systemMint => _c('systemMint');
  Color get systemTeal => _c('systemTeal');
  Color get systemCyan => _c('systemCyan');
  Color get systemBlue => _c('systemBlue');
  Color get systemIndigo => _c('systemIndigo');
  Color get systemPurple => _c('systemPurple');
  Color get systemPink => _c('systemPink');
  Color get systemBrown => _c('systemBrown');
  Color get systemGray => _c('systemGray');
  Color get systemGray2 => _c('systemGray2');
  Color get systemGray3 => _c('systemGray3');
  Color get systemGray4 => _c('systemGray4');
  Color get systemGray5 => _c('systemGray5');
  Color get systemGray6 => _c('systemGray6');

  /// Picks one of Flutter's four-state [CupertinoColors] values. Used when
  /// the native channel is unavailable (tests, macOS, Web).
  factory AppleColorSet.fromCupertino({
    required bool dark,
    required bool highContrast,
  }) {
    Color pick(CupertinoDynamicColor color) {
      if (dark) {
        return highContrast ? color.darkHighContrastColor : color.darkColor;
      }
      return highContrast ? color.highContrastColor : color.color;
    }

    return AppleColorSet(<String, Color>{
      'label': pick(CupertinoColors.label),
      'secondaryLabel': pick(CupertinoColors.secondaryLabel),
      'tertiaryLabel': pick(CupertinoColors.tertiaryLabel),
      'quaternaryLabel': pick(CupertinoColors.quaternaryLabel),
      'placeholderText': pick(CupertinoColors.placeholderText),
      'separator': pick(CupertinoColors.separator),
      'opaqueSeparator': pick(CupertinoColors.opaqueSeparator),
      'link': pick(CupertinoColors.link),
      'systemBackground': pick(CupertinoColors.systemBackground),
      'secondarySystemBackground': pick(
        CupertinoColors.secondarySystemBackground,
      ),
      'tertiarySystemBackground': pick(
        CupertinoColors.tertiarySystemBackground,
      ),
      'systemGroupedBackground': pick(CupertinoColors.systemGroupedBackground),
      'secondarySystemGroupedBackground': pick(
        CupertinoColors.secondarySystemGroupedBackground,
      ),
      'tertiarySystemGroupedBackground': pick(
        CupertinoColors.tertiarySystemGroupedBackground,
      ),
      'systemFill': pick(CupertinoColors.systemFill),
      'secondarySystemFill': pick(CupertinoColors.secondarySystemFill),
      'tertiarySystemFill': pick(CupertinoColors.tertiarySystemFill),
      'quaternarySystemFill': pick(CupertinoColors.quaternarySystemFill),
      'systemRed': pick(CupertinoColors.systemRed),
      'systemOrange': pick(CupertinoColors.systemOrange),
      'systemYellow': pick(CupertinoColors.systemYellow),
      'systemGreen': pick(CupertinoColors.systemGreen),
      'systemMint': pick(CupertinoColors.systemMint),
      'systemTeal': pick(CupertinoColors.systemTeal),
      'systemCyan': pick(CupertinoColors.systemCyan),
      'systemBlue': pick(CupertinoColors.systemBlue),
      'systemIndigo': pick(CupertinoColors.systemIndigo),
      'systemPurple': pick(CupertinoColors.systemPurple),
      'systemPink': pick(CupertinoColors.systemPink),
      'systemBrown': pick(CupertinoColors.systemBrown),
      'systemGray': pick(CupertinoColors.systemGrey),
      'systemGray2': pick(CupertinoColors.systemGrey2),
      'systemGray3': pick(CupertinoColors.systemGrey3),
      'systemGray4': pick(CupertinoColors.systemGrey4),
      'systemGray5': pick(CupertinoColors.systemGrey5),
      'systemGray6': pick(CupertinoColors.systemGrey6),
    });
  }

  /// Parses one state map returned by the native `kazumi/system_colors`
  /// channel. Values are ARGB integers.
  factory AppleColorSet.fromChannelMap(Map<Object?, Object?> raw) {
    return AppleColorSet(<String, Color>{
      for (final key in keys)
        key: Color(switch (raw[key]) {
          final num value => value.toInt(),
          _ => throw FormatException('system_colors: missing "$key"'),
        }),
    });
  }

  /// Synthesizes a palette from a Material [ColorScheme] so shared widgets can
  /// still read [KazumiDesignTokens] fields on non-Apple platforms.
  factory AppleColorSet.fromColorScheme(
    ColorScheme scheme,
    Color scaffoldBackground,
  ) {
    final label = scheme.onSurface;
    final secondary = scheme.onSurfaceVariant;
    final card = scheme.surfaceContainerLow;
    final high = scheme.surfaceContainerHigh;
    final primary = scheme.primary;
    return AppleColorSet(<String, Color>{
      'label': label,
      'secondaryLabel': secondary,
      'tertiaryLabel': secondary.withValues(alpha: 0.7),
      'quaternaryLabel': secondary.withValues(alpha: 0.5),
      'placeholderText': secondary.withValues(alpha: 0.5),
      'separator': scheme.outlineVariant,
      'opaqueSeparator': scheme.outline,
      'link': primary,
      'systemBackground': scaffoldBackground,
      'secondarySystemBackground': scheme.surfaceContainerLow,
      'tertiarySystemBackground': high,
      'systemGroupedBackground': scaffoldBackground,
      'secondarySystemGroupedBackground': card,
      'tertiarySystemGroupedBackground': high,
      'systemFill': scheme.surfaceContainerHighest,
      'secondarySystemFill': scheme.surfaceContainerHigh,
      'tertiarySystemFill': scheme.surfaceContainer,
      'quaternarySystemFill': scheme.surfaceContainerLow,
      for (final accent in const <String>[
        'systemRed',
        'systemOrange',
        'systemYellow',
        'systemGreen',
        'systemMint',
        'systemTeal',
        'systemCyan',
        'systemBlue',
        'systemIndigo',
        'systemPurple',
        'systemPink',
        'systemBrown',
      ])
        accent: primary,
      for (final gray in const <String>[
        'systemGray',
        'systemGray2',
        'systemGray3',
        'systemGray4',
        'systemGray5',
        'systemGray6',
      ])
        gray: secondary,
    });
  }

  static AppleColorSet lerp(AppleColorSet a, AppleColorSet b, double t) {
    return AppleColorSet(<String, Color>{
      for (final key in keys) key: Color.lerp(a._c(key), b._c(key), t)!,
    });
  }
}

/// The four system palette states reported by UIKit.
@immutable
class AppleSystemPalette {
  const AppleSystemPalette({
    required this.light,
    required this.dark,
    required this.lightHighContrast,
    required this.darkHighContrast,
  });

  final AppleColorSet light;
  final AppleColorSet dark;
  final AppleColorSet lightHighContrast;
  final AppleColorSet darkHighContrast;

  AppleColorSet resolve(Brightness brightness, {bool highContrast = false}) {
    final isDark = brightness == Brightness.dark;
    if (highContrast) {
      return isDark ? darkHighContrast : lightHighContrast;
    }
    return isDark ? dark : light;
  }

  factory AppleSystemPalette.fallback() => AppleSystemPalette(
    light: AppleColorSet.fromCupertino(dark: false, highContrast: false),
    dark: AppleColorSet.fromCupertino(dark: true, highContrast: false),
    lightHighContrast: AppleColorSet.fromCupertino(
      dark: false,
      highContrast: true,
    ),
    darkHighContrast: AppleColorSet.fromCupertino(
      dark: true,
      highContrast: true,
    ),
  );

  static const MethodChannel _channel = MethodChannel(
    'com.predidit.kazumi/system_colors',
  );

  static AppleSystemPalette _current = AppleSystemPalette.fallback();

  /// Active palette. Falls back to Flutter's Cupertino dynamic colors when
  /// the native side is not reachable.
  static AppleSystemPalette get current => _current;

  /// Reads the resolved `UIColor` system colors from the iOS host. Call once
  /// before `runApp`; failures keep the fallback palette.
  static Future<void> load() async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      final raw = await _channel
          .invokeMethod<Object?>('getColors')
          .timeout(const Duration(milliseconds: 800));
      if (raw is! Map) return;
      AppleColorSet parse(Object? state) {
        if (state is! Map) {
          throw const FormatException('system_colors: incomplete state');
        }
        final colors = AppleColorSet.fromChannelMap(state);
        if (!colors.isComplete) {
          throw const FormatException('system_colors: missing token');
        }
        return colors;
      }

      _current = AppleSystemPalette(
        light: parse(raw['light']),
        dark: parse(raw['dark']),
        lightHighContrast: parse(raw['lightHighContrast']),
        darkHighContrast: parse(raw['darkHighContrast']),
      );
    } catch (_) {
      // MissingPluginException / PlatformException / timeout: keep fallback.
    }
  }

  @visibleForTesting
  static void debugOverride(AppleSystemPalette? palette) {
    _current = palette ?? AppleSystemPalette.fallback();
  }
}
