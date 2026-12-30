import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_dropdown_tile.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/pages/player/controller/player_super_resolution.dart';
import 'package:kazumi/pages/settings/low_memory_mode_settings.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/services/player/pip_utils.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';

class PlayerSettingsPage extends StatefulWidget {
  const PlayerSettingsPage({super.key});

  @override
  State<PlayerSettingsPage> createState() => _PlayerSettingsPageState();
}

class _PlayerSettingsPageState extends State<PlayerSettingsPage> {
  static const double _minPlayerControllerLayerDisappearSeconds = 1;
  static const double _maxPlayerControllerLayerDisappearSeconds = 10;
  static const int _playerControllerLayerDisappearDivisions = 18;

  late double defaultPlaySpeed;
  late double defaultShortcutForwardPlaySpeed;
  late PlayerAspectRatio defaultAspectRatioMode;
  late bool hAenable;
  late bool androidEnableOpenSLES;
  late bool androidAutoEnterPIP;
  late bool playResume;
  late bool showPlayerError;
  late bool privateMode;
  late bool playerDebugMode;
  late bool playerDisableAnimations;
  late bool forceAdBlocker;
  late bool autoPlayNext;
  late bool backgroundPlayback;
  late bool brightnessVolumeGesture;
  late int playerButtonSkipTime;
  late int playerArrowKeySkipTime;
  late int playerLogLevel;
  late int playerControllerLayerDisappearTime;

  @override
  void initState() {
    super.initState();
    _loadSettingsFromStorage();
  }

  void _loadSettingsFromStorage() {
    defaultPlaySpeed =
        GStorage.getSetting<double>(SettingsKeys.defaultPlaySpeed);
    defaultShortcutForwardPlaySpeed = GStorage.getSetting<double>(
        SettingsKeys.defaultShortcutForwardPlaySpeed);
    defaultAspectRatioMode = PlayerAspectRatio.fromStorageValue(
      GStorage.getSetting<int>(SettingsKeys.defaultAspectRatioType),
    );
    hAenable = GStorage.getSetting<bool>(SettingsKeys.hAenable);
    androidEnableOpenSLES =
        GStorage.getSetting<bool>(SettingsKeys.androidEnableOpenSLES);
    androidAutoEnterPIP =
        GStorage.getSetting<bool>(SettingsKeys.androidAutoEnterPIP);
    playResume = GStorage.getSetting<bool>(SettingsKeys.playResume);
    privateMode = GStorage.getSetting<bool>(SettingsKeys.privateMode);
    showPlayerError = GStorage.getSetting<bool>(SettingsKeys.showPlayerError);
    playerDebugMode = GStorage.getSetting<bool>(SettingsKeys.playerDebugMode);
    autoPlayNext = GStorage.getSetting<bool>(SettingsKeys.autoPlayNext);
    backgroundPlayback =
        GStorage.getSetting<bool>(SettingsKeys.backgroundPlayback);
    playerDisableAnimations =
        GStorage.getSetting<bool>(SettingsKeys.playerDisableAnimations);
    forceAdBlocker = GStorage.getSetting<bool>(SettingsKeys.forceAdBlocker);
    playerLogLevel = GStorage.getSetting<int>(SettingsKeys.playerLogLevel);

    brightnessVolumeGesture =
        GStorage.getSetting<bool>(SettingsKeys.brightnessVolumeGesture);

    playerButtonSkipTime =
        GStorage.getSetting<int>(SettingsKeys.buttonSkipTime);
    playerArrowKeySkipTime =
        GStorage.getSetting<int>(SettingsKeys.arrowKeySkipTime);

    playerControllerLayerDisappearTime = GStorage.getSetting<int>(
        SettingsKeys.playerControllerLayerDisappearTime);
  }

