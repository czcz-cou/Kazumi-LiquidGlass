import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class SettingsDropdownTile<T> extends StatefulWidget {
  const SettingsDropdownTile({
    super.key,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.description,
    this.icons = const {},
    this.fallbackLabel = '',
    this.enabled = true,
  });

  final Widget title;
  final Widget? description;
  final T value;
  final Map<T, String> options;
  final Map<T, IconData> icons;
  final ValueChanged<T> onChanged;
  final String fallbackLabel;
  final bool enabled;

  @override
  State<SettingsDropdownTile<T>> createState() =>
      _SettingsDropdownTileState<T>();
}

class _SettingsDropdownTileState<T> extends State<SettingsDropdownTile<T>> {
  final _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.options.isNotEmpty;
    final apple = usesAppleDesign(context);
    return SettingsTile(
      title: widget.title,
      description: widget.description,
      enabled: enabled,
      onPressed: (_) =>
          _controller.isOpen ? _controller.close() : _controller.open(),
      value: KazumiMenuButton(
        controller: _controller,
        enabled: enabled,
        builder: (_, _) =>
            Text(widget.options[widget.value] ?? widget.fallbackLabel),
        menuChildren: [
          for (final entry in widget.options.entries)
            KazumiMenuItem(
              label: entry.value,
              selected: entry.key == widget.value,
              leadingIcon: widget.icons[entry.key] == null
                  ? null
                  : Icon(widget.icons[entry.key]),
              requestFocusOnHover: false,
              onPressed: enabled ? () => widget.onChanged(entry.key) : null,
            ),
        ],
      ),
      trailing: Icon(
        apple
            ? CupertinoIcons.chevron_up_chevron_down
            : KazumiIcons.arrowDropDownRounded.resolve(context),
      ),
    );
  }
}
