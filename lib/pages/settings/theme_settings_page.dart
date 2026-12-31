import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/settings/theme_provider.dart';
import 'package:kazumi/bean/settings/color_type.dart';
import 'package:kazumi/bean/settings/settings_dropdown_tile.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';

class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({super.key});

  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  Future<void> _update<T>(SettingKey<T> key, T value) async {
    final provider = context.read<ThemeProvider>();
    await GStorage.putSetting(key, value);
    provider.refresh();
  }

  String _schemeLabel(ThemeProvider provider) {
    if (provider.useDynamicColor) return systemSchemeLabel;
    final seed = provider.seedColor.toARGB32();
    for (final option in themeSeeds) {
      if (option.color.toARGB32() == seed) return option.label;
    }
    return '自定义';
  }

  String get _refreshRateLabel {
    final mode = GStorage.getSetting(SettingsKeys.displayMode) ?? '';
    final rate = RegExp(r'@ (\d+)').firstMatch(mode)?.group(1);
    return rate == null || rate == '0' ? '自动' : '$rate Hz';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThemeProvider>();
    final apple = usesAppleDesign(context);
    final oledEnhance = GStorage.getSetting(SettingsKeys.oledEnhance);
    final liquidGlassEnabled = GStorage.getSetting(
      SettingsKeys.liquidGlassEnabled,
    );
    final useSystemFont = GStorage.getSetting(SettingsKeys.useSystemFont);
    final showWindowButton = GStorage.getSetting(SettingsKeys.showWindowButton);
    final trailingIcon = Icon(
      apple ? CupertinoIcons.chevron_right : Icons.chevron_right_rounded,
    );
    final displayTiles = <Widget>[
      // Apple platforms always render with the system font (SF), so the
      // custom MI Sans toggle is only meaningful on other platforms.
      if (!apple)
        SettingsTile.switchTile(
          onToggle: (value) =>
              _update(SettingsKeys.useSystemFont, value ?? !useSystemFont),
          title: const Text('使用系统字体'),
          description: const Text('关闭后使用 MI Sans'),
          initialValue: useSystemFont,
        ),
      if (Platform.isAndroid)
        SettingsTile(
          onPressed: (_) async {
            await context.pushNamed('/settings/theme/display');
            if (mounted) setState(() {});
          },
          title: const Text('屏幕帧率'),
          value: Text(_refreshRateLabel),
          trailing: trailingIcon,
        ),
      if (isDesktop())
        SettingsTile.switchTile(
          onToggle: (value) async {
            await GStorage.putSetting(
              SettingsKeys.showWindowButton,
              value ?? !showWindowButton,
            );
            if (mounted) setState(() {});
          },
          title: const Text('使用系统标题栏'),
          description: const Text('重启应用生效'),
          initialValue: showWindowButton,
        ),
    ];
    return SettingsListPage(
      title: '外观',
      sections: [
        SettingsSection(
          tiles: [
            SettingsDropdownTile<String>(
              title: const Text('深色模式'),
              value: GStorage.getSetting(SettingsKeys.themeMode),
              fallbackLabel: '跟随系统',
              options: const {'system': '跟随系统', 'light': '浅色', 'dark': '深色'},
              onChanged: (value) => _update(SettingsKeys.themeMode, value),
            ),
            // Apple dark surfaces are already pure black, and the Material OLED
            // override breaks Apple button contrast, so the switch is only
            // offered on Material platforms.
            if (!isAppleDesignPlatform)
              SettingsTile.switchTile(
                onToggle: (value) =>
                    _update(SettingsKeys.oledEnhance, value ?? !oledEnhance),
                title: const Text('OLED 优化'),
                description: const Text('深色模式下使用纯黑背景'),
                initialValue: oledEnhance,
              ),
            // iOS hides the multi-colour scheme picker: Apple platforms always
            // use the single system accent (system blue) and semantic colors.
            if (!isAppleDesignPlatform)
              SettingsTile(
                onPressed: (_) => context.pushNamed('/settings/theme/color'),
                title: const Text('配色方案'),
                value: Text(_schemeLabel(provider)),
                trailing: trailingIcon,
              ),
            // Liquid Glass is iOS-only chrome: macOS shares the Apple design
            // language but does not render glass surfaces, so the switch is
            // offered where it actually takes effect.
            if (Platform.isIOS)
              SettingsTile.switchTile(
                onToggle: (value) => _update(
                  SettingsKeys.liquidGlassEnabled,
                  value ?? !liquidGlassEnabled,
                ),
                title: const Text('Liquid Glass 效果'),
                description: const Text('关闭后使用不透明界面，需重启页面生效'),
                initialValue: liquidGlassEnabled,
              ),
          ],
        ),
        if (displayTiles.isNotEmpty)
          SettingsSection(title: const Text('显示'), tiles: displayTiles),
      ],
    );
  }
}
