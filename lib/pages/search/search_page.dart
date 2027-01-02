import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/appbar/drag_to_move_bar.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/destructive_confirm_dialog.dart';
import 'package:kazumi/bean/dialog/material_bottom_sheet.dart';
import 'package:kazumi/bean/widget/bangumi_mirror_error_widget.dart';
import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/date_time.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/utils/keyboard.dart';
import 'package:kazumi/utils/search_parser.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

part 'search_filters.dart';
part 'search_widgets.dart';

const _searchFieldHeight = 56.0;

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.controller,
    this.initialQuery = '',
  });

  final SearchPageController controller;
  final String initialQuery;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  static const _fieldGap = 8.0;

  /// Trigger autofocus once the push slide is ~98% across the screen (~310 ms
  /// into the 500 ms Cupertino transition) instead of waiting for the full
  /// deceleration tail, eliminating the dead pause before the keyboard rises
  /// while keeping the initial slide free of keyboard inset rebuilds.
  static const double _autoFocusProgressThreshold = 0.62;

  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  final _scrolledUnder = ValueNotifier(false);
  Timer? _refineTimer;
  String? _submittedQuery;
  bool _autoFocusArmed = false;
  Animation<double>? _routeAnimation;
  VoidCallback? _routeTickListener;
  AnimationStatusListener? _routeStatusListener;

  SearchPageController get _controller => widget.controller;
  bool get _hasSearched => _submittedQuery != null;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _controller.loadSearchHistories();
    if (widget.initialQuery.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(widget.initialQuery);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _armAutoFocus();
  }

  /// Opens the keyboard only once the push transition has settled.
  ///
  /// `autofocus: true` requests focus during the incoming route's first
  /// build, so the iOS keyboard animation and the view-inset rebuilds it
  /// causes land on the same frame as the route's first layout — read as the
  /// slide hitching right as it starts. Waiting for the route animation to
  /// complete keeps the transition clean and still raises the keyboard as
  /// soon as the page comes to rest.
  void _armAutoFocus() {
    if (_autoFocusArmed || widget.initialQuery.isNotEmpty) return;
    _autoFocusArmed = true;
    final animation = ModalRoute.of(context)?.animation;
    if (animation != null) {
      _routeAnimation = animation;
      _routeTickListener = () {
        if (animation.value >= _autoFocusProgressThreshold) {
          _focusIfRoutePresented();
        }
      };
      _routeStatusListener = (status) {
        if (status != AnimationStatus.completed) return;
        _focusIfRoutePresented();
      };
      animation.addListener(_routeTickListener!);
      animation.addStatusListener(_routeStatusListener!);
    }
    // A pushed route is first built offstage with its animation pinned to
    // 1.0 (a hero measuring pass), so its animation already reads "completed"
    // during that build. Re-check after the frame and require the route to
    // actually be on stage; that also covers routes with no transition.
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusIfRoutePresented());
  }

  void _focusIfRoutePresented() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.offstage) return;
    final animation = route?.animation;
    if (animation != null &&
        !animation.isCompleted &&
        animation.value < _autoFocusProgressThreshold) {
      return;
    }
    _detachRouteListener();
    if (!_inputFocus.hasFocus) _inputFocus.requestFocus();
  }

  void _detachRouteListener() {
    final tick = _routeTickListener;
    if (tick != null) _routeAnimation?.removeListener(tick);
    final listener = _routeStatusListener;
    if (listener != null) _routeAnimation?.removeStatusListener(listener);
    _routeAnimation = null;
    _routeTickListener = null;
    _routeStatusListener = null;
  }

  @override
  void dispose() {
    _detachRouteListener();
    _refineTimer?.cancel();
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    _scrolledUnder.dispose();
    super.dispose();
  }

  void _writeInput(String value) {
    if (_input.text == value) return;
    _input.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  /// Query tokens in the field replace the matching filters.
  SearchFilterState _typedFilters() {
    final filters = _controller.filters;
    final typed = SearchParser(_input.text).toFilterState();
    if (typed.isIdSearch) return SearchFilterState(id: typed.id);
    final dated = typed.season.isNotEmpty || typed.dateRange != null;
    return filters.copyWith(
      id: '',
      keyword: typed.keyword,
      tags: {...filters.tags, ...typed.tags}.toList(),
      sort: typed.sort == 'heat' ? null : typed.sort,
      season: dated ? typed.season : filters.season,
      dateRange: dated ? typed.dateRange : filters.dateRange,
      rankRange: typed.rankRange ?? filters.rankRange,
      scoreRange: typed.scoreRange ?? filters.scoreRange,
      weekdays: typed.weekdays.isEmpty ? null : typed.weekdays,
    );
  }

  bool _hasFacets(SearchFilterState filters) =>
      filters.copyWith(sort: 'heat').hasAdvancedFilters;

  void _open(String query) => _search(SearchParser(query).toFilterState());

  void _edit(SearchFilterState filters) {
    _controller.setFilters(filters);
    _refineTimer?.cancel();
    _refineTimer = Timer(const Duration(milliseconds: 300), _applyFilters);
  }

  void _applyFilters() {
    var filters = _typedFilters();
    if (filters.isIdSearch) filters = _controller.filters.copyWith(id: '');
    if (filters.keyword.isEmpty && !_hasFacets(filters)) return _reset();
    _search(filters, type: _hasSearched ? 'refine' : 'init');
  }

  void _search(SearchFilterState filters, {String type = 'init'}) {
    _refineTimer?.cancel();
    final query = SearchParser.fromFilterState(filters);
    if (query.isEmpty) return _reset();
    if (type == 'init') _inputFocus.unfocus();
    _controller.setFilters(filters);
    _writeInput(filters.isIdSearch ? query : filters.keyword);
    setState(() => _submittedQuery = query);
    _controller.searchBangumi(query, type: type);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _reset() {
    _refineTimer?.cancel();
    _controller.setFilters(const SearchFilterState());
    _writeInput('');
    setState(() => _submittedQuery = null);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _onScroll() {
    _scrolledUnder.value = _scroll.position.extentBefore > 0;
    if (_scroll.position.extentAfter <= 360) _loadMore();
  }

  void _loadMore() {
    final query = _submittedQuery;
    if (query != null) _controller.searchBangumi(query);
  }

  Future<void> _showFacet(_Facet facet) async {
    _inputFocus.unfocus();
    final before = SearchParser.fromFilterState(_controller.filters);
    await showAdaptiveBottomSheet<void>(
      context: context,
      builder: (_) => _FacetSheet(controller: _controller, facet: facet),
    );
    if (!mounted) return;
    if (SearchParser.fromFilterState(_controller.filters) != before) {
      _applyFilters();
    }
  }

  Future<void> _imageSearch() async {
    _inputFocus.unfocus();
    final result = await context.pushNamed('/search/image');
    if (!mounted || result is! String || result.isEmpty) return;
    _open(result);
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDestructiveConfirmDialog(
      context,
      icon: KazumiIcons.deleteSweepOutlined.resolve(context),
      title: '清空搜索记录？',
      confirmLabel: '清空',
    );
    if (confirmed) await _controller.clearSearchHistory();
  }

  Widget _appleSearchAction({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    if (isLiquidGlassEnabled(context)) {
      return LiquidGlassCapsuleButton(
        tooltip: tooltip,
        icon: icon,
        width: 40,
        height: 40,
        iconSize: 19,
        onPressed: onPressed,
      );
    }
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(44),
        onPressed: onPressed,
        child: Icon(icon, size: 24, color: colors.primary),
      ),
    );
  }

  Widget _buildAppleSearchField(bool raised) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_input, _scrolledUnder]),
      builder: (context, _) => Row(
        children: [
          _appleSearchAction(
            tooltip: '返回',
            icon: CupertinoIcons.back,
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: CupertinoSearchTextField(
                controller: _input,
                focusNode: _inputFocus,
                // Focus is requested by _armAutoFocus once the route
                // transition completes; see the note there.
                autofocus: false,
                placeholder: '搜索番剧',
                suffixMode: OverlayVisibilityMode.always,
                style: TextStyle(fontSize: 17, color: colors.onSurface),
                placeholderStyle: TextStyle(
                  fontSize: 17,
                  color: design.tertiaryLabel,
                ),
                backgroundColor: raised && _scrolledUnder.value
                    ? colors.surfaceContainer
                    : design.tertiaryFill,
                borderRadius: BorderRadius.circular(12),
                itemColor: design.secondaryLabel,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onTap: reopenKeyboard,
                onSubmitted: (_) => _search(_typedFilters()),
                onSuffixTap: () {
                  _reset();
                  _inputFocus.requestFocus();
                  reopenKeyboard();
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          _appleSearchAction(
            tooltip: '以图搜番',
            icon: CupertinoIcons.photo_on_rectangle,
            onPressed: _imageSearch,
          ),
        ],
      ),
    );
  }

  Widget _searchField({required bool raised}) {
    if (usesAppleDesign(context)) return _buildAppleSearchField(raised);
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([_input, _scrolledUnder]),
      builder: (context, _) => SearchBar(
        controller: _input,
        focusNode: _inputFocus,
        autoFocus: widget.initialQuery.isEmpty,
        hintText: '搜索番剧',
        textInputAction: TextInputAction.search,
        constraints: const BoxConstraints(minHeight: _searchFieldHeight),
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(raised && _scrolledUnder.value
            ? colors.surfaceBright
            : colors.surfaceContainerHigh),
        padding:
            const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
        leading: IconButton(
          tooltip: '返回',
          style: _touchTarget,
          onPressed: () => Navigator.maybePop(context),
          icon: Icon(KazumiIcons.arrowBackRounded.resolve(context)),
        ),
        trailing: [
          if (_input.text.isNotEmpty || _hasSearched)
            IconButton(
              tooltip: '清空搜索',
              style: _touchTarget,
              onPressed: () {
                _reset();
                _inputFocus.requestFocus();
                reopenKeyboard();
              },
              icon: Icon(KazumiIcons.closeRounded.resolve(context)),
            ),
          IconButton(
            tooltip: '以图搜番',
            style: _touchTarget,
            onPressed: _imageSearch,
            icon: Icon(KazumiIcons.imageSearchRounded.resolve(context)),
          ),
        ],
        onTap: reopenKeyboard,
        onSubmitted: (_) => _search(_typedFilters()),
      ),
    );
  }

  List<Widget> _historySlivers() {
    final histories = _controller.searchHistories.toList();
    if (histories.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: GeneralEmptyState(
            icon: KazumiIcons.historyRounded.resolve(context),
            title: '还没有搜索记录',
          ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: _ListHeader(
          title: '最近搜索',
          action: TextButton(
            onPressed: _clearHistory,
            child: const Text('清空'),
          ),
        ),
      ),
      SliverList.separated(
        itemCount: histories.length,
        separatorBuilder: (_, _) => SizedBox(
          height: usesAppleDesign(context) ? 0 : splitListRowGap,
        ),
        itemBuilder: (context, index) => SplitListRow(
          key: ValueKey(histories[index].key),
          first: index == 0,
          last: index == histories.length - 1,
          onTap: () => _open(histories[index].keyword),
          child: _HistoryTile(
            query: histories[index].keyword,
            onDelete: () => _controller.deleteSearchHistory(histories[index]),
          ),
        ),
      ),
    ];
  }

  List<Widget> _resultSlivers(double width) {
    final filters = _controller.filters;
    final allItems = _controller.bangumiList.toList();
    final hidden = {
      if (_controller.notShowWatchedBangumis)
        ..._controller.loadWatchedBangumiIds(),
      if (_controller.notShowAbandonedBangumis)
        ..._controller.loadAbandonedBangumiIds(),
    };
    final items = allItems.where((item) => !hidden.contains(item.id)).toList();
    final hiddenCount = allItems.length - items.length;
    final busy = _controller.isLoading;

    return [
      SliverToBoxAdapter(
        child: _ListHeader(
          title: '搜索结果',
          note: hiddenCount == 0 ? null : '已隐藏 $hiddenCount 部',
          action: filters.isIdSearch
              ? null
              : _SearchSortMenu(
                  value: filters.sort,
                  onChanged: (sort) => _edit(filters.copyWith(sort: sort)),
                ),
        ),
      ),
      if (items.isNotEmpty)
        _SearchResultGrid(items: items, width: width)
      else
        SliverFillRemaining(
          hasScrollBody: false,
          child: busy
              ? Center(
                  child: LoadingIndicator(
                    size: width >= LayoutBreakpoint.compact['width']! ? 64 : 48,
                    semanticsLabel: '正在搜索',
                  ),
                )
              : _controller.isTimeOut
                  ? BangumiMirrorErrorWidget(
                      onRetry: () => _search(filters),
                    )
                  : _emptyState(filters, hiddenCount),
        ),
      if (items.isNotEmpty)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 72,
            child: Center(
              child: busy
                  ? const LoadingIndicator()
                  : _controller.hasMoreSearchResults
                      ? TextButton(
                          onPressed: _loadMore,
                          child: const Text('加载更多'),
                        )
                      : null,
            ),
          ),
        ),
    ];
  }

  Widget _emptyState(SearchFilterState filters, int hiddenCount) =>
      hiddenCount > 0
          ? GeneralEmptyState(
              icon: KazumiIcons.visibilityOffRounded.resolve(context),
              title: '结果都被隐藏了',
              actions: [
                StateActionButton.tonal(
                  onPressed: () => _Facet.library.clear(_controller, _edit),
                  text: '显示全部',
                ),
              ],
            )
          : GeneralEmptyState(
              icon: KazumiIcons.searchOffRounded.resolve(context),
              title: '没有找到番剧',
              actions: [
                if (filters.keyword.isNotEmpty && _hasFacets(filters))
                  StateActionButton.tonal(
                    onPressed: () => _edit(SearchFilterState(
                      keyword: filters.keyword,
                      sort: filters.sort,
                    )),
                    text: '清除筛选',
                  ),
              ],
            );

  Widget _content({
    required EdgeInsets padding,
    required double width,
    Widget? leading,
  }) {
    return Observer(builder: (_) {
      final listed =
          _hasSearched ? _controller.bangumiList : _controller.searchHistories;
      return CustomScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (leading != null) SliverToBoxAdapter(child: leading),
          SliverPadding(
            padding: padding.copyWith(
              right: padding.right +
                  (_hasSearched
                      ? 0
                      : width - _SearchResultGrid.leadingWidth(width)),
              bottom: listed.isEmpty ? 0 : null,
            ),
            sliver: SliverMainAxisGroup(
              slivers: _hasSearched ? _resultSlivers(width) : _historySlivers(),
            ),
          ),
          // Keep keyboard inset adjustments isolated to this trailing spacer
          // so rising/falling keyboard frames do not relayout SysAppBar,
          // LiquidGlassCapsuleButtons or filter chips.
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) => SizedBox(
                height: MediaQuery.viewInsetsOf(context).bottom,
              ),
            ),
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final available = size.width - safe.horizontal;
    final wide = available >= LayoutBreakpoint.medium['width']!;
    final compact = available < LayoutBreakpoint.compact['width']!;
    final short = size.height < LayoutBreakpoint.compact['height']!;
    final margin = compact ? 16.0 : 24.0;
    final filterWidth = _FilterPane.widthFor(available);
    final paneWidth =
        available - margin * 2 - (wide ? filterWidth + margin : 0);
    final pinChips = !wide && !short;
    final chips = _FacetChips(
      controller: _controller,
      inset: margin,
      onOpen: _showFacet,
      onChanged: _edit,
    );
    final closeRow =
        wide && isDesktop() && !DesktopWindowConfig.showWindowButton;
    final top = compact || closeRow
        ? _fieldGap
        : short
            ? 16.0
            : 24.0;
    final background = Theme.of(context).scaffoldBackgroundColor;
    final results = Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: SysAppBar(
        automaticallyImplyLeading: false,
        showWindowButton: !closeRow,
        backgroundColor: wide ? background : null,
        toolbarHeight: top + _searchFieldHeight + _fieldGap,
        // SysAppBar already ends with a gap of 8 on desktop.
        titleSpacing: margin - 8,
        title: Padding(
          padding: EdgeInsets.only(
              left: 8, right: isDesktop() ? 0 : 8, top: top - _fieldGap),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: _SearchResultGrid.leadingWidth(paneWidth),
              child: _searchField(raised: !wide),
            ),
          ),
        ),
        bottom: pinChips
            ? PreferredSize(
                preferredSize: const Size.fromHeight(_FacetChips.height),
                child: SafeArea(top: false, bottom: false, child: chips),
              )
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _content(
          padding: EdgeInsets.fromLTRB(margin, 0, margin, margin + safe.bottom),
          width: paneWidth,
          leading: wide || pinChips ? null : chips,
        ),
      ),
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: closeRow
          ? SysAppBar(
              automaticallyImplyLeading: false,
              backgroundColor: background,
              toolbarHeight: 48,
            )
          : null,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Builder(
              builder: (context) => MediaQuery.removePadding(
                context: context,
                removeRight: wide,
                child: results,
              ),
            ),
          ),
          if (wide)
            Builder(
              builder: (context) => Padding(
                padding: EdgeInsets.only(
                  top: safe.top + EmbeddedNativeControlArea.offset + top,
                  right: safe.right + margin,
                  bottom:
                      safe.bottom +
                      margin +
                      MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: SizedBox(
                  width: filterWidth,
                  child: _FilterPane(controller: _controller, onChanged: _edit),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
