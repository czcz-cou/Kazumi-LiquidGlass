import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/pages/collect/collect_controller.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class CollectButton extends StatefulWidget {
  const CollectButton({
    super.key,
    required this.bangumiItem,
    this.color = Colors.white,
    this.onOpen,
    this.onClose,
    this.useGlass = true,
  }) : _isExtended = false;

  const CollectButton.extend({
    super.key,
    required this.bangumiItem,
    this.color = Colors.white,
    this.onOpen,
    this.onClose,
    this.useGlass = true,
  }) : _isExtended = true;

  final BangumiItem bangumiItem;
  final Color color;
  final bool _isExtended;

  /// Whether the Liquid Glass surface and the blur-backed action sheet may be
  /// used. Pass `false` when the button floats over live video output: Impeller
  /// can abort when a `BackdropFilter` is composited above the video texture
  /// (`flutter/flutter#185506`), so the player uses a plain white icon button
  /// and the blur-free [showVideoActionSheet].
  final bool useGlass;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  State<CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<CollectButton> {
  final _collectController = inject<CollectController>();

  String _labelFor(CollectType type) =>
      type == CollectType.none ? '未追' : type.label;

  IconData _iconFor(CollectType type) => switch (type) {
    CollectType.none => KazumiIcons.favoriteBorder.resolve(context),
    CollectType.watching => KazumiIcons.favorite.resolve(context),
    CollectType.planToWatch => KazumiIcons.starRounded.resolve(context),
    CollectType.onHold => KazumiIcons.pendingActions.resolve(context),
    CollectType.watched => KazumiIcons.done.resolve(context),
    CollectType.abandoned => KazumiIcons.heartBroken.resolve(context),
  };

  Future<void> _selectType(CollectType type) async {
    if (!mounted ||
        type.value == _collectController.getCollectType(widget.bangumiItem)) {
      return;
    }
    await _collectController.addCollect(widget.bangumiItem, type: type.value);
    if (!mounted) return;
    // Commit feedback: a success notification when a show is added to the
    // collection, a lighter tick when it is removed again.
    KazumiHaptics.play(
      type == CollectType.none ? KazumiHaptic.light : KazumiHaptic.success,
    );
    setState(() {});
  }

  Future<void> _showApplePicker(
    BuildContext context,
    CollectType current,
  ) async {
    widget.onOpen?.call();
    try {
      if (!widget.useGlass) {
        // Above live video: CupertinoActionSheet paints a BackdropFilter, so
        // use the opaque, blur-free sheet instead.
        final selected = await showVideoActionSheet<CollectType>(
          context: context,
          title: '追番状态',
          actions: [
            for (final type in CollectType.values)
              VideoActionSheetAction(
                label: _labelFor(type),
                isDefault: type == current,
                // showCupertinoModalPopup pushes on the root navigator.
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).pop(type),
              ),
          ],
        );
        if (selected != null && mounted) await _selectType(selected);
        return;
      }
      await showCupertinoModalPopup<void>(
        context: context,
        builder: (sheetContext) {
          final checkColor = Theme.of(sheetContext).colorScheme.primary;
          return CupertinoActionSheet(
            title: const Text('追番状态'),
            actions: [
              for (final type in CollectType.values)
                CupertinoActionSheetAction(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _selectType(type);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (type == current) ...[
                        Icon(CupertinoIcons.checkmark,
                            size: 18, color: checkColor),
                        const SizedBox(width: 6),
                      ],
                      Text(_labelFor(type)),
                    ],
                  ),
                ),
            ],
            cancelButton: CupertinoActionSheetAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('取消'),
            ),
          );
        },
      );
    } finally {
      // The external callback may setState on the caller; only fire it while
      // this widget is still mounted.
      if (mounted) widget.onClose?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final collectType = CollectType.fromValue(
      _collectController.getCollectType(widget.bangumiItem),
    );
    if (usesAppleDesign(context)) {
      final label = _labelFor(collectType);
      final icon = _iconFor(collectType);
      final glass = isLiquidGlassEnabled(context) && widget.useGlass;
      if (widget._isExtended) {
        if (glass) {
          return Center(
            widthFactor: 1,
            heightFactor: 1,
            // HIG Color: only the detail page's "开始观看" stays tinted; the
            // collect control is neutral glass in every follow state.
            child: LiquidGlassCapsuleButton(
              tooltip: label,
              label: label,
              icon: icon,
              onPressed: () => _showApplePicker(context, collectType),
            ),
          );
        }
        return FilledButton.icon(
          onPressed: () => _showApplePicker(context, collectType),
          icon: Icon(icon),
          label: Text(label),
        );
      }
      if (glass) {
        // Center keeps the 40 pt circle from stretching to the toolbar height
        // in AppBar / SliverAppBar actions (which use CrossAxisAlignment.stretch).
        return Center(
          child: LiquidGlassCapsuleButton(
            tooltip: label,
            icon: icon,
            // Sits over the detail page's cover art: clear glass with the
            // built-in 35% dimming scrim keeps the glyph legible.
            variant: LiquidGlassVariant.clear,
            width: 40,
            height: 40,
            iconSize: 19,
            onPressed: () => _showApplePicker(context, collectType),
          ),
        );
      }
      // Above live video: keep the white glyph readable on bright media with
      // a 35% dark scrim behind the button (never a BackdropFilter).
      return IconButton(
        onPressed: () => _showApplePicker(context, collectType),
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: Colors.black.withValues(alpha: 0.35),
          foregroundColor: Colors.white,
          fixedSize: const Size.square(40),
        ),
        icon: Icon(icon, color: Colors.white),
      );
    }
    return KazumiMenuButton(
      onClose: widget.onClose,
      onOpen: widget.onOpen,
      crossAxisUnconstrained: false,
      builder: (context, toggle) => widget._isExtended
          ? FilledButton.icon(
              onPressed: toggle,
              icon: Icon(_iconFor(collectType)),
              label: Text(_labelFor(collectType)),
            )
          : IconButton(
              onPressed: toggle,
              tooltip: _labelFor(collectType),
              icon: Icon(_iconFor(collectType), color: widget.color),
            ),
      menuChildren: [
        for (final type in CollectType.values)
          KazumiMenuItem(
            label: _labelFor(type),
            selected: type == collectType,
            onPressed: () => _selectType(type),
          ),
      ],
    );
  }
}
