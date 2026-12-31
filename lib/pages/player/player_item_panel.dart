import 'dart:async';
import 'dart:io';

import 'package:canvas_danmaku/models/danmaku_content_item.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/play_pause_icon.dart';
import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/pages/player/player_adjustment_hud.dart';
import 'package:kazumi/pages/player/danmaku_destination_sheet.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/pages/player/player_panel_hold.dart';
import 'package:kazumi/services/player/pip_utils.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/services/player/remote.dart';
import 'package:kazumi/bean/appbar/drag_to_move_bar.dart' as dtb;
import 'package:kazumi/pages/settings/danmaku/danmaku_settings_sheet.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/services/player/timed_shutdown_service.dart';
import 'package:kazumi/utils/format.dart';
import 'package:kazumi/pages/player/player_transport_bar.dart';
import 'package:kazumi/pages/player/player_screenshot_controls.dart';
import 'package:kazumi/pages/player/player_progress_bar.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

/// One selectable panel action, shared by the Material popup menu and the
/// Apple action sheet so both branches keep the same label/selection/handler.
class _PanelAction {
  const _PanelAction({
    required this.label,
    required this.onPressed,
    this.selected,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool? selected;
}

class PlayerItemPanel extends StatefulWidget {
  const PlayerItemPanel({
    super.key,
    required this.playerController,
    required this.videoPageController,
    required this.fillsWindow,
    required this.onBackPressed,
    required this.setPlaybackSpeed,
    required this.showDanmakuSwitch,
    required this.handleFullscreen,
    required this.enterAndroidPictureInPicture,
    required this.handleScreenShot,
    required this.showScreenshotCandidates,
    required this.onNextEpisode,
    required this.handleProgressBarDragStart,
    required this.handleProgressBarDragEnd,
    required this.showSuperResolutionDialog,
    required this.panelVisibilityController,
    this.onToggleSidePanel,
    required this.keyboardFocus,
    required this.acquirePlayerPanelHold,
    required this.onMenuVisibilityChanged,
    required this.handleDanmaku,
    required this.skipOP,
    required this.showVideoInfo,
    required this.showSyncPlayPanel,
    required this.pauseForTimedShutdown,
    this.disableAnimations = false,
  });

  final PlayerController playerController;
  final VideoPageController videoPageController;
  final bool fillsWindow;
  final VoidCallback onBackPressed;
  final Future<void> Function(double) setPlaybackSpeed;
  final VoidCallback showDanmakuSwitch;
  final VoidCallback? onToggleSidePanel;
  final VoidCallback handleFullscreen;
  final Future<void> Function() enterAndroidPictureInPicture;
  final VoidCallback handleScreenShot;
  final VoidCallback showScreenshotCandidates;
  final VoidCallback handleProgressBarDragStart;
  final void Function(bool cancelled) handleProgressBarDragEnd;
  final VoidCallback showSuperResolutionDialog;
  final AnimationController panelVisibilityController;
  final FocusNode keyboardFocus;
  final PlayerPanelHold Function() acquirePlayerPanelHold;
  final ValueChanged<bool> onMenuVisibilityChanged;
  final VoidCallback handleDanmaku;
  final VoidCallback onNextEpisode;
  final VoidCallback skipOP;
  final VoidCallback showVideoInfo;
  final VoidCallback showSyncPlayPanel;
  final VoidCallback pauseForTimedShutdown;
  final bool disableAnimations;

  @override
  State<PlayerItemPanel> createState() => _PlayerItemPanelState();
}

class _PlayerItemPanelState extends State<PlayerItemPanel> {
  late final Animation<Offset> _topOffsetAnimation;
  late final Animation<Offset> _bottomOffsetAnimation;
  late final Animation<Offset> _rightOffsetAnimation;
  late final VideoPageController videoPageController =
      widget.videoPageController;
  late final PlayerController playerController;
  final TextEditingController textController = TextEditingController();
  final FocusNode textFieldFocus = FocusNode();
  int? _danmakuPauseTick;

  /// Whether this editor currently owns a pause. The sleep timer bumps
  /// [TimedShutdownService.expiryTicks] when it actually expires, which revokes
  /// the ownership even if the panel was rebuilt in between.
  bool get _pausedByDanmakuEdit =>
      _danmakuPauseTick == TimedShutdownService().expiryTicks;
  bool _holdResumeForDestinationSheet = false;

  String? _cachedDanmakuColorHex;
  late Widget _cachedDanmakuOnIcon;
  late final Widget _cachedDanmakuOffIcon;
  late final Widget _cachedDanmakuSettingsIcon;

  static const double _danmakuIconSize = 24.0;
  static const double _loadingIndicatorStrokeWidth = 2.0;

  @override
  void dispose() {
    textFieldFocus.removeListener(_onDanmakuEditFocusChanged);
    textController.dispose();
    textFieldFocus.dispose();
    super.dispose();
  }

  Future<void> _submitDanmakuText(String message) async {
    _holdResumeForDestinationSheet = true;
    textFieldFocus.unfocus();

    if (message.trim().isEmpty) {
      KazumiDialog.showToast(message: '弹幕内容为空');
      _holdResumeForDestinationSheet = false;
      _onDanmakuEditFocusChanged();
      return;
    }

    final destination = await showDanmakuDestinationSheet(context);
    _holdResumeForDestinationSheet = false;
    if (!mounted) {
      return;
    }
    _onDanmakuEditFocusChanged();
    if (destination == null) {
      return;
    }

    widget.keyboardFocus.requestFocus();
    if (playerController.danmaku.danDanmakus.isEmpty) {
      KazumiDialog.showToast(message: '当前剧集不支持弹幕发送的说');
      return;
    }
    if (message.length > 100) {
      KazumiDialog.showToast(message: '弹幕内容过长');
      return;
    }

    if (destination == DanmakuDestination.chatRoom) {
      if (playerController.syncplay.syncplayRoom.isEmpty) {
        KazumiDialog.showToast(message: '你还没有加入一起看，无法发送聊天室弹幕');
        return;
      }

      final sender =
          playerController.syncplay.syncplayController?.username ?? '我';
      playerController.danmaku.canvasController.addDanmaku(
        DanmakuContentItem(
          '$sender：$message',
          color: Colors.orange,
          isColorful: true,
          type: DanmakuItemType.bottom,
          extra: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      unawaited(playerController.sendSyncPlayChatMessage(message));
    } else {
      // This provider has no send API; display a local echo.
      playerController.danmaku.canvasController
          .addDanmaku(DanmakuContentItem(message, selfSend: true));
    }
    textController.clear();
  }

  // A SyncPlay room is left alone: a local pause there is either broadcast to
  // everyone or undone by the next server state message.
  void _onDanmakuEditFocusChanged() {
    if (playerController.syncplay.hasSession) return;
    if (textFieldFocus.hasFocus) {
      if (GStorage.getSetting<bool>(SettingsKeys.pauseOnDanmakuEdit) &&
          playerController.playback.playing) {
        _danmakuPauseTick = TimedShutdownService().expiryTicks;
        unawaited(playerController.pause(enableSync: false));
      }
    } else if (_canResumeAfterDanmakuEdit) {
      _danmakuPauseTick = null;
      unawaited(playerController.play(enableSync: false));
    }
  }

  /// Resolves to the Apple SF Symbol analogue on Apple platforms, keeping the
  /// Material icon everywhere else.
  IconData _adaptiveIcon(IconData material, IconData cupertino) =>
      usesAppleDesign(context) ? cupertino : material;

  /// Only undoes a pause this editor created, and only when nothing else owns
  /// playback: no destination sheet, no app in the background (desktop window
  /// switches report inactive), and no dialog on top.
  bool get _canResumeAfterDanmakuEdit =>
      _pausedByDanmakuEdit &&
      !_holdResumeForDestinationSheet &&
      (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
          AppLifecycleState.resumed &&
      (ModalRoute.of(context)?.isCurrent ?? false);


  // Keeps the tap that dismisses the composer away from the video and the play
  // button. The region must stay in the text field's group, or the paste/copy/
  // select-all toolbar stops responding.
  Widget _danmakuEditBarrier(Widget child) {
    return ListenableBuilder(
      listenable: textFieldFocus,
      builder: (context, _) => TextFieldTapRegion(
        consumeOutsideTaps: textFieldFocus.hasFocus && _pausedByDanmakuEdit,
        child: child,
      ),
    );
  }

  void _handleDanmakuTapOutside(PointerDownEvent event) {
    // Only a primary press dismisses the composer and resumes.
    if ((event.buttons & kPrimaryButton) == 0) {
      ContextMenuController.removeAny();
      return;
    }
    textFieldFocus.unfocus();
    widget.keyboardFocus.requestFocus();
  }

  Widget get _danmakuTextField {
    return Observer(builder: (context) {
      final apple = usesAppleDesign(context);
      final danmakuOn = playerController.danmaku.danmakuOn;
      final fontSize = (isDesktop() ? 15 : 13).toDouble();
      final hintText = danmakuOn ? '发个友善的弹幕见证当下' : '已关闭弹幕';
      final scheme = Theme.of(context).colorScheme;
      final sendLabelStyle = TextStyle(
        fontSize: fontSize,
        color: danmakuOn
            ? scheme.onPrimaryContainer
            : scheme.onSurface.withValues(alpha: 0.38),
      );
      final Widget sendButton = apple
          ? CupertinoButton(
              padding: EdgeInsets.symmetric(horizontal: isDesktop() ? 12 : 14),
              minimumSize: const Size(0, 33),
              color: danmakuOn
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Colors.white24,
              borderRadius: BorderRadius.circular(20),
              onPressed: danmakuOn
                  ? () {
                      unawaited(_submitDanmakuText(textController.text));
                    }
                  : null,
              child: Text('发送', style: sendLabelStyle),
            )
          : TextButton(
              onPressed: danmakuOn
                  ? () {
                      unawaited(_submitDanmakuText(textController.text));
                    }
                  : null,
              style: TextButton.styleFrom(
                foregroundColor: sendLabelStyle.color,
                backgroundColor: danmakuOn
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).disabledColor,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(isDesktop() ? 8 : 20),
                ),
              ),
              child: const Text('发送'),
            );
      final Widget field = apple
          ? CupertinoTextField(
              focusNode: textFieldFocus,
              style: TextStyle(fontSize: fontSize, color: Colors.white),
              controller: textController,
              enabled: danmakuOn,
              placeholder: hintText,
              placeholderStyle:
                  TextStyle(fontSize: fontSize, color: Colors.white60),
              padding: EdgeInsets.symmetric(
                  vertical: 8, horizontal: isDesktop() ? 8 : 12),
              decoration: BoxDecoration(
                color: Colors.white38,
                borderRadius:
                    BorderRadius.all(Radius.circular(isDesktop() ? 8 : 20)),
              ),
              suffix: sendButton,
              onSubmitted: (msg) {
                unawaited(_submitDanmakuText(msg));
              },
              onTapOutside: _handleDanmakuTapOutside,
            )
          : TextField(
              focusNode: textFieldFocus,
              style: TextStyle(
                  fontSize: fontSize, color: Colors.white),
              controller: textController,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                enabled: danmakuOn,
                filled: true,
                fillColor: Colors.white38,
                floatingLabelBehavior: FloatingLabelBehavior.never,
                hintText: hintText,
                hintStyle:
                    TextStyle(fontSize: fontSize, color: Colors.white60),
                alignLabelWithHint: true,
                contentPadding: EdgeInsets.symmetric(
                    vertical: 8, horizontal: isDesktop() ? 8 : 12),
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius:
                      BorderRadius.all(Radius.circular(isDesktop() ? 8 : 20)),
                ),
                suffixIconConstraints: const BoxConstraints(minWidth: 0),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [sendButton],
                ),
              ),
              onSubmitted: (msg) {
                unawaited(_submitDanmakuText(msg));
              },
              onTapOutside: _handleDanmakuTapOutside,
            );
      return PlayerPanelHoldFocusRegion(
          acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
          child: Container(
            constraints: isDesktop()
                ? const BoxConstraints(maxWidth: 500, minHeight: 33)
                : const BoxConstraints(minHeight: 33),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: field,
          ));
    });
  }

