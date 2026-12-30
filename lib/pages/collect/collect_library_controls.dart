part of 'collect_library_view.dart';

class _CollectCategories extends StatelessWidget {
  const _CollectCategories({
    required this.controller,
    required this.selected,
    required this.count,
  });

  final TabController controller;
  final ValueListenable<CollectType?> selected;
  final int Function(CollectType?) count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final dark = theme.brightness == Brightness.dark;
    // Each lerped weight is a new font instance, so TabBar animates only the
    // color and the selected label turns bold once per category change.
    final labelStyle =
        theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500);
    final trackColor = apple
        ? (dark ? const Color(0x3D787880) : const Color(0x1F787880))
        : Colors.transparent;
    final thumbColor = dark ? const Color(0xFF636366) : Colors.white;
    final tabs = [
      for (final type in _collectCategories)
        Tab(
          height: 48,
          child: Semantics(
            label: '${type?.label ?? '全部'}，${count(type)} 部',
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: apple ? 12 : 16),
                child: ValueListenableBuilder(
                  valueListenable: selected,
                  builder: (context, value, _) => Text(
                    type?.label ?? '全部',
                    textAlign: TextAlign.center,
                    style: value == type
                        ? const TextStyle(fontWeight: FontWeight.w700)
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(apple ? 10 : 28),
      ),
      child: Padding(
        padding: EdgeInsets.all(apple ? 2 : 4),
        child: TabBar(
          key: const PageStorageKey('collect-filter-strip'),
          controller: controller,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerHeight: 0,
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.symmetric(horizontal: 2),
          indicator: BoxDecoration(
            color: apple ? thumbColor : colors.primary,
            borderRadius: BorderRadius.circular(apple ? 9 : 24),
            boxShadow: apple
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.30 : 0.12,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: dark ? 0.18 : 0.06,
                      ),
                      blurRadius: 1,
                      offset: const Offset(0, 0.5),
                    ),
                  ]
                : null,
          ),
          indicatorAnimation: apple
              ? TabIndicatorAnimation.linear
              : TabIndicatorAnimation.elastic,
          labelColor: apple ? colors.onSurface : colors.onPrimary,
          unselectedLabelColor: apple ? design.secondaryLabel : colors.onSurfaceVariant,
          labelStyle: labelStyle,
          unselectedLabelStyle: labelStyle,
          labelPadding: const EdgeInsets.symmetric(horizontal: 2),
          splashFactory: NoSplash.splashFactory,
          overlayColor: apple
              ? null
              : const WidgetStatePropertyAll(Colors.transparent),
          tabs: tabs,
        ),
      ),
    );
  }
}

class _CollectLayoutSwitch extends StatelessWidget {
  const _CollectLayoutSwitch({required this.value, required this.onChanged});

  final CollectLayout value;
  final ValueChanged<CollectLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    final apple = usesAppleDesign(context);
    return ConnectedButtonGroup<CollectLayout>(
      expanded: false,
      segments: [
        for (final layout in [CollectLayout.cards, CollectLayout.list])
          ButtonSegment(
            value: layout,
            tooltip: '${layout.label}布局',
            icon: Icon(layout == CollectLayout.list
                ? (apple ? CupertinoIcons.list_bullet : Icons.view_list_rounded)
                : (apple
                    ? CupertinoIcons.square_grid_2x2
                    : Icons.grid_view_rounded)),
          ),
      ],
      selected: value,
      onSelected: onChanged,
    );
  }
}

class _CollectSortMenu extends StatelessWidget {
  const _CollectSortMenu({
    required this.value,
    required this.showLabel,
    required this.onChanged,
  });

  final CollectSort value;
  final bool showLabel;
  final ValueChanged<CollectSort> onChanged;

  Future<void> _showApplePicker(BuildContext context) async {
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: const Text('排序方式'),
        actions: [
          for (final sort in CollectSort.values)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                if (sort != value) {
                  KazumiHaptics.play(KazumiHaptic.selection);
                  onChanged(sort);
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (sort == value) ...[
                    const Icon(CupertinoIcons.checkmark, size: 18),
                    const SizedBox(width: 6),
                  ],
                  Text(sort.label),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text('取消'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (usesAppleDesign(context)) {
      final primary = Theme.of(context).colorScheme.primary;
      final icon = Icon(
        CupertinoIcons.arrow_up_down,
        size: 20,
        color: showLabel ? primary : null,
      );
      return showLabel
          ? CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(48, 48),
              onPressed: () => _showApplePicker(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value.label,
                    style: TextStyle(
                      color: primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  icon,
                ],
              ),
            )
          : IconButton(
              tooltip: '排序：${value.label}',
              onPressed: () => _showApplePicker(context),
              icon: icon,
            );
    }
    return KazumiMenuButton(
      menuChildren: [
        for (final sort in CollectSort.values)
          KazumiMenuItem(
            selected: value == sort,
            onPressed: () => onChanged(sort),
            label: sort.label,
          ),
      ],
      builder: (context, toggle) {
        return Tooltip(
          message: '排序：${value.label}',
          child: showLabel
              ? TextButton.icon(
                  onPressed: toggle,
                  style: TextButton.styleFrom(
                    foregroundColor:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.sort_rounded, size: 20),
                  label: Text(value.label),
                )
              : IconButton(
                  onPressed: toggle,
                  icon: const Icon(Icons.sort_rounded),
                ),
        );
      },
    );
  }
}
