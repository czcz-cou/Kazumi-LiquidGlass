import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/destructive_confirm_dialog.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/plugins/plugins.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/request/config/api_endpoints.dart';
import 'package:kazumi/services/plugin/plugin_import_parser.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/encoding.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

Future<bool> confirmRuleDeletion(BuildContext context, Set<String> names) =>
    showDestructiveConfirmDialog(
      context,
      title: names.length == 1 ? '删除这条规则？' : '删除 ${names.length} 条规则？',
      icon: KazumiIcons.deleteOutlineRounded.resolve(context),
      message: names.take(5).join('、') + (names.length > 5 ? ' 等' : ''),
      cancelLabel: '保留',
      confirmLabel: '删除',
    );

Future<bool> confirmRuleOverwrite(BuildContext context, String name) =>
    showDestructiveConfirmDialog(
      context,
      title: '覆盖同名规则？',
      icon: KazumiIcons.fileCopyOutlined.resolve(context),
      message: '已有规则「$name」将被替换。',
      confirmLabel: '覆盖',
    );

Future<void> showRuleShareDialog(BuildContext context, Plugin plugin) async {
  final link = jsonToKazumiBase64(jsonEncode(plugin.toJson()));
  await KazumiDialog.show<void>(
    context: context,
    builder: (context) => _RuleDialog(
      title: '分享规则',
      icon: usesAppleDesign(context)
          ? CupertinoIcons.square_arrow_up
          : KazumiIcons.iosShareRounded.resolve(context),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(plugin.name, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('复制规则链接，对方可在「添加规则」中从剪贴板导入。'),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16)),
            constraints: const BoxConstraints(maxHeight: 180),
            child: SingleChildScrollView(
              child: SelectableText(link,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontFamily: 'monospace')),
            ),
          ),
        ],
      ),
      actions: [
        KazumiAlertAction(
            label: '关闭',
            onPressed: () => Navigator.of(context).pop()),
        KazumiAlertAction(
          label: '复制链接',
          isDefault: true,
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: link));
              if (!context.mounted) return;
              KazumiDialog.dismiss(context: context);
              KazumiDialog.showToast(message: '规则链接已复制');
            } catch (_) {
              if (context.mounted) {
                KazumiDialog.showToast(
                    context: context, message: '复制失败，请重试');
              }
            }
          },
        ),
      ],
    ),
  );
}

Future<void> showRuleImportDialog(
  BuildContext context,
  PluginsController controller, {
  String initialValue = '',
}) =>
    KazumiDialog.show<void>(
      context: context,
      clickMaskDismiss: false,
      builder: (context) =>
          _RuleImportDialog(controller: controller, initialValue: initialValue),
    );

class _RuleImportDialog extends StatefulWidget {
  const _RuleImportDialog(
      {required this.controller, required this.initialValue});
  final PluginsController controller;
  final String initialValue;

  @override
  State<_RuleImportDialog> createState() => _RuleImportDialogState();
}

class _RuleImportDialogState extends State<_RuleImportDialog> {
  late final _text = TextEditingController(text: widget.initialValue);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_saving) return;
    final result = PluginImportParser.parse(_text.text);
    if (result.plugins.isEmpty) {
      setState(() => _error = result.failures.isEmpty
          ? '没有识别到规则，请粘贴规则链接或 JSON。'
          : result.failures.first);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.updatePlugins(result.plugins);
      if (!mounted) return;
      KazumiDialog.dismiss(context: context);
      KazumiDialog.showToast(
          message: '已导入 ${result.plugins.length} 条规则'
              '，跳过重复 ${result.duplicateCount} 条，失败 ${result.failureCount} 条');
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存失败，内容已保留，请重试。';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: _RuleDialog(
          title: '导入规则',
          icon: usesAppleDesign(context)
              ? CupertinoIcons.doc_plaintext
              : KazumiIcons.contentPasteGoRounded.resolve(context),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('支持多条 kazumi:// 链接、单条 JSON 或 JSON 数组。同名规则会被替换。'),
              const SizedBox(height: 20),
              _RuleTextField(
                controller: _text,
                enabled: !_saving,
                minLines: 4,
                maxLines: 8,
                label: '规则内容',
                hint: '在这里粘贴规则链接或 JSON',
                errorText: _error,
                errorMaxLines: 4,
                onChanged: (_) => setState(() => _error = null),
              ),
            ],
          ),
          actions: [
            KazumiAlertAction(
              label: '取消',
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
            KazumiAlertAction(
              label: _saving ? '正在导入' : '导入规则',
              isDefault: true,
              enabled: !_saving && _text.text.trim().isNotEmpty,
              onPressed: _import,
            ),
          ],
        ),
      );
}

