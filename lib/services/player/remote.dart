import 'dart:async';

import 'package:dlna_dart/dlna.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/utils/apple_design.dart';

class RemotePlay {
  Future<void> castVideo(String video, {required String title}) async {
    final searcher = DLNAManager();
    final dlna = await searcher.start();
    StreamSubscription<Map<String, DLNADevice>>? subscription;
    final loggedDevices = <String>{};
    List<Widget> dlnaDevice = [];
    await KazumiDialog.show(builder: (BuildContext context) {
      return StatefulBuilder(builder: (context, setState) {
        final apple = usesAppleDesign(context);
        final deviceList = apple
            ? SplitListGroup(children: dlnaDevice)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: dlnaDevice,
              );
        return KazumiAlertDialog(
          title: '远程投屏',
          // The alert dialog already scrolls its body; a second inner
          // SingleChildScrollView nests two scrollables and pinches the list.
          content: deviceList,
          actions: [
            KazumiAlertAction(
              label: '退出',
              onPressed: () {
                KazumiDialog.dismiss();
              },
            ),
            KazumiAlertAction(
              label: '搜索',
              isDefault: true,
              onPressed: () {
                KazumiDialog.showToast(
                  message: '开始搜索',
                );
                // The device stream is single-subscription.
                subscription ??= dlna.devices.stream.listen((deviceList) {
                  final tiles = <Widget>[];
                  deviceList.forEach((key, value) {
                    final castable = _supportsAVTransport(value);
                    if (loggedDevices.add(key)) {
                      KazumiLogger().i(
                          'RemotePlay: found ${value.info.friendlyName} ${value.info.deviceType} ${value.info.URLBase}${castable ? '' : ', skipped without AVTransport'}');
                    }
                    if (!castable) {
                      return;
                    }
                    tiles.add(_buildDeviceTile(
                      context,
                      value,
                      apple: apple,
                      video: video,
                      title: title,
                    ));
                  });
                  // Also rebuild when empty, so pruned devices disappear.
                  setState(() {
                    dlnaDevice = tiles;
                  });
                });
              },
            ),
          ],
        );
      });
    }, onDismiss: () {
      subscription?.cancel();
      searcher.stop();
    });
  }

  Widget _buildDeviceTile(
    BuildContext context,
    DLNADevice value, {
    required bool apple,
    required String video,
    required String title,
  }) {
    final typeName = _deviceTypeName(value.info.deviceType);
    Future<void> onTap() async {
      try {
        KazumiDialog.showToast(
          message: '尝试投屏至 ${value.info.friendlyName}',
        );
        await value.setUrl(video, title: title);
        await value.play();
      } catch (e) {
        KazumiLogger().e('RemotePlay: failed to cast to device', error: e);
        KazumiDialog.showToast(
          message: 'DLNA 异常: $e \n尝试重新进入 DLNA 投屏或切换设备',
        );
      }
    }

    final tile = ListTile(
      leading: _deviceUPnPIcon(typeName, apple: apple),
      title: Text(value.info.friendlyName),
      subtitle: Text(typeName),
    );
    if (!apple) {
      return ListTile(
        leading: _deviceUPnPIcon(typeName, apple: apple),
        title: Text(value.info.friendlyName),
        subtitle: Text(typeName),
        onTap: onTap,
      );
    }
    // Apple builds disable the Material ripple; give the row the flat system
    // fill pressed highlight like the other grouped list rows.
    return InkWell(
      onTap: onTap,
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: tile,
    );
  }

  // DLNADevice.controlURL resolves every cast request through this service.
  bool _supportsAVTransport(DLNADevice device) {
    return device.info.serviceList
        .any((service) => '${service['serviceId']}'.contains('AVTransport'));
  }

  String _deviceTypeName(String deviceType) {
    final parts = deviceType.split(':');
    return parts.length > 3 ? parts[3] : deviceType;
  }

  Icon _deviceUPnPIcon(String deviceType, {bool apple = false}) {
    switch (deviceType) {
      case 'MediaRenderer':
      case 'MediaServer':
        return Icon(apple ? CupertinoIcons.tv : Icons.cast_connected);
      case 'InternetGatewayDevice':
        return Icon(
            apple ? CupertinoIcons.antenna_radiowaves_left_right : Icons.router);
      case 'BasicDevice':
        return Icon(apple ? CupertinoIcons.cube_box : Icons.device_hub);
      case 'DimmableLight':
        return Icon(apple ? CupertinoIcons.lightbulb : Icons.lightbulb);
      case 'WLANAccessPoint':
        return Icon(apple ? CupertinoIcons.wifi : Icons.lan);
      case 'WLANConnectionDevice':
        return Icon(apple ? CupertinoIcons.personalhotspot : Icons.wifi_tethering);
      case 'Printer':
        return Icon(apple ? CupertinoIcons.printer : Icons.print);
      case 'Scanner':
        return Icon(
            apple ? CupertinoIcons.doc_text_viewfinder : Icons.scanner);
      case 'DigitalSecurityCamera':
        return Icon(apple ? CupertinoIcons.camera : Icons.camera_enhance_outlined);
      default:
        return Icon(
            apple ? CupertinoIcons.question_circle : Icons.question_mark);
    }
  }
}