  Future<void> resetPlayerSettings() async {
    final bool shouldReset = await KazumiDialog.show<bool>(
          builder: (context) => KazumiAlertDialog(
            title: '恢复默认播放设置',
            message: '播放设置、硬件解码器、视频渲染器和超分辨率设置将恢复为默认值。',
            actions: [
              KazumiAlertAction(
                label: '取消',
                onPressed: () => Navigator.of(context).pop(false),
              ),
              KazumiAlertAction(
                label: '恢复默认',
                isDefault: true,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ) ??
        false;
    if (!shouldReset) return;

    await GStorage.resetPlayerSettings();
    if (Platform.isAndroid) {
      await PipUtils.setAndroidAutoEnterPIPEnabled(false);
    }
    if (!mounted) return;
    setState(_loadSettingsFromStorage);
    KazumiDialog.showToast(message: '已恢复默认播放设置');
  }

  void updateDefaultPlaySpeed(double speed) {
    GStorage.putSetting<double>(SettingsKeys.defaultPlaySpeed, speed);
    setState(() {
      defaultPlaySpeed = speed;
    });
  }

  void updateDefaultShortcutForwardPlaySpeed(double speed) {
    GStorage.putSetting<double>(
        SettingsKeys.defaultShortcutForwardPlaySpeed, speed);
    setState(() {
      defaultShortcutForwardPlaySpeed = speed;
    });
  }

  void updatePlayerLogLevel(int level) {
    GStorage.putSetting<int>(SettingsKeys.playerLogLevel, level);
    setState(() {
      playerLogLevel = level;
    });
  }

  void updateDefaultAspectRatioMode(PlayerAspectRatio mode) {
    GStorage.putSetting<int>(
      SettingsKeys.defaultAspectRatioType,
      mode.storageValue,
    );
    setState(() {
      defaultAspectRatioMode = mode;
    });
  }

  Future<void> updateButtonSkipTime() async {
    final int? newButtonSkipTime = await _showSkipTimeChangeDialog(
        title: '跳过按钮时长', initialValue: playerButtonSkipTime.toString());

    if (newButtonSkipTime != null &&
        newButtonSkipTime != playerButtonSkipTime) {
      GStorage.putSetting<int>(SettingsKeys.buttonSkipTime, newButtonSkipTime);
      setState(() {
        playerButtonSkipTime = newButtonSkipTime;
      });
    }
  }

  Future<int?> _showSkipTimeChangeDialog(
      {required String title, required String initialValue}) async {
    final controller = TextEditingController(text: initialValue);
    return KazumiDialog.show<int>(
      builder: (context) => _SkipTimeAlert(
        controller: controller,
        title: title,
        onConfirm: () {
          final int? newValue = int.tryParse(controller.text.trim());

          if (newValue == null) {
            KazumiDialog.showToast(message: '请输入数字');
            return;
          }

          if (newValue <= 0) {
            KazumiDialog.showToast(message: '请输入大于0的数字');
            return;
          }
          KazumiDialog.dismiss(popWith: newValue);
        },
      ),
    );
  }

  double get playerControllerLayerDisappearSeconds =>
      (playerControllerLayerDisappearTime / Duration.millisecondsPerSecond)
          .clamp(_minPlayerControllerLayerDisappearSeconds,
              _maxPlayerControllerLayerDisappearSeconds)
          .toDouble();

  String formatPlayerControllerLayerDisappearSeconds(double seconds) {
    if (seconds == seconds.roundToDouble()) {
      return '${seconds.toInt()} 秒';
    }
    return '${seconds.toStringAsFixed(1)} 秒';
  }

  void updatePlayerControllerLayerDisappearSeconds(double seconds) {
    final int newDisappearTime =
        (seconds * Duration.millisecondsPerSecond).round();
    if (newDisappearTime == playerControllerLayerDisappearTime) {
      return;
    }
    GStorage.putSetting<int>(
        SettingsKeys.playerControllerLayerDisappearTime, newDisappearTime);
    setState(() {
      playerControllerLayerDisappearTime = newDisappearTime;
    });
  }

  Future<void> _openPage(String route) async {
    await context.pushNamed(route);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SettingsListPage(
      title: '播放',
      onReset: resetPlayerSettings,
      sections: [
        SettingsSection(
          tiles: [
            SettingsTile.switchTile(
              onToggle: (value) async {
                playResume = value ?? !playResume;
                await GStorage.putSetting<bool>(
                    SettingsKeys.playResume, playResume);
                setState(() {});
              },
              title: const Text('继续上次播放'),
              initialValue: playResume,
            ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                autoPlayNext = value ?? !autoPlayNext;
                await GStorage.putSetting<bool>(
                    SettingsKeys.autoPlayNext, autoPlayNext);
                setState(() {});
              },
              title: const Text('自动连播'),
              initialValue: autoPlayNext,
            ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                backgroundPlayback = value ?? !backgroundPlayback;
                await GStorage.putSetting<bool>(
                    SettingsKeys.backgroundPlayback, backgroundPlayback);
                setState(() {});
              },
              title: const Text('后台播放'),
              description: const Text('熄屏或切到后台时继续播放音频'),
              initialValue: backgroundPlayback,
            ),
            if (Platform.isAndroid)
              SettingsTile.switchTile(
                onToggle: (value) async {
                  androidAutoEnterPIP = value ?? !androidAutoEnterPIP;
                  await GStorage.putSetting<bool>(
                      SettingsKeys.androidAutoEnterPIP, androidAutoEnterPIP);
                  await PipUtils.setAndroidAutoEnterPIPEnabled(
                      androidAutoEnterPIP);
                  setState(() {});
                },
                title: const Text('自动画中画'),
                description: const Text('切到后台时进入'),
                initialValue: androidAutoEnterPIP,
              ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                forceAdBlocker = value ?? !forceAdBlocker;
                await GStorage.putSetting<bool>(
                    SettingsKeys.forceAdBlocker, forceAdBlocker);
                setState(() {});
              },
              title: const Text('广告过滤'),
              description: const Text('强制过滤 HLS 广告，忽略规则设置'),
              initialValue: forceAdBlocker,
            ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                privateMode = value ?? !privateMode;
                await GStorage.putSetting<bool>(
                    SettingsKeys.privateMode, privateMode);
                setState(() {});
              },
              title: const Text('隐身模式'),
              description: const Text('不保留观看记录'),
              initialValue: privateMode,
            ),
            SettingsDropdownTile<PlayerAspectRatio>(
              title: const Text('视频比例'),
              value: defaultAspectRatioMode,
              options: {
                for (final mode in PlayerAspectRatio.values) mode: mode.label,
              },
              onChanged: updateDefaultAspectRatioMode,
            ),
            SettingsSliderTile(
              title: const Text('默认倍速'),
              value: defaultPlaySpeed,
              min: 0.25,
              max: 3,
              divisions: 11,
              valueLabel: '${defaultPlaySpeed}x',
              onChanged: (value) => updateDefaultPlaySpeed(
                  double.parse(value.toStringAsFixed(2))),
            ),
          ],
        ),
        SettingsSection(
          title: const Text('操控'),
          tiles: [
            if (!isDesktop())
              SettingsTile.switchTile(
                onToggle: (value) async {
                  brightnessVolumeGesture = value ?? !brightnessVolumeGesture;
                  await GStorage.putSetting<bool>(
                      SettingsKeys.brightnessVolumeGesture,
                      brightnessVolumeGesture);
                  setState(() {});
                },
                title: const Text('滑动手势'),
                description: const Text('竖向滑动调节音量和亮度'),
                initialValue: brightnessVolumeGesture,
              ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                playerDisableAnimations = value ?? !playerDisableAnimations;
                await GStorage.putSetting<bool>(
                    SettingsKeys.playerDisableAnimations,
                    playerDisableAnimations);
                setState(() {});
              },
              title: const Text('禁用播放器动画'),
              initialValue: playerDisableAnimations,
            ),
            SettingsTile(
              onPressed: (_) async {
                await updateButtonSkipTime();
              },
              title: const Text('跳过按钮时长'),
              value: Text('$playerButtonSkipTime 秒'),
              trailing: _adaptiveTrailingChevron(context),
            ),
            SettingsSliderTile(
              title: const Text('长按倍速'),
              value: defaultShortcutForwardPlaySpeed,
              min: 1.25,
              max: 3,
              divisions: 7,
              valueLabel: '${defaultShortcutForwardPlaySpeed}x',
              onChanged: (value) => updateDefaultShortcutForwardPlaySpeed(
                  double.parse(value.toStringAsFixed(2))),
            ),
            SettingsSliderTile(
              title: const Text('方向键跳转'),
              value: playerArrowKeySkipTime.toDouble(),
              min: 0,
              max: 15,
              divisions: 15,
              valueLabel: '$playerArrowKeySkipTime 秒',
              onChanged: (value) {
                final newArrowKeySkipTime = value.toInt();
                if (newArrowKeySkipTime == playerArrowKeySkipTime) {
                  return;
                }
                GStorage.putSetting<int>(
                    SettingsKeys.arrowKeySkipTime, newArrowKeySkipTime);
                setState(() {
                  playerArrowKeySkipTime = newArrowKeySkipTime;
                });
              },
            ),
            SettingsSliderTile(
              title: const Text('控制栏停留时间'),
              value: playerControllerLayerDisappearSeconds,
              min: _minPlayerControllerLayerDisappearSeconds,
              max: _maxPlayerControllerLayerDisappearSeconds,
              divisions: _playerControllerLayerDisappearDivisions,
              valueLabel: formatPlayerControllerLayerDisappearSeconds(
                  playerControllerLayerDisappearSeconds),
              onChanged: updatePlayerControllerLayerDisappearSeconds,
            ),
          ],
        ),
        SettingsSection(
          title: const Text('解码与渲染'),
          tiles: [
            SettingsTile.switchTile(
              onToggle: (value) async {
                hAenable = value ?? !hAenable;
                await GStorage.putSetting<bool>(
                    SettingsKeys.hAenable, hAenable);
                setState(() {});
              },
              title: const Text('硬件解码'),
              initialValue: hAenable,
            ),
            SettingsTile(
              onPressed: (_) => _openPage('/settings/player/decoder'),
              title: const Text('硬件解码器'),
              value: Text(GStorage.getSetting(SettingsKeys.hardwareDecoder)),
              trailing: _adaptiveTrailingChevron(context),
            ),
            if (Platform.isAndroid) ...[
              SettingsTile(
                onPressed: (_) => _openPage('/settings/player/renderer'),
                title: const Text('视频渲染器'),
                value: Text(
                    GStorage.getSetting(SettingsKeys.androidVideoRenderer)),
                trailing: _adaptiveTrailingChevron(context),
              ),
              SettingsTile.switchTile(
                onToggle: (value) async {
                  androidEnableOpenSLES = value ?? !androidEnableOpenSLES;
                  await GStorage.putSetting<bool>(
                      SettingsKeys.androidEnableOpenSLES,
                      androidEnableOpenSLES);
                  setState(() {});
                },
                title: const Text('低延迟音频'),
                description: const Text('使用 OpenSL ES 输出'),
                initialValue: androidEnableOpenSLES,
              ),
            ],
            SettingsTile(
              onPressed: (_) => _openPage('/settings/player/super'),
              title: const Text('超分辨率'),
              value: Text(SuperResolutionMode.fromStorageValue(
                      GStorage.getSetting(
                          SettingsKeys.defaultSuperResolutionMode))
                  .label),
              trailing: _adaptiveTrailingChevron(context),
            ),
            const LowMemoryModeSettingsTile(),
          ],
        ),
        SettingsSection(
          title: const Text('诊断'),
          tiles: [
            SettingsTile.switchTile(
              onToggle: (value) async {
                showPlayerError = value ?? !showPlayerError;
                await GStorage.putSetting<bool>(
                    SettingsKeys.showPlayerError, showPlayerError);
                setState(() {});
              },
              title: const Text('显示播放器错误'),
              initialValue: showPlayerError,
            ),
            SettingsTile.switchTile(
              onToggle: (value) async {
                playerDebugMode = value ?? !playerDebugMode;
                await GStorage.putSetting<bool>(
                    SettingsKeys.playerDebugMode, playerDebugMode);
                setState(() {});
              },
              title: const Text('记录调试日志'),
              initialValue: playerDebugMode,
            ),
            SettingsDropdownTile<int>(
              title: const Text('日志等级'),
              value: playerLogLevel,
              options: playerLogLevelMap,
              fallbackLabel: '???',
              onChanged: updatePlayerLogLevel,
            ),
          ],
        ),
      ],
    );
  }
}

