import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/pages/player/controller/player_screenshot_controller.dart';
import 'package:kazumi/utils/apple_design.dart';

class PlayerScreenshotControls extends StatelessWidget {
  const PlayerScreenshotControls({
    super.key,
    required this.controller,
    required this.onCapture,
    required this.onReview,
  });
  final PlayerScreenshotController controller;
  final VoidCallback onCapture;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Observer(
    builder: (context) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '截取当前画面',
          style: IconButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
          ),
          onPressed: controller.busy ? null : onCapture,
          icon: controller.capturing
              ? SizedBox.square(
                  dimension: 20,
                  child: Center(
                    child: usesAppleDesign(context)
                        ? const CupertinoActivityIndicator(
                            radius: 8, color: Colors.white)
                        : const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                  ),
                )
              : Icon(usesAppleDesign(context)
                  ? CupertinoIcons.camera
                  : Icons.photo_camera_outlined),
        ),
        if (controller.candidates.isNotEmpty)
          IconButton(
            tooltip: '挑选截图 · ${controller.candidates.length} 张',
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
            ),
            onPressed: controller.saving ? null : onReview,
            icon: Badge.count(
              count: controller.candidates.length,
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              textColor: Theme.of(context).colorScheme.onSecondaryContainer,
              child: Icon(usesAppleDesign(context)
                  ? CupertinoIcons.photo
                  : Icons.photo_library_outlined),
            ),
          ),
      ],
    ),
  );
}