  void _applyForwardTime(String input) {
    if (input.isNotEmpty) {
      playerController.setButtonForwardTime(int.parse(input));
    }
  }

  void _showForwardChange() {
    KazumiDialog.show(builder: (dialogContext) {
      var input = '';
      final apple = usesAppleDesign(dialogContext);
      final placeholder =
          playerController.playback.buttonSkipTime.toString();
      final Widget field = apple
          ? CupertinoTextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              placeholder: placeholder,
              onChanged: (value) => input = value,
              onSubmitted: (_) {
                _applyForwardTime(input);
                KazumiDialog.dismiss();
              },
            )
          : TextField(
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: InputDecoration(
                floatingLabelBehavior: FloatingLabelBehavior.never,
                labelText: placeholder,
              ),
              onChanged: (value) {
                input = value;
              },
            );
      return KazumiAlertDialog(
        // Shown over the live video texture: opaque, blur-free surface.
        allowBlur: false,
        title: '跳过秒数',
        content: Padding(
          padding: EdgeInsets.symmetric(vertical: apple ? 8 : 0),
          child: field,
        ),
        actions: [
          KazumiAlertAction(
            label: '取消',
            onPressed: () => KazumiDialog.dismiss(),
          ),
          KazumiAlertAction(
            label: '确定',
            isDefault: true,
            onPressed: () {
              _applyForwardTime(input);
              KazumiDialog.dismiss();
            },
          ),
        ],
      );
    });
  }

  @override
  void initState() {
    super.initState();
    playerController = widget.playerController;
    textFieldFocus.addListener(_onDanmakuEditFocusChanged);
    final visibility = widget.panelVisibilityController
        .drive(CurveTween(curve: Curves.easeInOut));
    _topOffsetAnimation = visibility.drive(Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ));
    _bottomOffsetAnimation = visibility.drive(Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ));
    _rightOffsetAnimation = visibility.drive(Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ));
    _cachedDanmakuOffIcon = RepaintBoundary(
      child: SvgPicture.asset(
        'assets/images/danmaku_off.svg',
        height: _danmakuIconSize,
      ),
    );

    _cachedDanmakuSettingsIcon = RepaintBoundary(
      child: SvgPicture.asset(
        'assets/images/danmaku_setting.svg',
        height: _danmakuIconSize,
      ),
    );
  }

  Widget _danmakuOnIcon(BuildContext context) {
    final colorHex = Theme.of(context)
        .colorScheme
        .primary
        .toARGB32()
        .toRadixString(16)
        .substring(2);

    if (_cachedDanmakuColorHex != colorHex) {
      _cachedDanmakuColorHex = colorHex;
      final svgString = danmakuOnSvg.replaceFirst('00AEEC', colorHex);
      _cachedDanmakuOnIcon = RepaintBoundary(
        child: SvgPicture.string(
          svgString,
          height: _danmakuIconSize,
        ),
      );
    }

    return _cachedDanmakuOnIcon;
  }

  Widget _buildDanmakuToggleButton(BuildContext context) {
    return Observer(builder: (context) {
      final danmakuLoading = playerController.danmaku.danmakuLoading;
      final danmakuOn = playerController.danmaku.danmakuOn;
      return IconButton(
        color: Colors.white,
        icon: danmakuLoading
            ? SizedBox(
                width: _danmakuIconSize,
                height: _danmakuIconSize,
                child: usesAppleDesign(context)
                    ? const LoadingIndicator(
                        size: 20, semanticsLabel: '弹幕加载中')
                    : CircularProgressIndicator(
                        strokeWidth: _loadingIndicatorStrokeWidth,
                      ),
              )
            : (danmakuOn ? _danmakuOnIcon(context) : _cachedDanmakuOffIcon),
        onPressed: danmakuLoading ? null : widget.handleDanmaku,
        tooltip: danmakuLoading ? '弹幕加载中...' : (danmakuOn ? '关闭弹幕' : '打开弹幕'),
      );
    });
  }

  Widget _forwardButton() {
    return Tooltip(
      message: '快进${playerController.playback.buttonSkipTime}秒，长按修改时间',
      child: GestureDetector(
        onLongPress: _showForwardChange,
        child: IconButton(
          icon: Image.asset(
            'assets/images/forward_80.png',
            color: Colors.white,
            height: 24,
          ),
          onPressed: widget.skipOP,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => _buildPanel(
          constraints.maxWidth < MediaQuery.textScalerOf(context).scale(600),
        ),
      );

  Widget _buildPanel(bool compact) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _buildScrim(
            height: 50,
            colors: const [Colors.black45, Colors.transparent],
            offset: _topOffsetAnimation,
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _buildScrim(
            height: 100,
            colors: const [Colors.transparent, Colors.black45],
            offset: _bottomOffsetAnimation,
          ),
        ),
        Positioned(
          top: 25,
          child: Observer(builder: (context) {
            // Hidden HUDs must not observe playback ticks.
            final visible = playerController.panel.showSeekTime;
            return PlayerSeekHud(
              visible: visible,
              currentPosition: visible
                  ? playerController.playback.currentPosition
                  : Duration.zero,
              playerPosition: visible
                  ? playerController.playback.playerPosition
                  : Duration.zero,
              duration:
                  visible ? playerController.playback.duration : Duration.zero,
              direction: playerController.panel.seekDirection,
              cancelPending: playerController.panel.seekCancelPending,
              disableAnimations: widget.disableAnimations,
            );
          }),
        ),
        Positioned(
          top: 25,
          child: Observer(builder: (context) {
            return PlayerSpeedHud(
              visible: playerController.panel.showPlaySpeed,
              speed: playerController.playback.playerSpeed,
              disableAnimations: widget.disableAnimations,
            );
          }),
        ),
        Positioned(
          top: 25,
          child: Observer(builder: (context) {
            final showVolume = playerController.panel.showVolume;
            final showBrightness = playerController.panel.showBrightness;
            return PlayerAdjustmentHud(
              visible: showVolume || showBrightness,
              type: showVolume
                  ? PlayerAdjustmentHudType.volume
                  : PlayerAdjustmentHudType.brightness,
              value: showVolume
                  ? playerController.playback.volume
                  : playerController.panel.brightness,
              disableAnimations: widget.disableAnimations,
            );
          }),
        ),
        if (!isDesktop())
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Observer(builder: (context) {
              if ((compact || !widget.fillsWindow) &&
                  !playerController.panel.lockPanel) {
                return const SizedBox.shrink();
              }
              return Visibility(
                visible: widget.disableAnimations
                    ? playerController.panel.showVideoController
                    : true,
                child: widget.disableAnimations
                    ? _rightControls
                    : SlideTransition(
                        position: _rightOffsetAnimation,
                        child: _rightControls),
              );
            }),
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Observer(builder: (context) {
            return Visibility(
              visible: !playerController.panel.lockPanel &&
                  (widget.disableAnimations
                      ? playerController.panel.showVideoController
                      : true),
              child: widget.disableAnimations
                  ? _buildTopControls(compact)
                  : SlideTransition(
                      position: _topOffsetAnimation,
                      child: _buildTopControls(compact)),
            );
          }),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Observer(builder: (context) {
            return Visibility(
              visible: !playerController.panel.lockPanel &&
                  (widget.disableAnimations
                      ? playerController.panel.showVideoController
                      : true),
              child: widget.disableAnimations
                  ? _buildBottomControls(compact)
                  : SlideTransition(
                      position: _bottomOffsetAnimation,
                      child: _buildBottomControls(compact)),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildScrim({
    required double height,
    required List<Color> colors,
    required Animation<Offset> offset,
  }) =>
      Observer(builder: (context) {
        final scrim = Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
          ),
        );
        return Visibility(
          visible: !playerController.panel.lockPanel &&
              (!widget.disableAnimations ||
                  playerController.panel.showVideoController),
          child: widget.disableAnimations
              ? scrim
              : SlideTransition(position: offset, child: scrim),
        );
      });

  void _showDanmakuSettings() {
    showDanmakuSettingsSheet(
      context: context,
      danmakuController: playerController.danmaku.canvasController,
      onUpdateDanmakuSpeed: playerController.updateDanmakuSpeed,
      onTimelineOffsetChanged: playerController.danmaku.canvasController.clear,
    );
  }

  void _castRemote() {
    // Renderers fetch the URL themselves: they cannot reach
    // a file on this device or send the rule's Referer.
    if (playerController.isLocalPlayback) {
      KazumiDialog.showToast(message: '暂不支持离线视频');
      return;
    }
    if (playerController.referer.isNotEmpty) {
      KazumiDialog.showToast(message: '暂不支持该规则');
      return;
    }
    final needRestart = playerController.playback.playing;
    playerController.pause();
    RemotePlay()
        .castVideo(playerController.videoUrl,
            title: playerController.mediaTitle)
        .whenComplete(() {
      if (mounted && needRestart) {
        playerController.play();
      }
    });
  }

  /// Menu label for the sleep-timer entry: shows the remaining countdown
  /// while a timer is active, matching the Material submenu entry.
  String get _timerMenuLabel {
    final service = TimedShutdownService();
    return service.remainingSeconds > 0
        ? '定时关闭 (${service.formatRemainingTime()})'
        : '定时关闭';
  }

  List<_PanelAction> get _timerActions => [
        _PanelAction(
          label: '不开启',
          selected: !TimedShutdownService().isActive,
          onPressed: TimedShutdownService().cancel,
        ),
        for (final int minutes in [15, 30, 60])
          _PanelAction(
            label: '$minutes 分钟',
            selected: TimedShutdownService().setMinutes == minutes,
            onPressed: () {
              TimedShutdownService().start(minutes,
                  onExpired: widget.pauseForTimedShutdown);
              KazumiDialog.showToast(
                message:
                    '已设置 ${TimedShutdownService().formatMinutesToDisplay(minutes)} 后定时关闭',
              );
            },
          ),
        _PanelAction(
          label: '自定义',
          onPressed: () {
            TimedShutdownService.showCustomTimerDialog(
              onExpired: widget.pauseForTimedShutdown,
            );
          },
        ),
      ];

  List<_PanelAction> _mainMenuActions(bool compact) {
    final actions = <_PanelAction>[];
    if (compact) {
      actions.add(_PanelAction(
        label: '视频比例',
        onPressed: () =>
            _openAppleActionSheet(context, _aspectRatioItems, title: '视频比例'),
      ));
      actions.add(_PanelAction(
        label: '倍速',
        onPressed: () =>
            _openAppleActionSheet(context, _speedItems, title: '倍速'),
      ));
      actions.add(_PanelAction(
        label: '超分辨率',
        onPressed: widget.showSuperResolutionDialog,
      ));
      actions.add(_PanelAction(
        label: '一起看',
        onPressed: widget.showSyncPlayPanel,
      ));
    }
    actions.add(_PanelAction(
      label: '弹幕切换',
      onPressed: widget.showDanmakuSwitch,
    ));
    if (compact) {
      actions.add(_PanelAction(
        label: '弹幕设置',
        onPressed: _showDanmakuSettings,
      ));
    }
    actions.add(_PanelAction(
      label: '视频详情',
      onPressed: widget.showVideoInfo,
    ));
    actions.add(_PanelAction(
      label: '远程投屏',
      onPressed: _castRemote,
    ));
    actions.add(_PanelAction(
      label: '外部播放',
      onPressed: playerController.launchExternalPlayer,
    ));
    actions.add(_PanelAction(
      label: _timerMenuLabel,
      onPressed: () =>
          _openAppleActionSheet(context, _timerActions, title: '定时关闭'),
    ));
    if (!compact) {
      actions.add(_PanelAction(
        label: '一起看',
        onPressed: widget.showSyncPlayPanel,
      ));
    }
    return actions;
  }

  List<_PanelAction> _panelActions<T>(
    Iterable<T> values, {
    required String Function(T) label,
    required bool Function(T) selected,
    required void Function(T) onSelected,
  }) =>
      [
        for (final value in values)
          _PanelAction(
            onPressed: () => onSelected(value),
            label: label(value),
            selected: selected(value),
          ),
      ];

  List<Widget> _choiceMenuChildren(List<_PanelAction> actions) => [
        for (final action in actions)
          KazumiMenuItem(
            onPressed: action.onPressed,
            label: action.label,
            selected: action.selected,
          ),
      ];

  List<_PanelAction> get _aspectRatioItems => _panelActions(
        PlayerAspectRatio.values,
        label: (value) => value.label,
        selected: (value) => value == playerController.panel.aspectRatioMode,
        onSelected: (value) => playerController.panel.aspectRatioMode = value,
      );

  List<_PanelAction> get _speedItems => _panelActions(
        defaultPlaySpeedList,
        label: (value) => '${value}x',
        selected: (value) => value == playerController.playback.playerSpeed,
        onSelected: widget.setPlaybackSpeed,
      );

  /// Presents the touch-action menu above live video.
  ///
  /// Uses the blur-free [showVideoActionSheet] (a `CupertinoActionSheet`
  /// paints a `BackdropFilter`, which can abort Impeller over a video
  /// texture — flutter/flutter#185506). The panel hold and menu-visibility
  /// flag are released in a `finally` so an early leave or exception cannot
  /// leak the hold, hang the hide timer or lock the shortcuts.
  Future<void> _openAppleActionSheet(
    BuildContext context,
    List<_PanelAction> actions, {
    String? title,
  }) async {
    widget.onMenuVisibilityChanged(true);
    final hold = widget.acquirePlayerPanelHold();
    try {
      await showVideoActionSheet<void>(
        context: context,
        title: title,
        actions: [
          for (final action in actions)
            VideoActionSheetAction(
              label: action.label,
              isDefault: action.selected == true,
              enabled: action.onPressed != null,
              onPressed: action.onPressed == null
                  ? null
                  : () {
                      // showCupertinoModalPopup pushes on the root navigator.
                      Navigator.of(context, rootNavigator: true).pop();
                      action.onPressed!();
                    },
            ),
        ],
      );
    } finally {
      hold.release();
      if (mounted) {
        widget.onMenuVisibilityChanged(false);
      }
    }
  }

  Widget _menuButton(
          {required Widget child,
          required List<_PanelAction> items,
          String? tooltip,
          String? title}) {
    // macOS keeps the desktop anchor menu; only touch-first Apple platforms
    // use the bottom action sheet.
    if (usesAppleTouchUI(context)) {
      return tooltip == null
          ? TextButton(
              onPressed: () =>
                  _openAppleActionSheet(context, items, title: title),
              child: child,
            )
          : IconButton(
              onPressed: () =>
                  _openAppleActionSheet(context, items, title: title),
              icon: child,
              tooltip: tooltip,
            );
    }
    return PlayerPanelHoldMenuAnchor(
      acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
      onVisibilityChanged: widget.onMenuVisibilityChanged,
      builder: (context, toggle) => tooltip == null
          ? TextButton(onPressed: toggle, child: child)
          : IconButton(onPressed: toggle, icon: child, tooltip: tooltip),
      menuChildren: _choiceMenuChildren(items),
    );
  }

  Widget get _danmakuSettingsButton => IconButton(
        onPressed: _showDanmakuSettings,
        color: Colors.white,
        icon: _cachedDanmakuSettingsIcon,
        tooltip: '弹幕设置',
      );

  Widget get _desktopDanmakuControls => LayoutBuilder(
        builder: (context, constraints) => Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildDanmakuToggleButton(context),
              _danmakuSettingsButton,
              if (constraints.maxWidth > 600)
                _danmakuEditBarrier(_danmakuTextField),
            ],
          ),
        ),
      );

  Widget get _syncPlayMenuItem => KazumiMenuItem(
        onPressed: widget.showSyncPlayPanel,
        label: '一起看',
      );

  Widget get _danmakuSettingsMenuItem => KazumiMenuItem(
        onPressed: _showDanmakuSettings,
        label: '弹幕设置',
      );

  Widget get _wideControls => Row(children: [
        if (isDesktop()) Expanded(child: _desktopDanmakuControls),
        if (!isDesktop()) ...[
          IconButton(
            color: Colors.white,
            icon: playerController.danmaku.danmakuOn
                ? _danmakuOnIcon(context)
                : _cachedDanmakuOffIcon,
            onPressed: widget.handleDanmaku,
            tooltip: playerController.danmaku.danmakuOn ? '关闭弹幕' : '打开弹幕',
          ),
          if (playerController.danmaku.danmakuOn) ...[
            _danmakuSettingsButton,
            Expanded(child: _danmakuEditBarrier(_danmakuTextField)),
          ] else
            const Spacer(),
        ],
        TextButton(
          onPressed: widget.showSuperResolutionDialog,
          child: const Text('超分辨率', style: TextStyle(color: Colors.white)),
        ),
        _menuButton(
          child: Text(
              playerController.playback.playerSpeed == 1
                  ? '倍速'
                  : '${playerController.playback.playerSpeed}x',
              style: const TextStyle(color: Colors.white)),
          items: _speedItems,
          title: '倍速',
        ),
        _menuButton(
          child: Icon(KazumiIcons.aspectRatioRounded.resolve(context), color: Colors.white),
          tooltip: '视频比例',
          items: _aspectRatioItems,
          title: '视频比例',
        ),
        if (widget.onToggleSidePanel != null)
          IconButton(
            color: Colors.white,
            icon: Icon(_adaptiveIcon(
                Icons.menu_open_rounded, CupertinoIcons.sidebar_right)),
            tooltip: '选集面板',
            onPressed: widget.onToggleSidePanel,
          ),
      ]);

  Widget _buildBottomControls(bool compact) => SafeArea(
        top: false,
        bottom: !compact && widget.fillsWindow,
        left: !compact && widget.fillsWindow,
        right: !compact && widget.fillsWindow,
        child: PlayerPanelHoldMouseRegion(
          acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
          cursor: (videoPageController.isFullscreen &&
                  !playerController.panel.showVideoController)
              ? SystemMouseCursors.none
              : SystemMouseCursors.basic,
          child: PlayerTransportBar(
            compact: compact,
            timePlacement: PlayerTimeLabelPlacement.forViewport(
              MediaQuery.sizeOf(context),
              desktop: isDesktop(),
            ),
            playPause: IconButton(
              tooltip: playerController.playback.playing ? '暂停' : '播放',
              onPressed: () => playerController.playOrPause(),
              icon: PlayPauseIcon(
                iconColor: Colors.white,
                playing: playerController.playback.playing,
              ),
            ),
            nextEpisode: IconButton(
              color: Colors.white,
              icon: Icon(_adaptiveIcon(
                  Icons.skip_next_rounded, CupertinoIcons.forward_end_fill)),
              tooltip: '下一集',
              onPressed: widget.onNextEpisode,
            ),
            // Playback ticks only rebuild the progress bar and its time labels.
            progressBuilder: ({required sideLabels}) => Observer(
                builder: (context) => PlayerProgressBar(
                      sideLabels: sideLabels,
                      progress: playerController.playback.currentPosition,
                      buffered: playerController.playback.buffer,
                      total: playerController.playback.duration,
                      onDragStart: widget.handleProgressBarDragStart,
                      onDragUpdate: (position) => playerController.seeking
                          .updateInteractiveSeek(position),
                      onDragEnd: widget.handleProgressBarDragEnd,
                      onSeek: playerController.seek,
                    )),
            timeLabel: Observer(
                builder: (context) => Text(
                      '${compact ? '    ' : ''}${durationToString(playerController.playback.currentPosition)} / ${durationToString(playerController.playback.duration)}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: !compact && isDesktop() ? 16 : 12,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    )),
            controls: compact ? const SizedBox.shrink() : _wideControls,
            fullscreen: _buildFullscreenButton(compact),
          ),
        ),
      );

  Widget _buildFullscreenButton(bool compact) {
    if (videoPageController.isPip) {
      return compact ? const Text('    ') : const SizedBox.shrink();
    }
    if (!isDesktop() &&
        widget.fillsWindow &&
        !videoPageController.isFullscreen) {
      return const SizedBox.shrink();
    }
    return IconButton(
      color: Colors.white,
      icon: Icon(_adaptiveIcon(
        videoPageController.isFullscreen
            ? KazumiIcons.fullscreenExitRounded.resolve(context)
            : KazumiIcons.fullscreenRounded.resolve(context),
        videoPageController.isFullscreen
            ? CupertinoIcons.fullscreen_exit
            : CupertinoIcons.fullscreen,
      )),
      tooltip: videoPageController.isFullscreen ? '退出全屏' : '全屏',
      onPressed: widget.handleFullscreen,
    );
  }

  Widget _buildTopControls(bool compact) {
    return EmbeddedNativeControlArea(
      requireOffset: compact || !videoPageController.isFullscreen,
      child: SafeArea(
        top: false,
        bottom: false,
        left: !compact && widget.fillsWindow,
        right: !compact && widget.fillsWindow,
        child: PlayerPanelHoldMouseRegion(
          acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
          cursor: (videoPageController.isFullscreen &&
                  !playerController.panel.showVideoController)
              ? SystemMouseCursors.none
              : SystemMouseCursors.basic,
          child: Row(
            children: [
              IconButton(
                color: Colors.white,
                icon: Icon(_adaptiveIcon(
                    Icons.arrow_back_rounded, CupertinoIcons.back)),
                tooltip: '返回',
                onPressed: widget.onBackPressed,
              ),
              Expanded(
                child: dtb.DragToMoveArea(
                  child: compact
                      ? const SizedBox(height: 40)
                      : Text(
                          ' ${videoPageController.title} [${videoPageController.roadList[videoPageController.selectedEpisode.road].identifier[videoPageController.selectedEpisode.episode - 1]}]',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: Theme.of(context)
                                .textTheme
                                .titleMedium!
                                .fontSize,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                ),
              ),
              _forwardButton(),
              if (isDesktop())
                PlayerScreenshotControls(
                  controller: playerController.screenshots,
                  onCapture: widget.handleScreenShot,
                  onReview: widget.showScreenshotCandidates,
                ),
              if ((isDesktop() &&
                      (compact || !videoPageController.isFullscreen)) ||
                  Platform.isAndroid)
                IconButton(
                  onPressed: () async {
                    if (isDesktop()) {
                      if (videoPageController.isPip) {
                        await PipUtils.exitDesktopPIPWindow();
                      } else {
                        await PipUtils.enterDesktopPIPWindow(
                          width: playerController.debug.playerWidth,
                          height: playerController.debug.playerHeight,
                        );
                      }
                      videoPageController.isPip = !videoPageController.isPip;
                      return;
                    }
                    await widget.enterAndroidPictureInPicture();
                  },
                  tooltip: '画中画',
                  icon: Icon(
                    KazumiIcons.pictureInPicture.resolve(context),
                    color: Colors.white,
                  ),
                ),
              if (compact) _buildDanmakuToggleButton(context),
              PlayerPanelHoldCollectButton(
                acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
                bangumiItem: videoPageController.bangumiItem,
                // Floats above live video: no glass blur (Impeller abort).
                useGlass: false,
              ),
              Builder(builder: (context) {
                if (usesAppleTouchUI(context)) {
                  return Observer(
                    builder: (context) => IconButton(
                      onPressed: () => _openAppleActionSheet(
                          context, _mainMenuActions(compact),
                          title: '更多选项'),
                      tooltip: '更多选项',
                      icon: const Icon(
                        CupertinoIcons.ellipsis,
                        color: Colors.white,
                      ),
                    ),
                  );
                }
                return PlayerPanelHoldMenuAnchor(
                  acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
                  onVisibilityChanged: widget.onMenuVisibilityChanged,
                  builder: (context, toggle) {
                    return IconButton(
                      onPressed: toggle,
                      tooltip: '更多选项',
                      icon: Icon(
                        KazumiIcons.moreVert.resolve(context),
                        color: Colors.white,
                      ),
                    );
                  },
                  menuChildren: [
                    if (compact) ...[
                      SubmenuButton(
                          menuChildren: _choiceMenuChildren(_aspectRatioItems),
                          child: const Text('视频比例')),
                      SubmenuButton(
                          menuChildren: _choiceMenuChildren(_speedItems),
                          child: const Text('倍速')),
                      KazumiMenuItem(
                        onPressed: widget.showSuperResolutionDialog,
                        label: '超分辨率',
                      ),
                      _syncPlayMenuItem,
                    ],
                    KazumiMenuItem(
                      onPressed: widget.showDanmakuSwitch,
                      label: '弹幕切换',
                    ),
                    if (compact) _danmakuSettingsMenuItem,
                    KazumiMenuItem(
                      onPressed: widget.showVideoInfo,
                      label: '视频详情',
                    ),
                    KazumiMenuItem(
                      onPressed: _castRemote,
                      label: '远程投屏',
                    ),
                    KazumiMenuItem(
                      onPressed: playerController.launchExternalPlayer,
                      label: '外部播放',
                    ),
                    SubmenuButton(
                      menuChildren: _choiceMenuChildren(_timerActions),
                      child: Observer(
                        builder: (context) => Text(
                          TimedShutdownService().remainingSeconds > 0
                              ? "定时关闭 (${TimedShutdownService().formatRemainingTime()})"
                              : "定时关闭",
                        ),
                      ),
                    ),
                    if (!compact) _syncPlayMenuItem,
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget get _rightControls {
    return SafeArea(
      top: false,
      bottom: false,
      left: widget.fillsWindow,
      right: widget.fillsWindow,
      child: PlayerPanelHoldMouseRegion(
        acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
        cursor: SystemMouseCursors.basic,
        child: Column(
          children: [
            const Spacer(),
            if (!playerController.panel.lockPanel)
              IconButton(
                icon: Icon(
                  _adaptiveIcon(Icons.photo_camera_outlined, CupertinoIcons.camera),
                  color: Colors.white,
                ),
                tooltip: '截图',
                onPressed: widget.handleScreenShot,
              ),
            IconButton(
              icon: Icon(
                _adaptiveIcon(
                  playerController.panel.lockPanel
                      ? KazumiIcons.lockOutline.resolve(context)
                      : KazumiIcons.lockOpen.resolve(context),
                  playerController.panel.lockPanel
                      ? CupertinoIcons.lock
                      : CupertinoIcons.lock_open,
                ),
                color: Colors.white,
              ),
              tooltip: playerController.panel.lockPanel ? '解锁面板' : '锁定面板',
              onPressed: () {
                playerController.panel.lockPanel =
                    !playerController.panel.lockPanel;
              },
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
