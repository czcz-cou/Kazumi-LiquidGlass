import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:window_manager/window_manager.dart';

import 'package:kazumi/bean/appbar/drag_to_move_bar.dart' as dtb;
import 'package:kazumi/bean/appbar/kazumi_large_title_bar.dart';
import 'package:kazumi/bean/card/bangumi_info_card.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/info/info_actions_menu.dart';
import 'package:kazumi/pages/info/info_controller.dart';
import 'package:kazumi/pages/info/info_tabview.dart';
import 'package:kazumi/pages/info/rating_review_dialog.dart';
import 'package:kazumi/pages/info/source_sheet.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class InfoPage extends StatefulWidget {
  const InfoPage({
    super.key,
    required this.inputBangumiItem,
    required this.infoController,
    required this.pluginsController,
  });

  final BangumiItem inputBangumiItem;
  final InfoController infoController;
  final PluginsController pluginsController;

  @override
  State<InfoPage> createState() => _InfoPageState();
}

class _InfoPageState extends State<InfoPage>
    with SingleTickerProviderStateMixin, KazumiDialogOwner {
  static const List<String> _infoTabs = <String>[
    '概览',
    '吐槽',
    '角色',
    '关联',
    '制作人员',
  ];
  static const Duration _minimumBangumiInfoLoadingDuration = Duration(
    milliseconds: 600,
  );

  InfoController get infoController => widget.infoController;
  late final TabController infoTabController;
  late final bool showRating;

  bool commentsIsLoading = false;
  bool charactersIsLoading = false;
  bool commentsQueryTimeout = false;
  bool commentsHasLoaded = false;
  bool charactersQueryTimeout = false;
  bool charactersIsEmpty = false;
  bool staffIsLoading = false;
  bool staffQueryTimeout = false;
  bool staffIsEmpty = false;
  bool _showBangumiInfoSkeleton = false;

  bool get _isShowingBangumiInfoSkeleton =>
      infoController.isLoading || _showBangumiInfoSkeleton;

  bool _needsBangumiInfoRefresh(BangumiItem bangumiItem) {
    final votesCount = bangumiItem.votesCount;
    final missingVoteDistribution =
        votesCount.isEmpty || bangumiItem.votes <= 0 || votesCount.length < 10;
    return bangumiItem.summary == '' || missingVoteDistribution;
  }

  Future<void> loadCharacters() async {
    if (charactersIsLoading) return;
    setState(() {
      charactersIsLoading = true;
      charactersQueryTimeout = false;
      charactersIsEmpty = false;
    });
    try {
      await infoController.queryBangumiCharactersByID(
        infoController.bangumiItem.id,
      );
      if (mounted) {
        setState(() {
          charactersIsLoading = false;
          if (infoController.characterList.isEmpty) {
            charactersIsEmpty = true;
          }
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load characters', error: e);
      if (mounted) {
        setState(() {
          charactersIsLoading = false;
          charactersQueryTimeout = true;
        });
      }
    }
  }

  Future<void> loadStaff() async {
    if (staffIsLoading) return;
    setState(() {
      staffIsLoading = true;
      staffQueryTimeout = false;
      staffIsEmpty = false;
    });
    try {
      await infoController.queryBangumiStaffsByID(
        infoController.bangumiItem.id,
      );
      if (mounted) {
        setState(() {
          staffIsLoading = false;
          if (infoController.staffList.isEmpty) {
            staffIsEmpty = true;
          }
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load staff', error: e);
      if (mounted) {
        setState(() {
          staffIsLoading = false;
          staffQueryTimeout = true;
        });
      }
    }
  }

  Future<void> loadRelations() async {
    try {
      await infoController.queryBangumiRelationsByID(
        infoController.bangumiItem.id,
      );
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load relations', error: e);
    }
  }

  Future<void> loadMoreComments({bool loadMore = false}) async {
    if (commentsIsLoading) return;
    setState(() {
      commentsIsLoading = true;
      commentsQueryTimeout = false;
    });
    try {
      await infoController.queryBangumiCommentsByID(
        infoController.bangumiItem.id,
        refresh: !loadMore,
      );
      if (mounted) {
        setState(() {
          commentsIsLoading = false;
          commentsHasLoaded = true;
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load comments', error: e);
      if (mounted) {
        setState(() {
          commentsIsLoading = false;
          commentsQueryTimeout = true;
        });
      }
    }
  }

  Future<void> _openReviewEditor() async {
    if (dialogs.isRunning) return;
    if (!infoController.reviewsEnabled) {
      KazumiDialog.showToast(message: '请先开启 Bangumi 同步');
      return;
    }
    final localType = infoController.collectController.getCollectType(
      infoController.bangumiItem,
    );
    if (localType == 0) {
      KazumiDialog.showToast(message: '请先追番');
      return;
    }
    await dialogs.run((task) async {
      final submit = infoController.reviewSubmitter(localType);
      final draft = await task.loading(
        action: infoController.loadReview,
        message: '正在加载最新评价…',
        barrierDismissible: isDesktop(),
      );
      final editing = draft?.hasReviewContent ?? false;
      final submitted = await task.wait(
        showRatingReviewDialog(
          context,
          bangumiItem: infoController.bangumiItem,
          interest: draft,
          onSubmit: submit,
        ),
      );
      if (submitted == true && mounted) {
        KazumiDialog.showToast(
          context: context,
          message: editing ? '吐槽已更新' : '吐槽已发表',
        );
      }
    }, errorMessage: '无法获取最新评价，请稍后重试');
  }

  @override
  void initState() {
    super.initState();
    infoController.bangumiItem = widget.inputBangumiItem;
    infoController.characterList.clear();
    infoController.clearComments();
    infoController.staffList.clear();
    infoController.clearRelations();
    infoController.pluginSearchResponseList.clear();
    if (_needsBangumiInfoRefresh(infoController.bangumiItem)) {
      _showBangumiInfoSkeleton = true;
      _loadBangumiInfo();
    } else if (infoController.reviewsEnabled) {
      unawaited(
        infoController.loadReview().catchError((Object error) {
          KazumiLogger().w(
            'InfoPage: personal review refresh failed',
            error: error,
          );
          return null;
        }),
      );
    }
    infoTabController = TabController(length: _infoTabs.length, vsync: this);
    showRating = GStorage.getSetting(SettingsKeys.showRating);
    infoTabController.addListener(onInfoTabChanged);
  }

  void onInfoTabChanged() {
    final index = infoTabController.index;
    if (index == 1) {
      onCommentsTabSelected();
    }
    if (index == 2 &&
        infoController.characterList.isEmpty &&
        !charactersIsLoading &&
        !charactersIsEmpty &&
        !charactersQueryTimeout) {
      loadCharacters();
    }
    if (index == 3 && infoController.canLoadRelations) {
      loadRelations();
    }
    if (index == 4 &&
        infoController.staffList.isEmpty &&
        !staffIsLoading &&
        !staffIsEmpty &&
        !staffQueryTimeout) {
      loadStaff();
    }
  }

  Future<void> onCommentsTabSelected() async {
    final interest = infoController.interest;
    if (interest != null) {
      final updated = await infoController.fillInterestUserProfileIfNeeded();
      if (!mounted) return;
      if (updated) {
        setState(() {});
      }
    }
    if (infoController.commentsList.isEmpty &&
        !commentsIsLoading &&
        !commentsHasLoaded &&
        !commentsQueryTimeout) {
      loadMoreComments();
    }
  }

  @override
  void dispose() {
    infoTabController.removeListener(onInfoTabChanged);
    infoController.characterList.clear();
    infoController.clearComments();
    infoController.staffList.clear();
    infoController.clearRelations();
    infoController.pluginSearchResponseList.clear();
    infoTabController.dispose();
    super.dispose();
  }

  Future<void> _loadBangumiInfo() async {
    final loadingStartedAt = DateTime.now();
    try {
      // Attach metadata without replacing rendered image URLs.
      await infoController.queryBangumiInfoByID(
        infoController.bangumiItem.id,
        type: 'attach',
      );
    } catch (e) {
      KazumiLogger().e(
        'InfoPage: failed to query bangumi info by ID',
        error: e,
      );
    } finally {
      if (mounted) {
        await _waitForMinimumBangumiInfoLoadingDuration(loadingStartedAt);
      }
      if (mounted) {
        setState(() {
          _showBangumiInfoSkeleton = false;
        });
      }
    }
  }

  void _startWatching() {
    if (widget.pluginsController.pluginList.isEmpty) {
      KazumiDialog.showToast(
        message: '还没有规则，无法开始观看',
        showActionButton: true,
        actionLabel: '添加规则',
        onActionPressed: () {
          if (mounted) context.pushNamed('/settings/plugin/');
        },
        duration: const Duration(seconds: 4),
      );
      return;
    }
    showAdaptiveBottomSheet<void>(
      context: context,
      maxHeightFactor: 0.88,
      builder: (_) => SourceSheet(infoController: infoController),
    );
  }

  Future<void> _waitForMinimumBangumiInfoLoadingDuration(
    DateTime loadingStartedAt,
  ) async {
    final elapsed = DateTime.now().difference(loadingStartedAt);
    final remaining = _minimumBangumiInfoLoadingDuration - elapsed;
    if (remaining > Duration.zero) {
      await Future.delayed(remaining);
    }
  }

  Widget _buildAppleLargeTitleBar(
    BuildContext context, {
    required double topOffset,
    required double tabsHeight,
    required bool showWindowButton,
    required bool showRating,
    required bool innerBoxIsScrolled,
  }) {
    final name = infoController.bangumiItem.nameCn == ''
        ? infoController.bangumiItem.name
        : infoController.bangumiItem.nameCn;
    final liquidGlass = isLiquidGlassEnabled(context);
    return KazumiLargeTitleBar(
      title: name,
      leadingWidth: liquidGlass ? 60 : null,
      leading: EmbeddedNativeControlArea(
        child: liquidGlass
            ? Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Center(
                  child: LiquidGlassCapsuleButton(
                    tooltip: '返回',
                    onPressed: () => context.maybePop(),
                    icon: KazumiIcons.arrowBackIosNewRounded.resolve(context),
                    // Floats over the cover art; clear glass adds its own 35%
                    // dimming scrim.
                    variant: LiquidGlassVariant.clear,
                    width: 40,
                    height: 40,
                    iconSize: 17,
                  ),
                ),
              )
            : IconButton(
                onPressed: () => context.maybePop(),
                icon: const Icon(CupertinoIcons.back),
              ),
      ),
      actions: [
        if (innerBoxIsScrolled)
          EmbeddedNativeControlArea(
            child: CollectButton(
              bangumiItem: infoController.bangumiItem,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        EmbeddedNativeControlArea(
          child: InfoActionsMenu(bangumiItem: infoController.bangumiItem),
        ),
        if (isDesktop() && !showWindowButton)
          CloseButton(onPressed: () => windowManager.close()),
        const SizedBox(width: 8),
      ],
      toolbarHeight: 48 + topOffset,
      expandedContentHeight: 308,
      stretch: true,
      showNavBarBackground: true,
      flexibleBackground: Observer(
        builder: (context) {
          if (_isShowingBangumiInfoSkeleton) return const SizedBox.shrink();
          return Padding(
            padding: EdgeInsets.only(bottom: tabsHeight),
            child: IgnorePointer(
              child: _InfoHeaderBackground(
                imageUrl: infoController.bangumiItem.images['large'] ?? '',
              ),
            ),
          );
        },
      ),
      expandedContent: Observer(
        builder: (context) {
          return EmbeddedNativeControlArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: BangumiInfoCardV(
                  personalRating: infoController.interest?.personalRating,
                  bangumiItem: infoController.bangumiItem,
                  isLoading: _isShowingBangumiInfoSkeleton,
                  showRating: showRating,
                ),
              ),
            ),
          );
        },
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(52),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: _AppleInfoTabBar(
            controller: infoTabController,
            tabs: _infoTabs,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showWindowButton = DesktopWindowConfig.showWindowButton;
    final topOffset = Platform.isMacOS && showWindowButton ? 22.0 : 0.0;
    final apple = usesAppleDesign(context);
    final tabsHeight = apple ? 52.0 : kTextTabBarHeight;
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
          return <Widget>[
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: apple
                  ? _buildAppleLargeTitleBar(
                      context,
                      topOffset: topOffset,
                      tabsHeight: tabsHeight,
                      showWindowButton: showWindowButton,
                      showRating: showRating,
                      innerBoxIsScrolled: innerBoxIsScrolled,
                    )
                  : SliverAppBar.medium(
                      title: EmbeddedNativeControlArea(
                        child: dtb.DragToMoveArea(
                          child: Container(
                            width: double.infinity,
                            alignment: apple
                                ? Alignment.center
                                : Alignment.centerLeft,
                            child: Text(
                              infoController.bangumiItem.nameCn == ''
                                  ? infoController.bangumiItem.name
                                  : infoController.bangumiItem.nameCn,
                            ),
                          ),
                        ),
                      ),
                      automaticallyImplyLeading: false,
                      scrolledUnderElevation: 0.0,
                      leadingWidth: isLiquidGlassEnabled(context) ? 60 : null,
                      leading: EmbeddedNativeControlArea(
                        child: isLiquidGlassEnabled(context)
                            ? Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Center(
                                  child: LiquidGlassCapsuleButton(
                                    tooltip: '返回',
                                    onPressed: () => context.maybePop(),
                                    icon: KazumiIcons.arrowBackIosNewRounded
                                        .resolve(context),
                                    // Floats over the cover art; clear glass adds
                                    // its own 35% dimming scrim.
                                    variant: LiquidGlassVariant.clear,
                                    width: 40,
                                    height: 40,
                                    iconSize: 17,
                                  ),
                                ),
                              )
                            : IconButton(
                                onPressed: () {
                                  context.maybePop();
                                },
                                icon: Icon(
                                  apple
                                      ? CupertinoIcons.back
                                      : Icons.arrow_back,
                                ),
                              ),
                      ),
                      actions: [
                        if (innerBoxIsScrolled)
                          EmbeddedNativeControlArea(
                            child: CollectButton(
                              bangumiItem: infoController.bangumiItem,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        EmbeddedNativeControlArea(
                          child: InfoActionsMenu(
                            bangumiItem: infoController.bangumiItem,
                          ),
                        ),
                        if (isDesktop() && !showWindowButton)
                          CloseButton(onPressed: () => windowManager.close()),
                        SizedBox(width: 8),
                      ],
                      toolbarHeight: kToolbarHeight + topOffset,
                      stretch: true,
                      centerTitle: apple,
                      expandedHeight:
                          308 + tabsHeight + kToolbarHeight + topOffset,
                      collapsedHeight:
                          tabsHeight +
                          kToolbarHeight +
                          MediaQuery.paddingOf(context).top +
                          topOffset,
                      flexibleSpace: FlexibleSpaceBar(
                        collapseMode: CollapseMode.pin,
                        background: Observer(
                          builder: (context) {
                            final showBangumiInfoSkeleton =
                                _isShowingBangumiInfoSkeleton;
                            return Stack(
                              children: [
                                if (!showBangumiInfoSkeleton)
                                  Positioned.fill(
                                    bottom: tabsHeight,
                                    child: IgnorePointer(
                                      child: _InfoHeaderBackground(
                                        imageUrl:
                                            infoController
                                                .bangumiItem
                                                .images['large'] ??
                                            '',
                                      ),
                                    ),
                                  ),
                                SafeArea(
                                  bottom: false,
                                  child: EmbeddedNativeControlArea(
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          kToolbarHeight,
                                          16,
                                          0,
                                        ),
                                        child: BangumiInfoCardV(
                                          personalRating: infoController
                                              .interest
                                              ?.personalRating,
                                          bangumiItem:
                                              infoController.bangumiItem,
                                          isLoading: showBangumiInfoSkeleton,
                                          showRating: showRating,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      forceElevated: apple ? false : innerBoxIsScrolled,
                      bottom: apple
                          ? PreferredSize(
                              preferredSize: const Size.fromHeight(52),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  2,
                                  16,
                                  10,
                                ),
                                child: _AppleInfoTabBar(
                                  controller: infoTabController,
                                  tabs: _infoTabs,
                                ),
                              ),
                            )
                          : TabBar(
                              controller: infoTabController,
                              isScrollable: true,
                              tabAlignment: TabAlignment.center,
                              dividerHeight: 0,
                              tabs: _infoTabs
                                  .map((name) => Tab(text: name))
                                  .toList(),
                            ),
                    ),
            ),
          ];
        },
        body: Observer(
          builder: (context) {
            final showBangumiInfoSkeleton = _isShowingBangumiInfoSkeleton;
            return InfoTabView(
              tabController: infoTabController,
              bangumiItem: infoController.bangumiItem,
              interest: infoController.interest,
              commentsQueryTimeout: commentsQueryTimeout,
              commentsHasLoaded: commentsHasLoaded,
              charactersQueryTimeout: charactersQueryTimeout,
              charactersIsEmpty: charactersIsEmpty,
              staffQueryTimeout: staffQueryTimeout,
              staffIsEmpty: staffIsEmpty,
              loadMoreComments: loadMoreComments,
              loadCharacters: loadCharacters,
              loadStaff: loadStaff,
              commentsList: infoController.commentsList.toList(growable: false),
              commentsIsLoading: commentsIsLoading,
              onWriteReview: _openReviewEditor,
              characterList: infoController.characterList,
              staffList: infoController.staffList,
              relationList: infoController.relationList,
              relationsIsLoading: infoController.relationsIsLoading,
              relationsQueryTimeout: infoController.relationsQueryTimeout,
              relationsHasLoaded: infoController.relationsHasLoaded,
              loadRelations: loadRelations,
              isLoading: showBangumiInfoSkeleton,
            );
          },
        ),
      ),
      floatingActionButton: isLiquidGlassEnabled(context)
          ? LiquidGlassCapsuleButton(
              tooltip: '开始观看',
              prominent: true,
              onPressed: _startWatching,
              label: '开始观看',
              icon: KazumiIcons.playArrowRounded.resolve(context),
              width: 144,
              height: 50,
              iconSize: 16,
            )
          : FloatingActionButton.extended(
              tooltip: '开始观看',
              onPressed: _startWatching,
              label: const Text('开始观看'),
              icon: Icon(
                apple ? CupertinoIcons.play_fill : Icons.play_arrow_rounded,
              ),
            ),
    );
  }
}

class _AppleInfoTabBar extends StatelessWidget {
  const _AppleInfoTabBar({required this.controller, required this.tabs});

  final TabController controller;
  final List<String> tabs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final dark = theme.brightness == Brightness.dark;
    final textScaler = MediaQuery.textScalerOf(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final selected = controller.index.clamp(0, tabs.length - 1).toInt();
        return LayoutBuilder(
          builder: (context, constraints) {
            // Measure every label at the user's Dynamic Type size; when the
            // equal-width segments would not fit the viewport the control
            // falls back to a horizontally scrolling row instead of shrinking
            // or ellipsizing its labels.
            var widestTab = 0.0;
            final painter = TextPainter(
              textDirection: Directionality.of(context),
              textScaler: textScaler,
              maxLines: 1,
            );
            for (final tab in tabs) {
              painter
                ..text = TextSpan(
                  text: tab,
                  style: AppleTextStyles.footnoteMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                )
                ..layout();
              widestTab = math.max(widestTab, painter.width);
            }
            painter.dispose();
            final segmentWidth = widestTab.ceilToDouble() + 32;
            final requiredWidth = segmentWidth * tabs.length + 4;
            final viewport = constraints.maxWidth;
            final control = CupertinoSlidingSegmentedControl<int>(
              groupValue: selected,
              backgroundColor: design.tertiaryFill,
              thumbColor: dark
                  ? design.palette.systemGray2
                  : design.palette.systemBackground,
              padding: const EdgeInsets.all(2),
              children: {
                for (var i = 0; i < tabs.length; i++)
                  i: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Text(
                      tabs[i],
                      maxLines: 1,
                      softWrap: false,
                      textScaler: textScaler,
                      style: AppleTextStyles.footnoteMedium.copyWith(
                        fontWeight: i == selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: i == selected
                            ? theme.colorScheme.onSurface
                            : design.secondaryLabel,
                      ),
                    ),
                  ),
              },
              onValueChanged: (value) {
                if (value != null && value != controller.index) {
                  controller.animateTo(value);
                }
              },
            );
            final Widget sized = viewport.isFinite && requiredWidth > viewport
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: requiredWidth, child: control),
                  )
                : SizedBox(width: viewport, child: control);
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: sized,
            );
          },
        );
      },
    );
  }
}

class _InfoHeaderBackground extends StatelessWidget {
  const _InfoHeaderBackground({required this.imageUrl});

  static const double _downsample = 0.5;
  static const double _blurSigma = 15.0;
  static const double _opacity = 0.4;
  static const double _edgeBleed = 32.0;
  static const double _bottomFeatherHeight = 48.0;

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width <= 0 || height <= 0) {
          return const SizedBox.shrink();
        }

        final rasterWidth = width * _downsample;
        final rasterHeight = (height + _edgeBleed) * _downsample;

        final backgroundColor = Theme.of(context).scaffoldBackgroundColor;

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShaderMask(
                shaderCallback: (bounds) {
                  return const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Colors.transparent],
                    stops: [0.8, 1],
                  ).createShader(bounds);
                },
                child: Align(
                  alignment: Alignment.topCenter,
                  child: RepaintBoundary(
                    child: Transform.scale(
                      scale: 1 / _downsample,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.low,
                      child: SizedBox(
                        width: rasterWidth,
                        height: rasterHeight,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: _blurSigma * _downsample,
                            sigmaY: _blurSigma * _downsample,
                          ),
                          child: NetworkImgLayer(
                            src: imageUrl,
                            width: rasterWidth,
                            height: rasterHeight,
                            fadeInDuration: Duration.zero,
                            fadeOutDuration: Duration.zero,
                            filterQuality: FilterQuality.low,
                            color: Colors.white.withValues(alpha: _opacity),
                            colorBlendMode: BlendMode.modulate,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _bottomFeatherHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        backgroundColor.withValues(alpha: 0),
                        backgroundColor.withValues(alpha: 0.55),
                        backgroundColor,
                      ],
                      stops: const [0, 0.72, 1],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
