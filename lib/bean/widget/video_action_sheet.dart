import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/utils/apple_design.dart';

/// Maximum width of the compact action panel used on iPhone landscape.
const double _kCompactLandscapePanelMaxWidth = 340;

/// Whether the action sheet should use the compact, centered panel used on
/// iPhone landscape instead of the full-width bottom sheet.
bool _usesCompactPhoneLandscape(BuildContext context) {
  if (!usesAppleTouchUI(context)) return false;
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.shortestSide < 600;
}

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

/// A blur-free action sheet that is safe to present above live video output.
///
/// Flutter's [CupertinoActionSheet] paints a [BackdropFilter] behind its actions.
/// On iOS Impeller a `BackdropFilter` composited over a live video texture can
/// abort the process (`flutter/flutter#185506`, `Check failed: back_texture`),
/// so the player uses this opaque, blur-free sheet instead. It renders the same
/// iOS visual grammar: a rounded action group, hairline separators, tinted
/// 44 pt+ rows and a detached cancel button.
///
/// In portrait and on iPad it is a bottom action sheet positioned above the
/// home indicator. On iPhone landscape it becomes a centered compact panel
/// (at most 340 pt wide) whose action group scrolls inside its card while the
/// cancel button stays pinned and visible.
Future<T?> showVideoActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<VideoActionSheetAction> actions,
  String cancelLabel = '取消',
}) {
  Widget builder(BuildContext sheetContext) => _VideoActionSheet<T>(
    title: title,
    message: message,
    actions: actions,
    cancelLabel: cancelLabel,
  );

  if (_usesCompactPhoneLandscape(context)) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.4),
      transitionDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) =>
          builder(dialogContext),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = animation.drive(
          CurveTween(curve: Curves.easeOutCubic),
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  return showCupertinoModalPopup<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: builder,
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
    final groupShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(24),
    );
    final groupChildren = <Widget>[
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
    ];
    final cancelButton = _VideoSheetActionButton(
      showCheckmark: false,
      action: VideoActionSheetAction(
        label: cancelLabel,
        isDefault: true,
        onPressed: () => Navigator.of(context).pop<T>(),
      ),
    );

    if (_usesCompactPhoneLandscape(context)) {
      final panelShadow = [
        BoxShadow(
          color: Colors.black.withValues(
            alpha: theme.brightness == Brightness.dark ? 0.12 : 0.22,
          ),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final panelWidth = math.min(
                _kCompactLandscapePanelMaxWidth,
                constraints.maxWidth,
              );
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: panelWidth,
                    maxHeight: constraints.maxHeight,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(
                        // Only the action group scrolls: the pinned Cancel
                        // button below stays fully visible at every height
                        // and text size.
                        child: _VideoSheetCard(
                          color: surface,
                          shape: groupShape,
                          shadows: panelShadow,
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: groupChildren,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _VideoSheetCard(
                        color: surface,
                        shape: groupShape,
                        shadows: panelShadow,
                        child: cancelButton,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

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
              _VideoSheetCard(
                color: surface,
                shape: groupShape,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: groupChildren,
                ),
              ),
              const SizedBox(height: 14),
              _VideoSheetCard(
                color: surface,
                shape: groupShape,
                child: cancelButton,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoSheetCard extends StatelessWidget {
  const _VideoSheetCard({
    required this.color,
    required this.shape,
    required this.child,
    this.shadows,
  });

  final Color color;
  final ShapeBorder shape;
  final Widget child;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(shape: shape, shadows: shadows),
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: child,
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
