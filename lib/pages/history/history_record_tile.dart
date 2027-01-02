import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class HistoryRecordTile extends StatelessWidget {
  const HistoryRecordTile({
    super.key,
    required this.history,
    required this.onPlay,
    required this.onDetails,
    required this.onDelete,
    required this.collectType,
    required this.onChangeCollect,
    required this.borderRadius,
    this.editing = false,
    this.busy = false,
    this.wide,
    this.deferImage = false,
  });

  final History history;
  final VoidCallback onPlay;
  final VoidCallback onDetails;
  final Future<void> Function() onDelete;
  final CollectType collectType;
  final ValueChanged<CollectType>? onChangeCollect;
  final BorderRadius borderRadius;
  final bool editing;
  final bool busy;

  /// Optional precomputed width breakpoint from the parent list to avoid a
  /// nested [LayoutBuilder] per tile on every first frame.
  final bool? wide;

  /// When true, paints the matching cover placeholder without starting
  /// [NetworkImgLayer] disk-cache/decode work during an active route push.
  final bool deferImage;

  String get _title => history.bangumiItem.nameCn.isEmpty
      ? history.bangumiItem.name
      : history.bangumiItem.nameCn;

  String get _episode => history.lastWatchEpisodeName.isEmpty
      ? '第 ${history.lastWatchEpisode} 话'
      : history.lastWatchEpisodeName;

  String get _position {
    final progress = history.progresses[history.lastWatchEpisode]?.progress;
    if (progress == null || progress.inSeconds <= 0) return '';
    final seconds = (progress.inSeconds % 60).toString().padLeft(2, '0');
    final minutes = (progress.inMinutes % 60).toString().padLeft(2, '0');
    final position = progress.inHours > 0
        ? '${progress.inHours}:$minutes:$seconds'
        : '${progress.inMinutes}:$seconds';
    return '看到 $position';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = usesAppleDesign(context);
    final title = _title;
    final episode = _episode;
    final source = HistoryEntryKind.normalize(history.entryKind) ==
            HistoryEntryKind.offline
        ? '缓存'
        : '在线';
    final time =
        TimeOfDay.fromDateTime(history.lastWatchTime.toLocal()).format(context);
    final image = history.bangumiItem.images['large'] ?? '';
    final position = _position;

    return Dismissible(
      key: ValueKey(history.key),
      direction:
          busy || editing ? DismissDirection.none : DismissDirection.endToStart,
      // The parent removes saved deletions; failed writes keep the row usable.
      confirmDismiss: (_) async {
        await onDelete();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: apple ? colors.error : colors.errorContainer,
          borderRadius: borderRadius,
        ),
        child: Icon(
          apple ? CupertinoIcons.delete : Icons.delete_outline_rounded,
          color: apple ? colors.onError : colors.onErrorContainer,
        ),
      ),
      child: Material(
        color: apple ? design.cardBackground : colors.surfaceContainerLow,
        shape: apple ? RoundedSuperellipseBorder(borderRadius: borderRadius) : null,
        borderRadius: apple ? null : borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Keep menu focus outside the card's InkWell to prevent stuck highlights.
            Positioned.fill(
              child: Semantics(
                button: !editing && !busy,
                label: [
                  title,
                  episode,
                  position,
                  source,
                  history.adapterName,
                  time
                ].where((text) => text.isNotEmpty).join('，'),
                child: InkWell(
                  onTap: editing || busy ? null : onPlay,
                  overlayColor: KazumiDesignTokens.rowOverlay(context),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: wide != null
                  ? _buildCardBody(
                      context,
                      wide: wide!,
                      theme: theme,
                      colors: colors,
                      design: design,
                      apple: apple,
                      title: title,
                      episode: episode,
                      position: position,
                      source: source,
                      time: time,
                      image: image,
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) => _buildCardBody(
                        context,
                        wide: constraints.maxWidth >= 600,
                        theme: theme,
                        colors: colors,
                        design: design,
                        apple: apple,
                        title: title,
                        episode: episode,
                        position: position,
                        source: source,
                        time: time,
                        image: image,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardBody(
    BuildContext context, {
    required bool wide,
    required ThemeData theme,
    required ColorScheme colors,
    required KazumiDesignTokens design,
    required bool apple,
    required String title,
    required String episode,
    required String position,
    required String source,
    required String time,
    required String image,
  }) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 21;
    final coverWidth = wide ? 72.0 : 68.0;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: apple ? FontWeight.w600 : FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          episode,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: design.secondaryLabel,
          ),
        ),
        if (position.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            position,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          [
            source,
            if (history.adapterName.isNotEmpty) history.adapterName,
            time,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: design.secondaryLabel,
          ),
        ),
      ],
    );
    final actions = _actions(context, wide: wide || largeText);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ExcludeSemantics(
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: image.isEmpty || deferImage
                      ? Container(
                          width: coverWidth,
                          height: coverWidth * 1.4,
                          color: colors.surfaceContainerHighest,
                          child: image.isEmpty
                              ? Icon(
                                  apple
                                      ? CupertinoIcons.film
                                      : KazumiIcons.movieOutlined.resolve(
                                          context,
                                        ),
                                  color: design.secondaryLabel,
                                )
                              : null,
                        )
                      : NetworkImgLayer(
                          src: image,
                          width: coverWidth,
                          height: coverWidth * 1.4,
                        ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ExcludeSemantics(
                child: IgnorePointer(child: content),
              ),
            ),
            if (!largeText) ...[
              const SizedBox(width: 8),
              actions,
            ],
          ],
        ),
        if (largeText) ...[
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: actions),
        ],
      ],
    );
  }

  /// Disabled, non-interactive sheet row: muted text with no tap handler, so a
  /// press neither runs an action nor dismisses the sheet.
  static Widget _disabledCollectRow(BuildContext context, String label) {
    final design = KazumiDesignTokens.of(context);
    return Semantics(
      button: false,
      enabled: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(color: design.tertiaryLabel),
        ),
      ),
    );
  }

  Future<void> _showAppleActions(BuildContext context) async {
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(
          _title.trim().isEmpty ? '更多操作' : _title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              onDetails();
            },
            child: const Text('番剧详情'),
          ),
          for (final type in CollectType.values)
            if (onChangeCollect == null)
              _disabledCollectRow(context, '追番状态：${type.label}')
            else
              CupertinoActionSheetAction(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  onChangeCollect!(type);
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (collectType == type) ...[
                      const Icon(CupertinoIcons.checkmark, size: 18),
                      const SizedBox(width: 6),
                    ],
                    Text('追番状态：${type.label}'),
                  ],
                ),
              ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              onDelete();
            },
            child: const Text('删除记录'),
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

  Widget _actions(BuildContext context, {required bool wide}) {
    final colors = Theme.of(context).colorScheme;
    final apple = usesAppleDesign(context);
    if (busy) {
      return const SizedBox(
        width: 48,
        height: 48,
        child: Center(child: LoadingIndicator(size: 24)),
      );
    }
    if (editing) {
      return IconButton.filledTonal(
        tooltip: '删除记录',
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor:
              apple ? colors.error.withValues(alpha: 0.14) : colors.errorContainer,
          foregroundColor: apple ? colors.error : colors.onErrorContainer,
        ),
        onPressed: onDelete,
        icon: Icon(
            apple ? CupertinoIcons.delete : Icons.delete_outline_rounded),
      );
    }

    final buttons = [
      IconButton.filledTonal(
        tooltip: '继续播放',
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
        ),
        onPressed: onPlay,
        icon: Icon(apple ? CupertinoIcons.play_fill : Icons.play_arrow_rounded),
      ),
      if (apple)
        IconButton(
          tooltip: '更多操作',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _showAppleActions(context),
          icon: const Icon(CupertinoIcons.ellipsis_circle),
        )
      else
        KazumiMenuButton(
        menuChildren: [
          KazumiMenuItem(
            onPressed: onDetails,
            label: '番剧详情',
          ),
          SubmenuButton(
            menuChildren: [
              for (final type in CollectType.values)
                KazumiMenuItem(
                  selected: collectType == type,
                  onPressed: onChangeCollect == null
                      ? null
                      : () => onChangeCollect!(type),
                  label: type.label,
                ),
            ],
            child: Text(collectType.label),
          ),
          const Divider(),
          KazumiMenuItem(
            destructive: true,
            onPressed: onDelete,
            label: '删除记录',
          ),
        ],
        builder: (context, toggle) => IconButton(
          tooltip: '更多操作',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: toggle,
          icon: Icon(KazumiIcons.moreHorizRounded.resolve(context)),
        ),
      ),
    ];
    return wide
        ? Row(mainAxisSize: MainAxisSize.min, children: buttons)
        : Column(mainAxisSize: MainAxisSize.min, children: buttons);
  }
}
