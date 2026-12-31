import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/tonal_card.dart';
import 'package:kazumi/modules/my/watch_stats.dart';
import 'package:kazumi/pages/my/my_space_view.dart';
import 'package:kazumi/utils/apple_design.dart';

/// Native-feeling iOS "My" page: an inset-grouped table instead of the
/// Material 3 Expressive tile mosaic. Keeping this layout static also removes
/// the per-press shape-morph springs that made the tab feel heavy.
class MyAppleView extends StatelessWidget {
  const MyAppleView({
    super.key,
    required this.stats,
    required this.ruleCount,
    required this.onOpen,
  });

  final WatchStats stats;
  final int ruleCount;
  final ValueChanged<MyDestination> onOpen;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final bottomInset = isLiquidGlassEnabled(context)
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;

    Color systemColor(Color light, Color darkColor) => dark ? darkColor : light;

    final blue = systemColor(
        AppleSystemColors.systemBlue, const Color(0xFF0A84FF));
    final green = systemColor(
        AppleSystemColors.systemGreen, const Color(0xFF30D158));
    final orange = systemColor(
        AppleSystemColors.systemOrange, const Color(0xFFFF9F0A));
    final indigo = systemColor(
        AppleSystemColors.systemIndigo, const Color(0xFF5E5CE6));
    final purple = systemColor(
        AppleSystemColors.systemPurple, const Color(0xFFBF5AF2));
    final teal = systemColor(
        AppleSystemColors.systemTeal, const Color(0xFF40C8E0));
    final gray = systemColor(
        const Color(0xFF8E8E93), const Color(0xFF98989D));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            design.pageInset,
            8,
            design.pageInset,
            24 + bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatsCard(stats: stats),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SectionHeader(title: const Text('内容')),
              ),
              _group(context, [
                _AppleRow(
                  icon: CupertinoIcons.time_solid,
                  color: blue,
                  title: '历史记录',
                  trailing: stats.watchedBangumiCount == 0
                      ? null
                      : '${stats.watchedBangumiCount} 部',
                  onTap: () => onOpen(MyDestination.history),
                ),
                _AppleRow(
                  icon: CupertinoIcons.arrow_down_circle_fill,
                  color: green,
                  title: '离线下载',
                  trailing: stats.downloadTaskCount == 0
                      ? null
                      : '${stats.downloadTaskCount} 集',
                  onTap: () => onOpen(MyDestination.downloads),
                ),
                _AppleRow(
                  icon: CupertinoIcons.square_grid_2x2_fill,
                  color: purple,
                  title: '规则',
                  trailing: '$ruleCount 条',
                  onTap: () => onOpen(MyDestination.rules),
                ),
              ]),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SectionHeader(title: const Text('设置')),
              ),
              _group(context, [
                _AppleRow(
                  icon: CupertinoIcons.paintbrush_fill,
                  color: orange,
                  title: '外观',
                  onTap: () => onOpen(MyDestination.theme),
                ),
                _AppleRow(
                  icon: CupertinoIcons.play_rectangle_fill,
                  color: blue,
                  title: '播放',
                  onTap: () => onOpen(MyDestination.player),
                ),
                _AppleRow(
                  icon: CupertinoIcons.chat_bubble_2_fill,
                  color: teal,
                  title: '弹幕',
                  onTap: () => onOpen(MyDestination.danmaku),
                ),
                _AppleRow(
                  icon: CupertinoIcons.arrow_2_circlepath_circle_fill,
                  color: indigo,
                  title: '同步备份',
                  onTap: () => onOpen(MyDestination.sync),
                ),
                _AppleRow(
                  icon: CupertinoIcons.archivebox_fill,
                  color: gray,
                  title: '存储与日志',
                  onTap: () => onOpen(MyDestination.storage),
                ),
              ]),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SectionHeader(title: const Text('关于')),
              ),
              _group(context, [
                _AppleRow(
                  icon: CupertinoIcons.info_circle_fill,
                  color: gray,
                  title: '关于 Kazumi',
                  onTap: () => onOpen(MyDestination.about),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(BuildContext context, List<Widget> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++)
          SplitListRow(
            first: i == 0,
            last: i == rows.length - 1,
            child: rows[i],
          ),
      ],
    );
  }
}

class _AppleRow extends StatelessWidget {
  const _AppleRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    return InkWell(
      onTap: onTap,
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: design.secondaryLabel,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              ExcludeSemantics(
                child: Icon(
                  CupertinoIcons.chevron_right,
                  size: 14,
                  color: design.tertiaryLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});

  final WatchStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final week = stats.week;
    final total = week.fold<int>(0, (sum, day) => sum + day.episodes);
    final most = week.fold<int>(1, (sum, day) => math.max(sum, day.episodes));

    return TonalCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '观看统计',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: design.secondaryLabel,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '近 7 天',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: design.secondaryLabel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$total',
                style: theme.textTheme.displayMedium?.copyWith(
                  fontSize: 34,
                  height: 1.1,
                  letterSpacing: -0.6,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '集',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: design.secondaryLabel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // A fixed height bounds the stretched day-bar row; the card lives in
          // an unbounded SliverToBoxAdapter, so minHeight alone would forward
          // infinite height constraints to the Row's children.
          SizedBox(
            height: 86,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                for (final day in week)
                  Expanded(
                    child: _DayBar(
                      day: day,
                      most: most,
                      today: day == week.last,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.most,
    required this.today,
  });

  final WatchedDay day;
  final int most;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final primary = theme.colorScheme.primary;
    final label = today ? '今天' : '周${'一二三四五六日'[day.date.weekday - 1]}';
    final fraction = (day.episodes / most).clamp(0.0, 1.0);

    return Semantics(
      label: '$label ${day.episodes} 集',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            '${day.episodes}',
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              color: day.episodes == 0
                  ? design.tertiaryLabel
                  : (today ? primary : design.secondaryLabel),
              fontWeight: today ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = math.min(constraints.maxWidth, 22.0);
                final minHeight = day.episodes == 0 ? 0.0 : trackWidth;
                final barHeight = math.min(
                  constraints.maxHeight,
                  math.max(minHeight, constraints.maxHeight * fraction),
                );
                return Center(
                  child: Container(
                    width: trackWidth,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: design.quaternaryFill,
                      borderRadius: BorderRadius.circular(trackWidth / 2),
                    ),
                    child: Container(
                      width: trackWidth,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: today
                            ? primary
                            : primary.withValues(alpha: 0.32),
                        borderRadius: BorderRadius.circular(trackWidth / 2),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 11,
                color: today ? theme.colorScheme.onSurface : design.secondaryLabel,
                fontWeight: today ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
