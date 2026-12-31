import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';

/// Resolves to false when the dialog is dismissed.
Future<bool> showDestructiveConfirmDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? message,
  String cancelLabel = '取消',
  required String confirmLabel,
}) async =>
    await KazumiDialog.show<bool>(
      context: context,
      builder: (context) {
        return KazumiAlertDialog(
          icon: icon,
          showIconOnApple: true,
          title: title,
          message: message,
          actions: [
            KazumiAlertAction(
              label: cancelLabel,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            KazumiAlertAction(
              label: confirmLabel,
              isDefault: true,
              isDestructive: true,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    ) ??
    false;
