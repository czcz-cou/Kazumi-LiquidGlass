part of 'timeline_page.dart';

class _TimelineWeekSelector extends StatelessWidget {
  const _TimelineWeekSelector({
    required this.counts,
    this.todayIndex,
    this.isLoading = false,
  });

  final List<int> counts;
  final int? todayIndex;
  final bool isLoading;

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  static double heightFor(TextScaler scaler) =>
      40 + scaler.scale(20) + scaler.scale(16);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    // Apple platforms pick up the native segmented-control look: a light
    // gray track with a shadowed sliding thumb instead of the Material pill
    // with the elastic indicator.
    final apple = theme.platform == TargetPlatform.iOS ||
        theme.platform == TargetPlatform.macOS;
    final dark = theme.brightness == Brightness.dark;
    final trackColor = apple
        ? (dark ? const Color(0x3D787880) : const Color(0x1F787880))
        : colors.surfaceContainerLow;
    final thumbColor = dark ? const Color(0xFF636366) : const Color(0xFFFFFFFF);
    final unselectedLabelColor = apple
        ? (dark ? const Color(0x99EBEBF5) : const Color(0x993C3C43))
        : colors.onSurfaceVariant;
    final trackRadius = apple ? 10.0 : 28.0;
    final thumbRadius = apple ? 9.0 : 24.0;
    return LayoutBuilder(builder: (context, constraints) {
      final minTabWidth = (scaler.scale(14) * 2 + 16).clamp(48.0, 112.0);
      final scrollable = constraints.maxWidth - 8 < minTabWidth * 7;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(trackRadius),
        ),
        child: Padding(
          padding: EdgeInsets.all(apple ? 2 : 4),
          child: TabBar(
            isScrollable: scrollable,
            tabAlignment: scrollable ? TabAlignment.start : TabAlignment.fill,
            dividerHeight: 0,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: apple ? thumbColor : colors.primary,
              borderRadius: BorderRadius.circular(thumbRadius),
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
            unselectedLabelColor: unselectedLabelColor,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            labelStyle: apple
                ? theme.textTheme.labelSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  )
                : theme.textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
            unselectedLabelStyle: apple
                ? theme.textTheme.labelSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  )
                : null,
            overlayColor: apple
                ? null
                : WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.hovered) ||
                            states.contains(WidgetState.focused)
                        ? colors.primary.withValues(alpha: .08)
                        : null),
            splashBorderRadius: BorderRadius.circular(thumbRadius),
            tabs: [
              for (var day = 0; day < 7; day++)
                Tab(
                  height: heightFor(scaler) - 8,
                  child: Semantics(
                    label: '星期${_weekdays[day]}'
                        '${day == todayIndex ? '，今天' : ''}'
                        '${isLoading ? '，加载中' : '，${counts[day]}部'}',
                    excludeSemantics: true,
                    child: SizedBox(
                      width: scrollable ? minTabWidth : null,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(day == todayIndex ? '今天' : '周${_weekdays[day]}'),
                          const SizedBox(height: 4),
                          Text(
                            isLoading ? '—' : '${counts[day]}',
                            style: TextStyle(
                              fontSize: theme.textTheme.labelSmall?.fontSize,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}
