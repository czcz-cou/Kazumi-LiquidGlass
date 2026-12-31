import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/apple_materials.dart';
import 'package:kazumi/utils/apple_design.dart';

/// One button of a [KazumiAlertDialog].
class KazumiAlertAction {
  const KazumiAlertAction({
    required this.label,
    this.onPressed,
    this.isDefault = false,
    this.isDestructive = false,
    this.enabled = true,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// The preferred action: semibold on iOS, the filled button on Material.
  final bool isDefault;

  /// Destructive actions render in the system red on both platforms.
  final bool isDestructive;

  final bool enabled;

  /// Requests keyboard focus when the dialog opens. Material forwards it to
  /// the button's `autofocus`; Apple focuses the action row and activates it
  /// on Enter / Space.
  final bool autofocus;
}

/// Material action buttons for [KazumiAlertAction]s, matching the Material
/// branch of [KazumiAlertDialog].
///
/// Exposed so dialogs that keep a bespoke Material layout (custom header or
/// large icon badge) can reuse the exact same action styling and semantics.
List<Widget> kazumiMaterialAlertActions(
  BuildContext context,
  List<KazumiAlertAction> actions,
) {
  final colors = Theme.of(context).colorScheme;
  return [
    for (final action in actions)
      if (action.isDefault)
        FilledButton(
          autofocus: action.autofocus,
          style: action.isDestructive
              ? FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                )
              : null,
          onPressed: action.enabled ? action.onPressed : null,
          child: Text(action.label),
        )
      else
        TextButton(
          autofocus: action.autofocus,
          style: action.isDestructive
              ? TextButton.styleFrom(foregroundColor: colors.error)
              : null,
          onPressed: action.enabled ? action.onPressed : null,
          child: Text(action.label),
        ),
  ];
}

/// Adaptive alert dialog.
///
/// On Apple platforms it renders the native `UIAlertController` look: a
/// compact translucent card, a centred semibold title (Apple `titleMedium`,
/// 17 pt at default Dynamic Type), a message in Apple `bodySmall` (13 pt), a
/// body in Dynamic Type styles (never clamped), hairline separators and
/// tinted 44 pt buttons (two actions sit side by side, three or more stack
/// vertically). Every other platform keeps the Material [AlertDialog] with
/// the same semantics.
///
/// Use [content] for rich bodies (forms, option lists). On iOS the body sits
/// below the title/message inside the same card.
class KazumiAlertDialog extends StatelessWidget {
  const KazumiAlertDialog({
    super.key,
    this.icon,
    this.title,
    this.message,
    this.content,
    required this.actions,
    this.scrollable,
    this.constraints,
    this.allowBlur = true,
    this.showIconOnApple = false,
  });

  /// Optional leading icon. Material shows it in the dialog header; iOS hides
  /// it by default because system alerts are text-only (HIG Alerts). Pass
  /// [showIconOnApple] for the rare data-loss confirmation that keeps a badge.
  final IconData? icon;

  final String? title;
  final String? message;

  /// Arbitrary body below [title]/[message] (text fields, option lists ...).
  final Widget? content;

  final List<KazumiAlertAction> actions;

  /// Whether the card scrolls when its body exceeds the available height.
  ///
  /// Defaults per platform: Material keeps [AlertDialog]'s non-scrolling body
  /// (`false`), while the compact Apple card scrolls (`true`) so tall bodies
  /// stay reachable inside the 84% height cap.
  final bool? scrollable;

  /// Optional width/height limits. Defaults match the platform conventions.
  final BoxConstraints? constraints;

  /// Whether the Apple card may use its regular blurred material. Player
  /// dialogs that appear above live video must pass `false`: Impeller can
  /// abort when a `BackdropFilter` is composited over a video texture, so they
  /// get the opaque grouped fill with no blur or shadow instead.
  final bool allowBlur;

  /// Whether the Apple alert shows [icon]. Apple system alerts are text-only;
  /// only rare data-loss confirmations opt in.
  final bool showIconOnApple;

  /// Key on the Apple card surface, so tests can measure the real card size.
  static const Key cardKey = ValueKey('kazumi-alert-card');

  @override
  Widget build(BuildContext context) {
    if (!usesAppleDesign(context)) return _buildMaterial(context);
    return _buildApple(context);
  }

