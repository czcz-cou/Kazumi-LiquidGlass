import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/utils/apple_design.dart';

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
    barrierColor: Colors.black.withValues(alpha: 0.4),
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
    // Opaque grouped surface: this sheet is presented above live video, where
    // an Impeller BackdropFilter can abort the process, so it intentionally
    // never uses blur or translucency even outside Reduce Transparency mode.
    final surface = design.palette.secondarySystemGroupedBackground;
    final captionStyle =
        (theme.textTheme.bodySmall ??
                const TextStyle(fontSize: 13, height: 18 / 13))
            .copyWith(color: design.secondaryLabel);
    final header = <Widget>[
      if (title != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            title!,
            textAlign: TextAlign.center,
            style: captionStyle.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      if (message != null)
        Padding(
          padding: EdgeInsets.fromLTRB(16, title != null ? 4 : 0, 16, 0),
          child: Text(
            message!,
            textAlign: TextAlign.center,
            style: captionStyle,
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
              child: Column(mainAxisSize: MainAxisSize.min, children: header),
            ),
          for (var i = 0; i < actions.length; i++) ...[
            // Index-based: two `const` actions with equal fields are
            // canonicalised into the same instance, so identity checks would
            // drop the separator between them.
            if (header.isNotEmpty || i > 0)
              ColoredBox(
                color: design.separator,
                child: const SizedBox(height: 0.5, width: double.infinity),
              ),
            _VideoSheetActionButton(action: actions[i]),
          ],
        ],
      ),
    );

    // No text-scale clamp: at accessibility sizes the sheet scrolls vertically
    // and labels wrap, instead of clipping or ellipsizing actions.
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              group,
              const SizedBox(height: 14),
              Material(
                color: surface,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: _VideoSheetActionButton(
                  showCheckmark: false,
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
      ),
    );
  }
}

class _VideoSheetActionButton extends StatefulWidget {
  const _VideoSheetActionButton({
    required this.action,
    this.showCheckmark = true,
  });

  final VideoActionSheetAction action;
  final bool showCheckmark;

  @override
  State<_VideoSheetActionButton> createState() =>
      _VideoSheetActionButtonState();
}

class _VideoSheetActionButtonState extends State<_VideoSheetActionButton> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed != pressed && mounted) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final action = widget.action;
    final enabled = action.enabled && action.onPressed != null;
    final color = !enabled
        ? design.tertiaryLabel
        : action.isDestructive
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    void invoke() {
      _setPressed(false);
      // Action-sheet rows do not play haptics.
      action.onPressed!.call();
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: action.label,
      // `excludeSemantics` drops the GestureDetector's action, so the node
      // itself must expose the tap action for VoiceOver.
      onTap: enabled ? invoke : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTap: enabled ? invoke : null,
        child: ColoredBox(
          color: _pressed ? design.fill : Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (action.isDefault &&
                        widget.showCheckmark &&
                        enabled) ...[
                      Icon(CupertinoIcons.checkmark, size: 18, color: color),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        action.label,
                        textAlign: TextAlign.center,
                        style:
                            (theme.textTheme.bodyLarge ??
                                    const TextStyle(
                                      fontSize: 17,
                                      height: 22 / 17,
                                    ))
                                .copyWith(
                                  fontWeight: action.isDefault
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: color,
                                ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
