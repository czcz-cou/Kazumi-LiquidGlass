part of 'source_sheet.dart';

void _showAliasPickerDialog({
  required String sourceName,
  required List<String> aliases,
  required ValueChanged<String> onAliasSelected,
  required VoidCallback onAliasesChanged,
}) {
  KazumiDialog.show(
    builder: (context) => _AliasPickerDialog(
      sourceName: sourceName,
      aliases: aliases,
      onAliasSelected: (alias) {
        KazumiDialog.dismiss();
        onAliasSelected(alias);
      },
      onAliasesChanged: onAliasesChanged,
    ),
  );
}

void _showCustomKeywordDialog({
  required ValueChanged<String> onSubmit,
  required String initialKeyword,
  required String sourceName,
}) {
  String keyword = initialKeyword;
  final controller = TextEditingController(text: initialKeyword);

  void submit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    KazumiDialog.dismiss();
    onSubmit(trimmed);
  }

  KazumiDialog.show(
    builder: (context) {
      if (usesAppleDesign(context)) {
        final design = KazumiDesignTokens.of(context);
        return KazumiAlertDialog(
          title: '修改检索词',
          message: '仅检索来源：$sourceName',
          content: CupertinoTextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (value) => keyword = value,
            onSubmitted: submit,
            placeholder: '检索关键词',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: design.tertiaryFill,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          actions: [
            KazumiAlertAction(
              label: '取消',
              onPressed: KazumiDialog.dismiss,
            ),
            KazumiAlertAction(
              label: '检索',
              isDefault: true,
              onPressed: () => submit(keyword),
            ),
          ],
        );
      }
      return AlertDialog(
        title: const Text('修改检索词'),
        content: TextFormField(
          initialValue: initialKeyword,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: '检索关键词',
            helperText: '仅检索来源：$sourceName',
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => keyword = value,
          onFieldSubmitted: submit,
        ),
        actions: [
          TextButton(
            onPressed: KazumiDialog.dismiss,
            child: Text(
              '取消',
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ),
          TextButton(
            onPressed: () => submit(keyword),
            child: const Text('检索'),
          ),
        ],
      );
    },
  );
}

class _AliasPickerDialog extends StatefulWidget {
  const _AliasPickerDialog({
    required this.sourceName,
    required this.aliases,
    required this.onAliasSelected,
    required this.onAliasesChanged,
  });

  final String sourceName;
  final List<String> aliases;
  final ValueChanged<String> onAliasSelected;
  final VoidCallback onAliasesChanged;

  @override
  State<_AliasPickerDialog> createState() => _AliasPickerDialogState();
}

class _AliasPickerDialogState extends State<_AliasPickerDialog> {
  Future<void> _confirmDelete(int index) async {
    final confirmed = await showDestructiveConfirmDialog(
      context,
      icon: Icons.delete_outline_rounded,
      title: '删除这个别名？',
      message: '「${widget.aliases[index]}」将被移除，无法撤销。',
      confirmLabel: '删除',
    );
    if (!confirmed || !mounted) return;
    // Aliases are shared across source rules.
    setState(() => widget.aliases.removeAt(index));
    widget.onAliasesChanged();
    if (widget.aliases.isEmpty) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (usesAppleDesign(context)) {
      return KazumiAlertDialog(
        title: '别名检索',
        message: '仅检索来源：${widget.sourceName}',
        content: SplitListGroup(
          children: [
            for (var index = 0; index < widget.aliases.length; index++)
              SplitListRow(
                onTap: () => widget.onAliasSelected(widget.aliases[index]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(child: Text(widget.aliases[index])),
                      IconButton(
                        tooltip: '删除别名',
                        onPressed: () => _confirmDelete(index),
                        icon: const Icon(CupertinoIcons.delete, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        actions: const [],
      );
    }
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 560,
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('别名检索', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    '仅检索来源：${widget.sourceName}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            for (var index = 0; index < widget.aliases.length; index++)
              ListTile(
                title: Text(widget.aliases[index]),
                trailing: IconButton(
                  onPressed: () => _confirmDelete(index),
                  icon: const Icon(Icons.delete),
                ),
                onTap: () => widget.onAliasSelected(widget.aliases[index]),
              ),
          ],
        ),
      ),
    );
  }
}