Future<void> showRuleRepositoryDialog(
        BuildContext context, PluginsController controller) =>
    KazumiDialog.show<void>(
      context: context,
      builder: (context) => _RuleRepositoryDialog(controller: controller),
    );

class _RuleRepositoryDialog extends StatefulWidget {
  const _RuleRepositoryDialog({required this.controller});
  final PluginsController controller;

  @override
  State<_RuleRepositoryDialog> createState() => _RuleRepositoryDialogState();
}

class _RuleRepositoryDialogState extends State<_RuleRepositoryDialog> {
  late final _text =
      TextEditingController(text: widget.controller.ruleRepository);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    late final bool changed;
    try {
      changed = await widget.controller.setRuleRepository(_text.text);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return;
    } catch (_) {
      if (mounted) setState(() => _error = '保存失败，请重试。');
      return;
    }
    if (!mounted) return;
    KazumiDialog.dismiss(context: context);
    if (changed) {
      KazumiDialog.showToast(
          message: widget.controller.ruleRepository.isEmpty
              ? '已恢复默认规则仓库'
              : '已切换规则仓库');
    }
  }

  @override
  Widget build(BuildContext context) => _RuleDialog(
        title: '规则仓库地址',
        icon: usesAppleDesign(context)
            ? CupertinoIcons.link
            : KazumiIcons.linkRounded.resolve(context),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('仅添加信任的仓库，第三方规则可以访问任意网站并执行脚本。'),
            const SizedBox(height: 20),
            _RuleTextField(
              controller: _text,
              autofocus: true,
              keyboardType: TextInputType.url,
              label: '仓库地址',
              hint: ApiEndpoints.pluginShop,
              helperText: '填写 index.json 所在目录，留空使用默认仓库',
              errorText: _error,
              errorMaxLines: 2,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
        actions: [
          KazumiAlertAction(
              label: '取消',
              onPressed: () => Navigator.of(context).pop()),
          KazumiAlertAction(
              label: '保存',
              isDefault: true,
              onPressed: _save,
          ),
        ],
      );
}

class _RuleDialog extends StatelessWidget {
  const _RuleDialog({
    required this.title,
    required this.icon,
    required this.content,
    required this.actions,
  });

  final String title;
  final IconData icon;
  final Widget content;
  final List<KazumiAlertAction> actions;

  @override
  Widget build(BuildContext context) {
    return KazumiAlertDialog(
      icon: icon,
      title: title,
      content: content,
      actions: actions,
    );
  }
}

class _RuleTextField extends StatelessWidget {
  const _RuleTextField({
    required this.controller,
    required this.label,
    required this.hint,
    this.minLines,
    this.maxLines = 1,
    this.autofocus = false,
    this.enabled = true,
    this.keyboardType,
    this.errorText,
    this.errorMaxLines,
    this.helperText,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final int? minLines;
  final int? maxLines;
  final bool autofocus;
  final bool enabled;
  final TextInputType? keyboardType;
  final String? errorText;
  final int? errorMaxLines;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final colors = Theme.of(context).colorScheme;
    final multiline = (maxLines ?? 1) > 1 || (minLines ?? 1) > 1;
    if (design.apple) {
      final field = CupertinoTextField(
        controller: controller,
        enabled: enabled,
        minLines: minLines,
        maxLines: maxLines,
        autofocus: autofocus,
        keyboardType: keyboardType,
        autocorrect: false,
        enableSuggestions: false,
        placeholder: hint,
        placeholderStyle: TextStyle(color: design.tertiaryLabel),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: design.tertiaryFill,
          borderRadius: BorderRadius.circular(16),
        ),
      );
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: design.secondaryLabel)),
            const SizedBox(height: 6),
            field,
            if (helperText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(helperText!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(errorText!,
                    maxLines: errorMaxLines,
                    style: TextStyle(color: colors.error, fontSize: 13)),
              ),
          ],
        );
    }
    return TextField(
      controller: controller,
      enabled: enabled,
      minLines: minLines,
      maxLines: multiline ? maxLines : 1,
      autofocus: autofocus,
      keyboardType: keyboardType,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: _inputDecoration(context, label: label, hint: hint)
          .copyWith(
        alignLabelWithHint: true,
        errorText: errorText,
        errorMaxLines: errorMaxLines,
        helperText: helperText,
      ),
    );
  }
}

InputDecoration _inputDecoration(BuildContext context,
    {required String label, required String hint}) {
  final colors = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: colors.surfaceContainerHighest,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.primary, width: 2)),
  );
}