class _SkipTimeAlert extends StatefulWidget {
  const _SkipTimeAlert({
    required this.controller,
    required this.title,
    required this.onConfirm,
  });

  final TextEditingController controller;
  final String title;
  final VoidCallback onConfirm;

  @override
  State<_SkipTimeAlert> createState() => _SkipTimeAlertState();
}

class _SkipTimeAlertState extends State<_SkipTimeAlert> {
  late final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final field = design.apple
        ? CupertinoTextField(
            controller: widget.controller,
            focusNode: _focusNode,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            placeholder: widget.title,
            placeholderStyle: TextStyle(color: design.tertiaryLabel),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => widget.onConfirm(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: design.tertiaryFill,
              borderRadius: BorderRadius.circular(12),
            ),
          )
        : TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              floatingLabelBehavior: FloatingLabelBehavior.never,
              labelText: widget.title,
            ),
            onSubmitted: (_) => widget.onConfirm(),
          );
    return KazumiAlertDialog(
      title: widget.title,
      content: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: field,
      ),
      actions: [
        KazumiAlertAction(
          label: '取消',
          onPressed: () => Navigator.of(context).pop(),
        ),
        KazumiAlertAction(
          label: '确定',
          isDefault: true,
          onPressed: widget.onConfirm,
        ),
      ],
    );
  }
}

Widget _adaptiveTrailingChevron(BuildContext context) {
  final apple = usesAppleDesign(context);
  return Icon(
    apple ? CupertinoIcons.chevron_right : Icons.chevron_right_rounded,
    size: apple ? 16 : 24,
    color: apple ? KazumiDesignTokens.of(context).tertiaryLabel : null,
  );
}
