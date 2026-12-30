import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/network_mirror_settings.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/services/network/proxy_manager.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';

class ProxySettingsPage extends StatefulWidget {
  const ProxySettingsPage({super.key});

  @override
  State<ProxySettingsPage> createState() => _ProxySettingsPageState();
}

class _ProxySettingsPageState extends State<ProxySettingsPage> {
  Future<void> _setProxyEnabled(bool value) async {
    if (value && !GStorage.getSetting(SettingsKeys.proxyConfigured)) {
      KazumiDialog.showToast(message: '请先在代理配置中完成测试');
      return;
    }
    await GStorage.putSetting(SettingsKeys.proxyEnable, value);
    if (value) {
      ProxyManager.applyProxy();
    } else {
      ProxyManager.clearProxy();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final proxyEnabled = GStorage.getSetting(SettingsKeys.proxyEnable);
    return SettingsListPage(
      title: '网络',
      sections: [
        const NetworkMirrorSettings(),
        SettingsSection(
          title: const Text('代理'),
          tiles: [
            SettingsTile.switchTile(
              onToggle: (value) => _setProxyEnabled(value ?? !proxyEnabled),
              title: const Text('启用代理'),
              initialValue: proxyEnabled,
            ),
            SettingsTile(
              onPressed: (_) async {
                await context.pushNamed('/settings/proxy/editor');
                if (mounted) setState(() {});
              },
              title: const Text('代理配置'),
              value: Text(
                GStorage.getSetting(SettingsKeys.proxyConfigured)
                    ? '已配置'
                    : '未配置',
              ),
              trailing: _adaptiveTrailingChevron(context),
            ),
          ],
        ),
      ],
    );
  }
}

Widget _adaptiveTrailingChevron(BuildContext context) {
  final apple = usesAppleDesign(context);
  return Icon(
    apple ? CupertinoIcons.chevron_right : Icons.chevron_right_rounded,
    size: apple ? 16 : 24,
    color: apple ? KazumiDesignTokens.of(context).tertiaryLabel : null,
  );
}
