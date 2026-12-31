part of 'timeline_page.dart';

const _timelineOptionsTitle = '排序与筛选';

extension _TimelineSortLabel on TimelineSort {
  String get label => switch (this) {
        TimelineSort.popularity => '热度优先',
        TimelineSort.rating => '评分优先',
        TimelineSort.defaultOrder => '默认顺序',
      };
}

class _TimelineOptionsButton extends StatelessWidget {
  const _TimelineOptionsButton({
    required this.availableWidth,
    required this.sort,
    required this.filterCount,
    required this.onPressed,
  });

  final double availableWidth;
  final TimelineSort sort;
  final int filterCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final compact =
        availableWidth < scaler.scale(16) * 22 || scaler.scale(14) > 28;
    final style = StateActionButton.styleOf(context).copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    );
    final summary = '${sort.label}，'
        '${filterCount > 0 ? '已启用 $filterCount 项筛选' : '未启用筛选'}';
    final tuneIcon = usesAppleDesign(context)
        ? CupertinoIcons.slider_horizontal_3
        : KazumiIcons.tuneRounded.resolve(context);
    if (isLiquidGlassEnabled(context)) {
      final glassLabel = compact
          ? null
          : (filterCount > 0 ? '${sort.label} · $filterCount' : sort.label);
      return Center(
        child: LiquidGlassCapsuleButton(
          tooltip: '$_timelineOptionsTitle：$summary',
          onPressed: onPressed,
          icon: tuneIcon,
          label: glassLabel,
          width: compact ? 40 : (filterCount > 0 ? 136 : 118),
          height: 40,
          iconSize: 15,
        ),
      );
    }
    final icon = Badge(
      isLabelVisible: filterCount > 0,
      label: Text('$filterCount'),
      child: Icon(tuneIcon, size: 20),
    );
    return Semantics(
      label: _timelineOptionsTitle,
      value: summary,
      button: true,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: '$_timelineOptionsTitle：$summary',
        child: compact
            ? FilledButton.tonal(
                style: style,
                onPressed: onPressed,
                child: icon,
              )
            : FilledButton.tonalIcon(
                style: style,
                onPressed: onPressed,
                icon: icon,
                label: Text(sort.label, maxLines: 1),
              ),
      ),
    );
  }
}

/// iOS 观感的排序胶囊：浅灰轨道底，选中时染成系统蓝浅底。
class _TimelineSortPill extends StatelessWidget {
  const _TimelineSortPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final colors = theme.colorScheme;
    final background = selected ? colors.primaryContainer : design.secondaryFill;
    final foreground =
        selected ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      label: label,
      child: IosPressFeedback(
        onTap: onTap,
        includeSemantics: false,
        pressedScale: 0.96,
        pressedFillColor: design.fill,
        pressedBorderRadius: BorderRadius.circular(20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS 观感的开关行：标题居左，自适应开关居右。整行点击切换开关。
class _TimelineSwitchRow extends StatelessWidget {
  const _TimelineSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        statesController: SplitListRow.statesOf(context),
        overlayColor: KazumiDesignTokens.rowOverlay(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(title)),
              Switch.adaptive(
                value: value,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineOptionsSheet extends StatelessWidget {
  const _TimelineOptionsSheet({required this.controller});

  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    return Observer(builder: (context) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MaterialBottomSheetHeader(
            title: _timelineOptionsTitle,
            onClose: () => Navigator.of(context).pop(),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: materialBottomSheetContentPadding,
              children: [
                ContentSection(
                  title: '排序',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in TimelineSort.values)
                        usesAppleDesign(context)
                            ? _TimelineSortPill(
                                label: option.label,
                                selected: controller.sort == option,
                                onTap: () => controller.changeSort(option),
                              )
                            : ChoiceChip(
                                label: Text(option.label),
                                selected: controller.sort == option,
                                onSelected: (_) => controller.changeSort(option),
                              ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ContentSection.group(
                  title: '显示范围',
                  children: [
                    for (final (title, value, onChanged) in [
                      (
                        '隐藏看过的番剧',
                        controller.notShowWatchedBangumis,
                        controller.setNotShowWatchedBangumis,
                      ),
                      (
                        '隐藏抛弃的番剧',
                        controller.notShowAbandonedBangumis,
                        controller.setNotShowAbandonedBangumis,
                      ),
                      (
                        '只看正在追的番剧',
                        controller.onlyShowWatchingBangumis,
                        controller.setOnlyShowWatchingBangumis,
                      ),
                    ])
                      usesAppleDesign(context)
                          ? _TimelineSwitchRow(
                              title: title,
                              value: value,
                              onChanged: onChanged,
                            )
                          : Builder(
                              builder: (context) => SwitchListTile(
                                statesController:
                                    SplitListRow.statesOf(context),
                                title: Text(title),
                                value: value,
                                onChanged: onChanged,
                              ),
                            ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
