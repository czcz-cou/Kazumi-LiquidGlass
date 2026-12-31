import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';

/// One row of a [showVideoActionSheet].
class VideoActionSheetAction {
  const VideoActionSheetAction({
    required this.label,
    this.onPressed,
    this.isDefault = false,
    this.isDestructive = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Preferred action: rendered semibold.
  final bool isDefault;

  /// Destructive action: rendered in the system red.
  final bool isDestructive;

  /// Disabled actions are dimmed and ignore taps (and do not close the sheet).
  final bool enabled;
}

/// A bottom action sheet that is safe to present above live video output.
///
/// Flutter's [CupertinoActionSheet] paints a [BackdropFilter] behind its actions.
/// On iOS Impeller a `BackdropFilter` composited over a live video texture can
/// abort the process (`flutter/flutter#185506`, `Check failed: back_texture`),
/// so the player uses this opaque, blur-free sheet instead. It renders the same
/// iOS visual grammar: a rounded action group, hairline separators, tinted
/// 44 pt+ rows and a detached cancel button, positioned above the home
/// indicator.
Future<T?> showVideoActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<VideoActionSheetAction> actions,
  String cancelLabel = '取消',
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    barrierColor: const Color(0x66000000),
    builder: (sheetContext) => _VideoActionSheet<T>(
      title: title,
      message: message,
      actions: actions,
      cancelLabel: cancelLabel,
    ),
  );
}

class _VideoActionSheet<T> extends StatelessWidget {
  const _VideoActionSheet({
    required this.title,
    required this.message,
    required this.actions,
    required this.cancelLabel,
  });

  final String? title;
  final String? message;
  final List<VideoActionSheetAction> actions;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = dark ? const Color(0xF22C2C2E) : const Color(0xF7F2F2F7);
    final header = <Widget>[
      if (title != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            title!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              height: 18 / 13,
              fontWeight: FontWeight.w600,
              color: design.secondaryLabel,
            ),
          ),
        ),
      if (message != null)
        Padding(
          padding: EdgeInsets.fromLTRB(16, title != null ? 4 : 0, 16, 0),
          child: Text(
            message!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              height: 18 / 13,
              color: design.secondaryLabel,
            ),
          ),
        ),
    ];

    final group = Material(
      color: surface,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: header,
              ),
            ),
          for (final action in actions) ...[
            if (header.isNotEmpty || action != actions.first)
              ColoredBox(
                color: design.separator,
                child: const SizedBox(height: 0.5, width: double.infinity),
              ),
            _VideoSheetActionButton<T>(action: action),
          ],
        ],
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            group,
            const SizedBox(height: 8),
            Material(
              color: surface,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: _VideoSheetActionButton<T>(
                action: VideoActionSheetAction(
                  label: cancelLabel,
                  isDefault: true,
                  onPressed: () => Navigator.of(context).pop<T>(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoSheetActionButton<T> extends StatefulWidget {
  const _VideoSheetActionButton({
    required this.action,
    this.popWith,
  });

  final VideoActionSheetAction action;

  /// Value passed to `Navigator.pop` when the action has no custom callback.
  final T? popWith;

  @override
  State<_VideoSheetActionButton<T>> createState() =>
      _VideoSheetActionButtonState<T>();
}

class _VideoSheetActionButtonState<T>
    extends State<_VideoSheetActionButton<T>> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed != pressed && mounted) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final action = widget.action;
    final enabled = action.enabled;
    final hasHandler = action.onPressed != null || widget.popWith != null;
    final tappable = enabled && hasHandler;
    final color = !tappable
        ? design.tertiaryLabel
        : action.isDestructive
            ? theme.colorScheme.error
            : theme.colorScheme.primary;
    void invoke() {
      _setPressed(false);
      KazumiHaptics.play(
        action.isDefault ? KazumiHaptic.light : KazumiHaptic.selection,
      );
      final onPressed = action.onPressed;
      if (onPressed != null) {
        onPressed();
      } else {
        Navigator.of(context).pop<T>(widget.popWith);
      }
    }

    return Semantics(
      button: true,
      enabled: tappable,
      label: action.label,
      // `excludeSemantics` drops the GestureDetector's action, so the node
      // itself must expose the tap action for VoiceOver.
      onTap: tappable ? invoke : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: tappable ? (_) => _setPressed(true) : null,
        onTapUp: tappable ? (_) => _setPressed(false) : null,
        onTapCancel: tappable ? () => _setPressed(false) : null,
        onTap: tappable ? invoke : null,
        child: ColoredBox(
          color: _pressed ? design.fill : const Color(0x00000000),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Text(
                  action.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 17,
                    height: 22 / 17,
                    fontWeight: action.isDefault
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
