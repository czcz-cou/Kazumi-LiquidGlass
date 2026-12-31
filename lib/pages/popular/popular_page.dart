import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/bangumi_mirror_error_widget.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/popular/popular_controller.dart';
import 'package:kazumi/bean/card/bangumi_card.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:window_manager/window_manager.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:kazumi/bean/appbar/drag_to_move_bar.dart' as dtb;
import 'package:kazumi/bean/appbar/kazumi_large_title_bar.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class PopularPage extends StatefulWidget {
  const PopularPage({super.key, required this.controller});

  final PopularController controller;

  @override
  State<PopularPage> createState() => _PopularPageState();
}

class _PopularPageState extends State<PopularPage> {
  late final ScrollController scrollController;
  bool _showBackToTop = false;
  PopularController get popularController => widget.controller;

  @override
  void initState() {
    super.initState();
    scrollController = ScrollController(
      initialScrollOffset: popularController.scrollOffset,
    );
    scrollController.addListener(scrollListener);
    if (popularController.trendList.isEmpty) {
      popularController.queryBangumiByTrend();
    }
  }

  @override
  void dispose() {
    scrollController.removeListener(scrollListener);
    scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop({Duration duration = const Duration(milliseconds: 350)}) {
    if (!scrollController.hasClients) return;
    // Reduce Motion: jump straight to the top instead of animating a long
    // scroll across the whole grid.
    if (MediaQuery.disableAnimationsOf(context)) {
      scrollController.jumpTo(0);
      return;
    }
    scrollController.animateTo(0, duration: duration, curve: Curves.easeOut);
  }

  void scrollListener() {
    popularController.scrollOffset = scrollController.offset;
    final position = scrollController.position;
    // HIG: show the back-to-top glass control only after the user has scrolled
    // past one full viewport.
    final showBackToTop =
        position.hasViewportDimension &&
        position.pixels > position.viewportDimension;
    if (showBackToTop != _showBackToTop && mounted) {
      setState(() => _showBackToTop = showBackToTop);
    }
    if (scrollController.position.pixels >=
            scrollController.position.maxScrollExtent - 200 &&
        !popularController.isLoadingMore) {
      KazumiLogger().i(
        'PopularPageController: Fetching next recommendation batch',
      );
      if (popularController.currentTag != '') {
        popularController.queryBangumiByTag();
      } else {
        popularController.queryBangumiByTrend();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        controller: scrollController,
        slivers: [
          buildSliverAppBar(),
          SliverToBoxAdapter(
            // Fixed 20 pt slot: the loading state must not change the height
            // of this sliver, otherwise the whole grid jumps down 16 pt every
            // time the next page starts loading.
            child: SizedBox(
              height: 20,
              child: Observer(
                builder: (_) => AnimatedOpacity(
                  opacity: popularController.isLoadingMore ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: popularController.isLoadingMore
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Center(
                            child: usesAppleDesign(context)
                                ? const CupertinoActivityIndicator(radius: 8)
                                : const LinearProgressIndicator(minHeight: 4),
                          ),
                        )
                      : const SizedBox.expand(),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              StyleString.cardSpace,
              0,
              StyleString.cardSpace,
              0,
            ),
            sliver: Observer(
              builder: (_) {
                if (popularController.isTimeOut) {
                  return SliverToBoxAdapter(
                    child: SizedBox(
                      height: 400,
                      child: BangumiMirrorErrorWidget(
                        onRetry: () {
                          if (popularController.trendList.isEmpty) {
                            popularController.queryBangumiByTrend();
                          } else {
                            popularController.queryBangumiByTag();
                          }
                        },
                        onSettingsReturned: () {
                          if (mounted) {
                            setState(() {});
                          }
                        },
                      ),
                    ),
                  );
                }
                return contentGrid(
                  (popularController.currentTag == '')
                      ? popularController.trendList
                      : popularController.bangumiList,
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: isLiquidGlassEnabled(context)
          ? (_showBackToTop
                ? Padding(
                    // Outer Scaffold already forwards the floating tab bar
                    // height via MediaQuery.padding.bottom; add only small
                    // breathing room.
                    padding: const EdgeInsets.only(bottom: 4),
                    child: LiquidGlassCapsuleButton(
                      tooltip: '回到顶部',
                      onPressed: _scrollToTop,
                      icon: usesAppleDesign(context)
                          ? CupertinoIcons.arrow_up
                          : KazumiIcons.arrowUpwardRounded.resolve(context),
                      width: 48,
                      height: 48,
                      iconSize: 18,
                    ),
                  )
                : null)
          : FloatingActionButton(
              onPressed: () => scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
              ),
              child: Icon(
                usesAppleDesign(context)
                    ? CupertinoIcons.arrow_up
                    : KazumiIcons.arrowUpward.resolve(context),
              ),
            ),
    );
  }

  Widget contentGrid(List<BangumiItem> bangumiList) {
    int crossCount = 3;
    if (MediaQuery.sizeOf(context).width > LayoutBreakpoint.compact['width']!) {
      crossCount = 5;
    }
    if (MediaQuery.sizeOf(context).width > LayoutBreakpoint.medium['width']!) {
      crossCount = 6;
    }
    final bottomPadding = isLiquidGlassEnabled(context)
        ? 16 + MediaQuery.paddingOf(context).bottom
        : 8.0;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(8, 8, 8, bottomPadding),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          // 行间距
          mainAxisSpacing: StyleString.cardSpace - 2,
          // 列间距
          crossAxisSpacing: StyleString.cardSpace,
          // 列数
          crossAxisCount: crossCount,
          mainAxisExtent:
              MediaQuery.of(context).size.width / crossCount / 0.65 +
              MediaQuery.textScalerOf(context).scale(32.0),
        ),
        delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
          return bangumiList.isNotEmpty
              ? BangumiCardV(bangumiItem: bangumiList[index])
              : null;
        }, childCount: bangumiList.isNotEmpty ? bangumiList.length : 10),
      ),
    );
  }

  Widget buildSliverAppBar() {
    if (usesAppleDesign(context)) return _buildAppleSliverAppBar();
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    // On Apple platforms the title follows the user's Dynamic Type size
    // without clamping; the toolbar and expanded bar grow with it so the tag
    // menu button never clips or overflows. Other platforms keep the original
    // fixed bar and 1.34x clamp.
    final apple = usesAppleDesign(context);
    final baseScaler = MediaQuery.textScalerOf(context);
    final textScaler = apple
        ? baseScaler
        : baseScaler.clamp(maxScaleFactor: 1.34);
    final menuHeight = apple
        ? math.max(48.0, textScaler.scale(28) * (25 / 20) + 12)
        : 48.0;
    final toolbarHeight = apple ? math.max(72.0, menuHeight + 16) : 72.0;
    final expandedHeight = apple ? math.max(120.0, toolbarHeight + 48) : 120.0;
    final collapsible =
        size.width < LayoutBreakpoint.compact['width']! &&
        size.height > size.width;
    final liquidGlass = isLiquidGlassEnabled(context);
    return SliverAppBar(
      pinned: true,
      stretch: collapsible,
      toolbarHeight: toolbarHeight,
      expandedHeight: collapsible ? expandedHeight : null,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: liquidGlass ? Colors.transparent : null,
      backgroundColor: liquidGlass ? Colors.transparent : null,
      titleSpacing: 0,
      centerTitle: false,
      systemOverlayStyle: SysAppBar.overlayStyleOf(context),
      actions: buildActions(),
      title: null,
      flexibleSpace: Stack(
        fit: StackFit.expand,
        children: [
          if (liquidGlass) const KazumiNavBarBackground(),
          SafeArea(
            child: dtb.DragToMoveArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final t =
                      ((constraints.maxHeight - toolbarHeight) /
                              (expandedHeight - toolbarHeight))
                          .clamp(0.0, 1.0);
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: 16,
                        top: 8,
                        bottom: 8,
                        right: liquidGlass ? 116 : 60,
                      ),
                      child: SizedBox(
                        height: menuHeight,
                        child: Observer(
                          builder: (_) {
                            final bool isTrend =
                                popularController.currentTag == '';
                            return KazumiMenuButton(
                              animated: true,
                              style: const MenuStyle(
                                maximumSize: WidgetStatePropertyAll(
                                  Size(240, 350),
                                ),
                              ),
                              menuChildren: [
                                for (final tag in ['', ...defaultAnimeTags])
                                  KazumiMenuItem(
                                    label: tag.isEmpty ? '热门番组' : tag,
                                    selected:
                                        tag == popularController.currentTag,
                                    onPressed: () => _selectTag(tag),
                                  ),
                              ],
                              builder: (context, toggle) => InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: toggle,
                                overlayColor: KazumiDesignTokens.rowOverlay(
                                  context,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isTrend
                                          ? '热门番组'
                                          : popularController.currentTag,
                                      textScaler: textScaler,
                                      style: theme.textTheme.headlineMedium!
                                          .copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontSize: lerpDouble(24, 28, t),
                                          ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      usesAppleDesign(context)
                                          ? CupertinoIcons.chevron_down
                                          : KazumiIcons.expandMoreRounded
                                                .resolve(context),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleSliverAppBar() {
    final size = MediaQuery.sizeOf(context);
    final collapsible =
        size.width < LayoutBreakpoint.compact['width']! &&
        size.height > size.width;
    final liquidGlass = isLiquidGlassEnabled(context);
    final design = KazumiDesignTokens.of(context);
    return KazumiLargeTitleBar(
      title: '热门番组',
      stretch: collapsible,
      backgroundColor: design.groupedBackground,
      showNavBarBackground: liquidGlass,
      actions: buildActions(),
      titleBuilder: (context, style) {
        final large = (style.fontSize ?? 34) >= 28;
        final color = style.color ?? design.label;
        return Observer(
          builder: (_) {
            final bool isTrend = popularController.currentTag == '';
            final label = isTrend ? '热门番组' : popularController.currentTag;
            return KazumiMenuButton(
              animated: true,
              style: const MenuStyle(
                maximumSize: WidgetStatePropertyAll(Size(240, 350)),
              ),
              menuChildren: [
                for (final tag in ['', ...defaultAnimeTags])
                  KazumiMenuItem(
                    label: tag.isEmpty ? '热门番组' : tag,
                    selected: tag == popularController.currentTag,
                    onPressed: () => _selectTag(tag),
                  ),
              ],
              builder: (context, toggle) => Semantics(
                button: true,
                label: '$label 切换番剧标签',
                onTap: toggle,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: toggle,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: large ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.chevron_down,
                        size: MediaQuery.textScalerOf(
                          context,
                        ).scale((style.fontSize ?? 17) * 0.58),
                        color: color,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> buildActions() {
    final apple = usesAppleDesign(context);
    if (isLiquidGlassEnabled(context)) {
      return <Widget>[
        if (MediaQuery.of(context).orientation == Orientation.portrait) ...[
          Center(
            child: LiquidGlassCapsuleButton(
              tooltip: '搜索',
              onPressed: () => context.pushNamed('/search/'),
              icon: apple ? CupertinoIcons.search : Icons.search,
              width: 40,
              height: 40,
              iconSize: 16,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Center(
          child: LiquidGlassCapsuleButton(
            tooltip: '历史记录',
            onPressed: () => context.pushNamed('/settings/history/'),
            icon: apple ? CupertinoIcons.clock : Icons.history,
            width: 40,
            height: 40,
            iconSize: 16,
          ),
        ),
        const SizedBox(width: 12),
      ];
    }
    return <Widget>[
      if (MediaQuery.of(context).orientation == Orientation.portrait)
        IconButton(
          tooltip: '搜索',
          onPressed: () => context.pushNamed('/search/'),
          icon: Icon(apple ? CupertinoIcons.search : Icons.search),
        ),
      IconButton(
        tooltip: '历史记录',
        onPressed: () => context.pushNamed('/settings/history/'),
        icon: Icon(apple ? CupertinoIcons.clock : Icons.history),
      ),
      if (isDesktop() && !DesktopWindowConfig.showWindowButton)
        IconButton(
          tooltip: '退出',
          onPressed: () => windowManager.close(),
          icon: Icon(apple ? CupertinoIcons.xmark : Icons.close),
        ),
      if (isDesktop()) const SizedBox(width: 8),
    ];
  }

  Future<void> _selectTag(String selected) async {
    if (!mounted || selected == popularController.currentTag) return;
    _scrollToTop(duration: const Duration(milliseconds: 250));
    popularController.setCurrentTag(selected);
    if (selected.isEmpty) {
      popularController.clearBangumiList();
      if (popularController.trendList.isEmpty) {
        await popularController.queryBangumiByTrend();
      }
    } else {
      await popularController.queryBangumiByTag(type: 'init');
    }
  }
}
