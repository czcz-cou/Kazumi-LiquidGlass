import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/utils/apple_design.dart';

typedef KazumiMenuBuilder =
    Widget Function(BuildContext context, VoidCallback? toggle);

const _menuItemStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(144, 48)),
  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
  alignment: AlignmentDirectional.centerStart,
  visualDensity: VisualDensity.standard,
);

class KazumiMenuButton extends StatelessWidget {
  const KazumiMenuButton({
    super.key,
    required this.builder,
    required this.menuChildren,
    this.controller,
    this.enabled = true,
    this.animated = false,
    this.crossAxisUnconstrained = true,
    this.consumeOutsideTaps = true,
    this.onOpen,
    this.onClose,
    this.style,
  });

  final KazumiMenuBuilder builder;
  final List<Widget> menuChildren;
  final MenuController? controller;
  final bool enabled;

  /// Opt in only for menus that previously animated.
  final bool animated;
  final bool crossAxisUnconstrained;
  final bool consumeOutsideTaps;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;
  final MenuStyle? style;

  /// Translates the menu entries to Cupertino pull-down menu entries when
  /// every child is a [KazumiMenuItem] or a [Divider]. Anything else (custom
  /// rows, nested submenus) keeps the Material menu, which supports it.
  List<Widget>? _cupertinoChildren(BuildContext context) {
    final checkColor = Theme.of(context).colorScheme.primary;
    final entries = <Widget>[];
    for (final child in menuChildren) {
      if (child is KazumiMenuItem) {
        entries.add(CupertinoMenuItem(
          onPressed: child.onPressed,
          leading: child.leadingIcon,
          isDestructiveAction: child.destructive,
          trailing: child.selected == true
              ? Icon(CupertinoIcons.check_mark, size: 19, color: checkColor)
              : null,
          child: Semantics(
            selected: child.selected,
            inMutuallyExclusiveGroup: child.selected == null ? null : true,
            child: Text(child.label, textAlign: TextAlign.start),
          ),
        ));
      } else if (child is Divider) {
        entries.add(const CupertinoMenuDivider());
      } else {
        return null;
      }
    }
    return entries;
  }

  BoxConstraints? _cupertinoConstraints() {
    final size = style?.maximumSize?.resolve(const <WidgetState>{});
    if (size == null) return null;
    return BoxConstraints(
      maxWidth: size.width.isFinite ? size.width : double.infinity,
      maxHeight: size.height.isFinite ? size.height : double.infinity,
    );
  }

  Widget _buildCupertinoMenu(BuildContext context, List<Widget> children) {
    final brightness = Theme.of(context).brightness;
    return CupertinoTheme(
      data: CupertinoThemeData(brightness: brightness),
      child: CupertinoMenuAnchor(
        controller: controller,
        consumeOutsideTaps: consumeOutsideTaps,
        enableLongPressToOpen: false,
        constraints: _cupertinoConstraints(),
        constrainCrossAxis: !crossAxisUnconstrained,
        onOpen: onOpen,
        onClose: onClose,
        menuChildren: children,
        builder: (context, controller, _) => builder(
          context,
          enabled && children.isNotEmpty
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appleChildren =
        usesAppleDesign(context) ? _cupertinoChildren(context) : null;
    if (appleChildren != null) {
      return _buildCupertinoMenu(context, appleChildren);
    }
    return MenuButtonTheme(
      data: MenuButtonThemeData(
        // Submenu entries must use the same inset as ordinary menu items.
        style: _menuItemStyle.merge(MenuButtonTheme.of(context).style),
      ),
      child: MenuAnchor(
        controller: controller,
        consumeOutsideTap: consumeOutsideTaps,
        crossAxisUnconstrained: crossAxisUnconstrained,
        animated: animated && !MediaQuery.disableAnimationsOf(context),
        onOpen: onOpen,
        onClose: onClose,
        style: style,
        menuChildren: menuChildren,
        builder: (context, controller, _) => builder(
          context,
          enabled && menuChildren.isNotEmpty
              ? () => controller.isOpen ? controller.close() : controller.open()
              : null,
        ),
      ),
    );
  }
}

class KazumiMenuItem extends StatelessWidget {
  const KazumiMenuItem({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.selected,
    this.destructive = false,
    this.requestFocusOnHover = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leadingIcon;

  /// Null for actions; a bool exposes single-choice selection semantics.
  final bool? selected;
  final bool destructive;
  final bool requestFocusOnHover;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = destructive
        ? colors.error
        : selected == true
        ? colors.primary
        : null;
    final foregroundColor = color == null
        ? null
        : WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled) ? null : color,
          );
    return MenuItemButton(
      onPressed: onPressed,
      requestFocusOnHover: requestFocusOnHover,
      style: ButtonStyle(
        foregroundColor: foregroundColor,
        iconColor: foregroundColor,
      ),
      leadingIcon: leadingIcon,
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: selected == null ? null : true,
        child: Text(label, textAlign: TextAlign.start),
      ),
    );
  }
}
