import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/pages/my/my_controller.dart';
import 'package:kazumi/utils/apple_design.dart';

class DanmakuShieldEditor extends StatefulWidget {
  const DanmakuShieldEditor({super.key, required this.controller});

  final MyController controller;

  @override
  State<DanmakuShieldEditor> createState() => _DanmakuShieldEditorState();
}

class _DanmakuShieldEditorState extends State<DanmakuShieldEditor> {
  MyController get myController => widget.controller;
  final TextEditingController textEditingController = TextEditingController();

  @override
  void dispose() {
    textEditingController.dispose();
    super.dispose();
  }

  Future<void> _addRule() async {
    final rule = textEditingController.text.trim();
    if (rule.isEmpty) return;
    final added = await myController.addShieldList(rule);
    if (mounted && added && textEditingController.text.trim() == rule) {
      textEditingController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SplitListGroup(children: [
          _ShieldRuleInput(
            controller: textEditingController,
            onAdd: _addRule,
          ),
        ]),
        const SizedBox(height: 24),
        Observer(builder: (context) {
          final rules = myController.shieldList.toList();
          if (rules.isEmpty) {
            return GeneralEmptyState(
              icon: usesAppleDesign(context)
                  ? CupertinoIcons.clear_circled_solid
                  : Icons.filter_alt_off_rounded,
              title: '还没有屏蔽规则',
              compact: true,
            );
          }
          return ContentSection.group(
            title: '已添加 · ${rules.length}',
            children: [
              for (final rule in rules)
                _ShieldRuleRow(
                  rule: rule,
                  onDelete: () => myController.removeShieldList(rule),
                ),
            ],
          );
        }),
      ],
    );
  }
}

class _ShieldRuleInput extends StatelessWidget {
  const _ShieldRuleInput({
    required this.controller,
    required this.onAdd,
  });

  final TextEditingController controller;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final suffix = IconButton(
      tooltip: '添加规则',
      onPressed: onAdd,
      icon: Icon(apple ? CupertinoIcons.add : Icons.add_rounded),
    );
    if (apple) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('添加规则',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: design.secondaryLabel)),
            const SizedBox(height: 6),
            CupertinoTextField(
              controller: controller,
              placeholder: '关键词或 /正则表达式/',
              placeholderStyle: TextStyle(color: design.tertiaryLabel),
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => onAdd(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: design.tertiaryFill,
                borderRadius: BorderRadius.circular(12),
              ),
              suffix: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: suffix,
              ),
            ),
          ],
        ),
      );
    }
    return TextField(
      controller: controller,
      statesController: SplitListRow.statesOf(context),
      decoration: splitListFieldDecoration(
        label: '添加规则',
        hint: '关键词或 /正则表达式/',
        suffixIcon: suffix,
      ),
      onSubmitted: (_) => onAdd(),
    );
  }
}

class _ShieldRuleRow extends StatelessWidget {
  const _ShieldRuleRow({
    required this.rule,
    required this.onDelete,
  });

  final String rule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final isRegex = rule.startsWith('/') && rule.endsWith('/');
    final trailing = IconButton(
      tooltip: '删除规则',
      onPressed: onDelete,
      icon: Icon(apple ? CupertinoIcons.clear : Icons.close_rounded, size: 20),
    );
    if (apple) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(rule, style: theme.textTheme.bodyLarge),
                  if (isRegex)
                    Text(
                      '正则表达式',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: design.secondaryLabel),
                    ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      );
    }
    return ListTile(
      title: Text(rule),
      subtitle: isRegex ? const Text('正则表达式') : null,
      trailing: trailing,
    );
  }
}
