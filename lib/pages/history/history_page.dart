import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/dialog/destructive_confirm_dialog.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/pages/collect/collect_controller.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/history/history_list_view.dart';
import 'package:kazumi/pages/history/history_record_tile.dart';
import 'package:kazumi/services/player/history_playback_service.dart';
import 'package:kazumi/services/plugin/rule_engine_models.dart'
    show RuleCancelToken;
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.controller});

  final HistoryController controller;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const double _revealImagesThreshold = 0.62;

  bool _editing = false;
  bool _clearing = false;
  bool _imagesReady = false;
  bool _routeListenerArmed = false;
  final Set<String> _deleting = {};
  CollectController? _collectController;
  HistoryPlaybackService? _playbackService;
  Animation<double>? _routeAnimation;
  VoidCallback? _routeTickListener;
  AnimationStatusListener? _routeStatusListener;

  @override
  void initState() {
    super.initState();
    // Avoid blocking the push transition's first frame with a synchronous Hive
    // full-box scan when cached entries are already present; refresh after the
    // first frame instead.
    if (widget.controller.histories.isEmpty) {
      widget.controller.init();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.controller.init();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _armImageReveal();
  }

  void _armImageReveal() {
    if (_routeListenerArmed || _imagesReady) return;
    _routeListenerArmed = true;
    final animation = ModalRoute.of(context)?.animation;
    if (animation != null) {
      _routeAnimation = animation;
      _routeTickListener = () {
        if (animation.value >= _revealImagesThreshold) {
          _revealImagesIfPresented();
        }
      };
      _routeStatusListener = (status) {
        if (status != AnimationStatus.completed) return;
        _revealImagesIfPresented();
      };
      animation.addListener(_routeTickListener!);
      animation.addStatusListener(_routeStatusListener!);
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _revealImagesIfPresented(),
    );
  }

  void _revealImagesIfPresented() {
    if (!mounted || _imagesReady) return;
    final route = ModalRoute.of(context);
    if (route != null && route.offstage) return;
    final animation = route?.animation;
    if (animation != null &&
        !animation.isCompleted &&
        animation.value < _revealImagesThreshold) {
      return;
    }
    _detachRouteListener();
    setState(() => _imagesReady = true);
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
    super.dispose();
  }

  Future<void> _deleteHistory(History history) async {
    if (_clearing || _deleting.contains(history.key)) return;
    setState(() => _deleting.add(history.key));
    try {
      await widget.controller.deleteHistory(history);
      if (mounted && widget.controller.histories.isEmpty) {
        setState(() => _editing = false);
      }
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(context: context, message: '删除失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(history.key));
    }
  }

  Future<void> _clearHistory() async {
    if (_clearing || _deleting.isNotEmpty) return;
    final confirmed = await showDestructiveConfirmDialog(
      context,
      icon: KazumiIcons.deleteSweepOutlined.resolve(context),
      title: '清空历史记录？',
      message:
          '将删除全部 ${widget.controller.histories.length} 条观看记录，包括在线和缓存记录。此操作无法撤销。',
      confirmLabel: '清空全部',
    );
    if (!confirmed || !mounted) return;
    setState(() => _clearing = true);
    try {
      await widget.controller.clearAll();
      if (mounted) setState(() => _editing = false);
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(context: context, message: '清空失败，请稍后重试');
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  /// Toolbar actions: plain tinted text / glyph buttons on iOS (glass capsules
  /// when Liquid Glass is active), the Material tonal buttons elsewhere.
  List<Widget> _appBarActions(BuildContext context) {
    if (!usesAppleDesign(context)) {
      return [
        _editing
            ? FilledButton.tonal(
                onPressed:
                    _clearing ? null : () => setState(() => _editing = false),
                child: const Text('完成'),
              )
            : IconButton.filledTonal(
                tooltip: '管理历史记录',
                onPressed: () => setState(() => _editing = true),
                icon: Icon(KazumiIcons.editOutlined.resolve(context)),
              ),
        if (_editing)
          IconButton(
            tooltip: '清空全部历史记录',
            onPressed: _clearing || _deleting.isNotEmpty ? null : _clearHistory,
            icon: Icon(KazumiIcons.deleteSweepOutlined.resolve(context)),
          ),
      ];
    }
    final colors = Theme.of(context).colorScheme;
    final glass = isLiquidGlassEnabled(context);
    final toggleDone = _clearing ? null : () => setState(() => _editing = false);
    void startEditing() => setState(() => _editing = true);
    final clear = _clearing || _deleting.isNotEmpty ? null : _clearHistory;
    if (glass) {
      return [
        if (_editing) ...[
          LiquidGlassCapsuleButton(
            tooltip: '完成',
            label: '完成',
            icon: KazumiIcons.checkRounded.resolve(context),
            width: 86,
            height: 40,
            iconSize: 14,
            onPressed: toggleDone,
          ),
          const SizedBox(width: 8),
          LiquidGlassCapsuleButton(
            tooltip: '清空全部历史记录',
            icon: CupertinoIcons.delete,
            width: 40,
            height: 40,
            iconSize: 16,
            onPressed: clear,
          ),
        ] else
          LiquidGlassCapsuleButton(
            tooltip: '管理历史记录',
            icon: CupertinoIcons.pencil,
            width: 40,
            height: 40,
            iconSize: 16,
            onPressed: startEditing,
          ),
      ];
    }
    return [
      if (_editing) ...[
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(44, 44),
          onPressed: toggleDone,
          child: const Text(
            '完成',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        Tooltip(
          message: '清空历史记录',
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(44),
            onPressed: clear,
            child: Icon(CupertinoIcons.trash, size: 22, color: colors.primary),
          ),
        ),
      ] else
        Tooltip(
          message: '编辑历史记录',
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(44),
            onPressed: startEditing,
            child: Icon(CupertinoIcons.pencil, size: 22, color: colors.primary),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Observer(builder: (context) {
      final entries = widget.controller.histories.toList();
      final collectController = entries.isEmpty
          ? null
          : (_collectController ??= inject<CollectController>());
      final playbackService = entries.isEmpty
          ? null
          : (_playbackService ??= inject<HistoryPlaybackService>());
      // Track collectibles once at the page level instead of wrapping every
      // visible row in its own MobX Observer.
      collectController?.collectibles.length;
      return PopScope(
        canPop: !_editing,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _editing) {
            setState(() => _editing = false);
          }
        },
        child: Scaffold(
          appBar: SysAppBar(
            title: Text('历史记录',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            actions: [
              if (entries.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _appBarActions(context),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: HistoryListView(
              entries: entries,
              editing: _editing,
              itemBuilder: (history, borderRadius, wide) => _HistoryCard(
                history: history,
                borderRadius: borderRadius,
                editing: _editing,
                busy: _clearing || _deleting.contains(history.key),
                wide: wide,
                deferImage: !_imagesReady,
                collectController: collectController!,
                playbackService: playbackService!,
                collectType: CollectType.fromValue(
                  collectController.getCollectType(history.bangumiItem),
                ),
                onDelete: () => _deleteHistory(history),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _HistoryCard extends StatefulWidget {
  const _HistoryCard({
    required this.history,
    required this.onDelete,
    required this.editing,
    required this.busy,
    required this.borderRadius,
    required this.wide,
    required this.deferImage,
    required this.collectController,
    required this.playbackService,
    required this.collectType,
  });

  final History history;
  final bool editing;
  final bool busy;
  final Future<void> Function() onDelete;
  final BorderRadius borderRadius;
  final bool wide;
  final bool deferImage;
  final CollectController collectController;
  final HistoryPlaybackService playbackService;
  final CollectType collectType;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> with KazumiDialogOwner {
  bool _updatingCollect = false;

  Future<void> _play() async {
    if (widget.editing || widget.busy || dialogs.isRunning) return;
    await dialogs.run((task) async {
      final cancelToken = RuleCancelToken();
      final result = await task.loading(
        message: '获取中',
        barrierDismissible: isDesktop(),
        onCancel: cancelToken.cancel,
        action: () => widget.playbackService
            .open(widget.history, cancelToken: cancelToken),
      );
      switch (result) {
        case HistoryPlaybackReady(:final args):
          task.withContext(
              (context) => context.pushNamed('/video/', arguments: args));
        case HistoryPlaybackUnavailable(:final reason):
          KazumiDialog.showToast(message: reason);
      }
    }, errorMessage: '暂时无法继续播放，请稍后重试');
  }

  Future<void> _changeCollect(CollectType type) async {
    if (_updatingCollect) return;
    setState(() => _updatingCollect = true);
    try {
      await widget.collectController.addCollect(widget.history.bangumiItem,
          type: type.value);
    } catch (_) {
      KazumiDialog.showToast(message: '修改收藏状态失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _updatingCollect = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HistoryRecordTile(
      history: widget.history,
      borderRadius: widget.borderRadius,
      editing: widget.editing,
      busy: widget.busy,
      wide: widget.wide,
      deferImage: widget.deferImage,
      onPlay: _play,
      onDelete: widget.onDelete,
      onDetails: () =>
          context.pushNamed('/info/', arguments: widget.history.bangumiItem),
      collectType: widget.collectType,
      onChangeCollect: _updatingCollect ? null : _changeCollect,
    );
  }
}
