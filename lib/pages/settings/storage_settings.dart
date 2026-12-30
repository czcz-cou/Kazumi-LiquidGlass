import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/services/storage/image_cache_service.dart';
import 'package:kazumi/utils/apple_design.dart';

class StorageSettingsPage extends StatefulWidget {
  const StorageSettingsPage({super.key});

  @override
  State<StorageSettingsPage> createState() => _StorageSettingsPageState();
}

class _StorageSettingsPageState extends State<StorageSettingsPage> {
  final _cache = ImageCacheService();
  late Future<int> _cacheSize = _cache.sizeInBytes();
  bool _clearing = false;

  void _refreshSize() => setState(() => _cacheSize = _cache.sizeInBytes());

  void _message(String message) {
    KazumiDialog.showToast(context: context, message: message);
  }

  Future<void> _confirmClear() async {
    if (_clearing) return;
    final confirmed = await KazumiDialog.show<bool>(
      context: context,
      builder: (context) => KazumiAlertDialog(
        icon: usesAppleDesign(context)
            ? CupertinoIcons.trash
            : Icons.cleaning_services_rounded,
        title: '清除图片缓存？',
        message: '图片会在下次加载时重新下载。视频、记录和设置不会删除。',
        actions: [
          KazumiAlertAction(
            label: '取消',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          KazumiAlertAction(
            label: '清除缓存',
            isDefault: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _clearing = true);
    try {
      await _cache.clear();
      if (!mounted) return;
      _message('图片缓存已清除');
      _refreshSize();
    } catch (_) {
      if (mounted) _message('清除失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  String _cacheDescription(AsyncSnapshot<int> snapshot) {
    if (_clearing) return '正在清除…';
    if (snapshot.connectionState != ConnectionState.done) return '正在统计…';
    if (snapshot.hasError) return '统计失败';
    return '${(snapshot.requireData / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: _cacheSize,
        builder: (context, snapshot) {
          final ready =
              snapshot.connectionState == ConnectionState.done && !_clearing;
          return SettingsListPage(title: '存储与日志', sections: [
            SettingsSection(tiles: [
              SettingsTile(
                title: const Text('清除图片缓存'),
                value: Text(_cacheDescription(snapshot)),
                enabled: ready,
                onPressed: (_) => _confirmClear(),
                trailing: ready && snapshot.hasError
                    ? IconButton(
                        tooltip: '重新统计',
                        onPressed: _refreshSize,
                        icon: Icon(usesAppleDesign(context)
                            ? CupertinoIcons.refresh
                            : Icons.refresh_rounded),
                      )
                    : null,
              ),
              SettingsTile(
                title: const Text('错误日志'),
                trailing: _adaptiveTrailingChevron(context),
                onPressed: (_) => context.pushNamed('/settings/storage/logs'),
              ),
            ]),
          ]);
        },
      );
}

Widget _adaptiveTrailingChevron(BuildContext context) {
  final apple = usesAppleDesign(context);
  return Icon(
    apple ? CupertinoIcons.chevron_right : Icons.chevron_right_rounded,
    size: apple ? 16 : 24,
    color: apple ? KazumiDesignTokens.of(context).tertiaryLabel : null,
  );
}