  Widget _buildMaterial(BuildContext context) {
    Widget? body;
    if (message != null && content != null) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Text(message!), const SizedBox(height: 12), content!],
      );
    } else if (content != null) {
      body = content;
    } else if (message != null) {
      body = Text(message!);
    }
    return AlertDialog(
      scrollable: scrollable ?? false,
      constraints:
          constraints ?? const BoxConstraints(minWidth: 280, maxWidth: 440),
      icon: icon == null ? null : Icon(icon),
      title: title == null ? null : Text(title!),
      content: body,
      actions: kazumiMaterialAlertActions(context, actions),
    );
  }

  Widget _buildApple(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final screen = MediaQuery.sizeOf(context);
    final hasRichBody = content != null;
    final preferredWidth = hasRichBody ? 320.0 : 270.0;
    final maxWidth = constraints != null
        ? math.min(constraints!.maxWidth, screen.width - 40)
        : math.min(preferredWidth, screen.width - 64);

    // Use the Apple theme's Dynamic Type ramp instead of hard-coded point
    // sizes. Text scaling is never clamped: the body scrolls and the action
    // row stacks vertically at accessibility sizes so nothing is truncated.
    final titleStyle =
        (theme.textTheme.titleMedium ??
                const TextStyle(fontSize: 17, height: 22 / 17))
            .copyWith(fontWeight: FontWeight.w600, color: design.label);
    final messageStyle =
        (theme.textTheme.bodySmall ??
                const TextStyle(fontSize: 13, height: 18 / 13))
            .copyWith(color: design.secondaryLabel);
    final header = <Widget>[
      if (icon != null && showIconOnApple) ...[
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 26, color: theme.colorScheme.onPrimaryContainer),
        ),
        const SizedBox(height: 14),
      ],
      if (title != null)
        Text(title!, textAlign: TextAlign.center, style: titleStyle),
      if (message != null) ...[
        if (title != null) const SizedBox(height: 4),
        Text(message!, textAlign: TextAlign.center, style: messageStyle),
      ],
      if (hasRichBody) ...[
        if (title != null || message != null) const SizedBox(height: 14),
        content!,
      ],
    ];

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: header,
    );

    // Alerts use Apple's standard regular material: a 24 pt backdrop blur
    // with an 82% secondarySystemGroupedBackground fill. The surface falls
    // back to a fully opaque fill with no blur or shadow when Reduce
    // Transparency or Increase Contrast is enabled (AppleMaterialSurface).
    final card = AppleMaterialSurface(
      key: cardKey,
      borderRadius: BorderRadius.circular(28),
      superellipse: true,
      allowBlur: allowBlur,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: (scrollable ?? true)
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: body,
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: body,
                  ),
          ),
          _AppleAlertActions(actions: actions),
        ],
      ),
    );

    // DialogRoute hands its builder tight, full-screen constraints inside a
    // SafeArea. Without a Center (and without honoring the keyboard inset)
    // ConstrainedBox would be forced to fill the whole screen, hiding the
    // modal barrier and letting the software keyboard cover the card.
    final insets = MediaQuery.viewInsetsOf(context);
    final availableHeight = math.max(0.0, screen.height - insets.vertical);
    return AnimatedPadding(
      padding: EdgeInsets.fromLTRB(
        20 + insets.left,
        24 + insets.top,
        20 + insets.right,
        24 + insets.bottom,
      ),
      duration: const Duration(milliseconds: 100),
      curve: Curves.decelerate,
      child: MediaQuery.removeViewInsets(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        child: Center(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                maxHeight: availableHeight * 0.84,
              ),
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}

class _AppleAlertActions extends StatelessWidget {
  const _AppleAlertActions({required this.actions});

  final List<KazumiAlertAction> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final design = KazumiDesignTokens.of(context);
    // HIG: stack the two buttons when Dynamic Type reaches accessibility
    // sizes, or when the measured labels cannot fit side by side inside the
    // card width. Both buttons then get full-width rows and can wrap.
    final largeText = MediaQuery.textScalerOf(context).scale(17) > 22;
    if (actions.length != 2 || largeText) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final action in actions) ...[
            ColoredBox(
              color: design.separator,
              child: const SizedBox(height: 0.5, width: double.infinity),
            ),
            _AppleAlertButton(action: action),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = Theme.of(context).textTheme.bodyLarge ??
            const TextStyle(fontSize: 17, height: 22 / 17);
        final scaler = MediaQuery.textScalerOf(context);
        var required = 0.5;
        for (final action in actions) {
          final painter = TextPainter(
            text: TextSpan(text: action.label, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          // 16 pt horizontal padding on both sides of each button.
          required += painter.width + 32;
          painter.dispose();
        }
        final stack = constraints.maxWidth < required;
        if (stack) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in actions) ...[
                ColoredBox(
                  color: design.separator,
                  child: const SizedBox(height: 0.5, width: double.infinity),
                ),
                _AppleAlertButton(action: action),
              ],
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColoredBox(
              color: design.separator,
              child: const SizedBox(height: 0.5, width: double.infinity),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _AppleAlertButton(action: actions[0])),
                  ColoredBox(
                    color: design.separator,
                    child: const SizedBox(width: 0.5, height: double.infinity),
                  ),
                  Expanded(child: _AppleAlertButton(action: actions[1])),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AppleAlertButton extends StatefulWidget {
  const _AppleAlertButton({required this.action});

  final KazumiAlertAction action;

  @override
  State<_AppleAlertButton> createState() => _AppleAlertButtonState();
}

class _AppleAlertButtonState extends State<_AppleAlertButton> {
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
      // Alert buttons intentionally do not play haptics (stage 4 haptic table).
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
      child: FocusableActionDetector(
        autofocus: action.autofocus,
        enabled: enabled,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              invoke();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => _setPressed(true) : null,
          onTapUp: enabled ? (_) => _setPressed(false) : null,
          onTapCancel: enabled ? () => _setPressed(false) : null,
          onTap: enabled ? invoke : null,
          child: ColoredBox(
            color: _pressed ? design.fill : Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  child: Text(
                    action.label,
                    textAlign: TextAlign.center,
                    style:
                        (theme.textTheme.bodyLarge ??
                                const TextStyle(fontSize: 17, height: 22 / 17))
                            .copyWith(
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
      ),
    );
  }
}
