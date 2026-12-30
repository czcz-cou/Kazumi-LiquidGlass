import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';

enum ExitDialogAction { exit, minimizeToTray }

class ExitDialogResult {
  const ExitDialogResult({
    required this.action,
    required this.rememberChoice,
  });

  final ExitDialogAction action;
  final bool rememberChoice;
}

class ExitConfirmationDialog extends StatefulWidget {
  const ExitConfirmationDialog({super.key});

  @override
  State<ExitConfirmationDialog> createState() => _ExitConfirmationDialogState();
}

class _ExitConfirmationDialogState extends State<ExitConfirmationDialog> {
  ExitDialogAction _action = ExitDialogAction.minimizeToTray;
  bool _rememberChoice = false;

  @override
  Widget build(BuildContext context) {
    return usesAppleDesign(context)
        ? _buildAppleDialog(context)
        : _buildMaterialDialog(context);
  }

  Widget _buildMaterialDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final buttonStyle = StateActionButton.styleOf(context);

    return AlertDialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: colors.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      scrollable: true,
      iconPadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      icon: Center(
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            Icons.exit_to_app_rounded,
            color: colors.onPrimaryContainer,
            size: 28,
          ),
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      title: const Text('关闭 Kazumi？', textAlign: TextAlign.center),
      titleTextStyle: theme.textTheme.headlineSmall?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      content: SizedBox(
        width: 392,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadioGroup<ExitDialogAction>(
              groupValue: _action,
              onChanged: (value) {
                if (value != null) setState(() => _action = value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMaterialOption(ExitDialogAction.minimizeToTray, first: true),
                  const SizedBox(height: splitListRowGap),
                  _buildMaterialOption(ExitDialogAction.exit, first: false),
                ],
              ),
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              value: _rememberChoice,
              onChanged: (value) {
                setState(() => _rememberChoice = value ?? false);
              },
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text('记住我的选择', style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          style: buttonStyle,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          style: buttonStyle,
          onPressed: () => Navigator.of(context).pop(
            ExitDialogResult(action: _action, rememberChoice: _rememberChoice),
          ),
          child: Text(
            switch (_action) {
              ExitDialogAction.minimizeToTray => '最小化至托盘',
              ExitDialogAction.exit => '退出',
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMaterialOption(ExitDialogAction action, {required bool first}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, title) = switch (action) {
      ExitDialogAction.minimizeToTray => (
          Icons.minimize_rounded,
          '最小化至托盘',
        ),
      ExitDialogAction.exit => (
          Icons.power_settings_new_rounded,
          '退出 Kazumi',
        ),
    };
    final selected = _action == action;

    return SplitListRow(
      first: first,
      last: !first,
      selected: selected,
      child: Builder(builder: (context) {
        final foreground =
            SplitListRow.contentColorOf(context, colors.onSurface);
        return RadioListTile<ExitDialogAction>(
          value: action,
          selected: selected,
          statesController: SplitListRow.statesOf(context),
          activeColor: colors.onSecondaryContainer,
          controlAffinity: ListTileControlAffinity.trailing,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          secondary: Icon(icon, color: foreground),
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(color: foreground),
          ),
        );
      }),
    );
  }

  Widget _buildAppleDialog(BuildContext context) {
    return KazumiAlertDialog(
      icon: Icons.exit_to_app_rounded,
      title: '关闭 Kazumi？',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SplitListGroup(children: [
            _buildAppleOption(ExitDialogAction.minimizeToTray),
            _buildAppleOption(ExitDialogAction.exit),
          ]),
          const SizedBox(height: 12),
          _buildAppleRememberRow(),
        ],
      ),
      actions: [
        KazumiAlertAction(
          label: '取消',
          onPressed: () => Navigator.of(context).pop(),
        ),
        KazumiAlertAction(
          label: switch (_action) {
            ExitDialogAction.minimizeToTray => '最小化至托盘',
            ExitDialogAction.exit => '退出',
          },
          isDefault: true,
          onPressed: () => Navigator.of(context).pop(
            ExitDialogResult(action: _action, rememberChoice: _rememberChoice),
          ),
        ),
      ],
    );
  }

  Widget _buildAppleOption(ExitDialogAction action) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, title) = switch (action) {
      ExitDialogAction.minimizeToTray => (
          CupertinoIcons.minus,
          '最小化至托盘',
        ),
      ExitDialogAction.exit => (
          CupertinoIcons.power,
          '退出 Kazumi',
        ),
    };
    final selected = _action == action;

    return InkWell(
      onTap: () {
        setState(() => _action = action);
        KazumiHaptics.play(KazumiHaptic.selection);
      },
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: colors.onSurface),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
              ),
            ),
            if (selected)
              Icon(
                CupertinoIcons.checkmark,
                size: 20,
                color: colors.primary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppleRememberRow() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      onTap: () => setState(() => _rememberChoice = !_rememberChoice),
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            CupertinoCheckbox(
              value: _rememberChoice,
              activeColor: colors.primary,
              checkColor: colors.onPrimary,
              onChanged: (value) =>
                  setState(() => _rememberChoice = value ?? false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '记住我的选择',
                style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
