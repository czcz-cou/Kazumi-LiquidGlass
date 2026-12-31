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
  KazumiDialog.show(
    builder: (context) => _CustomKeywordDialog(
      initialKeyword: initialKeyword,
      sourceName: sourceName,
      onSubmit: (keyword) {
        KazumiDialog.dismiss();
        onSubmit(keyword);
      },
    ),
  );
}

class _CustomKeywordDialog extends StatefulWidget {
  const _CustomKeywordDialog({
    required this.initialKeyword,
    required this.sourceName,
    required this.onSubmit,
  });

  final String initialKeyword;
  final String sourceName;
  final ValueChanged<String> onSubmit;

  @override
  State<_CustomKeywordDialog> createState() => _CustomKeywordDialogState();
}

class _CustomKeywordDialogState extends State<_CustomKeywordDialog> {
  TextEditingController? _controller;
  late String _keyword = widget.initialKeyword;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The Material branch uses TextFormField(initialValue), so it only needs a
    // controller on the Apple CupertinoTextField side. Created here (not in
    // initState) because reading the theme requires an inherited dependency.
    if (_controller == null && usesAppleDesign(context)) {
      _controller = TextEditingController(text: widget.initialKeyword);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void submit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    widget.onSubmit(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    if (usesAppleDesign(context)) {
      final design = KazumiDesignTokens.of(context);
      return KazumiAlertDialog(
        title: '修改检索词',
        message: '仅检索来源：${widget.sourceName}',
        content: CupertinoTextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (value) => _keyword = value,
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
            onPressed: () => submit(_keyword),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('修改检索词'),
      content: TextFormField(
        initialValue: widget.initialKeyword,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: '检索关键词',
          helperText: '仅检索来源：${widget.sourceName}',
          helperMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        onChanged: (value) => _keyword = value,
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
          onPressed: () => submit(_keyword),
          child: const Text('检索'),
        ),
      ],
    );
  }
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
      icon: KazumiIcons.deleteOutlineRounded.resolve(context),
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
              InkWell(
                onTap: () =>
                    widget.onAliasSelected(widget.aliases[index]),
                statesController: SplitListRow.statesOf(context),
                overlayColor: KazumiDesignTokens.rowOverlay(context),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  icon: Icon(KazumiIcons.delete.resolve(context)),
                ),
                onTap: () => widget.onAliasSelected(widget.aliases[index]),
              ),
          ],
        ),
      ),
    );
  }
}
