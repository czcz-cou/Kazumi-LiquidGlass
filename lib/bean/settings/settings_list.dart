import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/settings/settings_large_app_bar.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

enum _TileKind { plain, toggle, radio }

class SettingsListPage extends StatelessWidget {
  const SettingsListPage({
    super.key,
    required this.title,
    required this.sections,
    this.subtitle,
    this.onReset,
    this.floatingActionButton,
  });

  final String title;
  final String? subtitle;
  final List<Widget> sections;
  final VoidCallback? onReset;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    return Scaffold(
      body: CustomScrollView(slivers: [
        SettingsLargeAppBar(title: title, subtitle: subtitle, actions: [
          if (onReset != null)
            LiquidGlassActionButton(
              icon: design.apple
                  ? CupertinoIcons.arrow_counterclockwise
                  : KazumiIcons.settingsBackupRestoreRounded.resolve(context),
              tooltip: '恢复默认',
              onPressed: onReset,
            ),
        ]),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, design.apple ? 32 : 24),
          sliver: SliverList.separated(
            itemCount: sections.length,
            separatorBuilder: (_, _) => SizedBox(
              height: design.apple ? design.sectionSpacing : 24,
            ),
            itemBuilder: (context, index) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: sections[index],
              ),
            ),
          ),
        ),
      ]),
      floatingActionButton: floatingActionButton,
    );
  }
}

class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.tiles,
    this.title,
    this.bottomInfo,
  });

  final List<Widget> tiles;
  final Widget? title;
  final Widget? bottomInfo;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SectionHeader(title: title!),
          ),
        SplitListGroup(children: tiles),
        if (bottomInfo != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: DefaultTextStyle.merge(
              style: textTheme.bodySmall?.copyWith(
                color: design.apple
                    ? design.secondaryLabel
                    : colorScheme.onSurfaceVariant,
              ),
              child: bottomInfo!,
            ),
          ),
      ],
    );
  }
}

class SettingsRadioSection<T> extends StatelessWidget {
  const SettingsRadioSection({
    super.key,
    required this.groupValue,
    required this.onChanged,
    required this.tiles,
    this.title,
    this.bottomInfo,
  });

  final T? groupValue;
  final ValueChanged<T?> onChanged;
  final List<Widget> tiles;
  final Widget? title;
  final Widget? bottomInfo;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<T>(
      groupValue: groupValue,
      onChanged: onChanged,
      child: SettingsSection(
        title: title,
        tiles: tiles,
        bottomInfo: bottomInfo,
      ),
    );
  }
}

Color _disabledOn(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38);

class SettingsTileFrame extends StatelessWidget {
  const SettingsTileFrame({
    super.key,
    required this.child,
    this.twoLine = false,
  });

  final Widget child;
  final bool twoLine;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: twoLine ? 72 : 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: child,
        ),
      );
}

class _TileLabel extends StatelessWidget {
  const _TileLabel({
    required this.title,
    this.description,
    this.enabled = true,
  });

  final Widget title;
  final Widget? description;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final design = KazumiDesignTokens.of(context);
    final disabled = enabled ? null : _disabledOn(context);
    final titleStyle = textTheme.bodyLarge?.copyWith(
      color: disabled ?? colorScheme.onSurface,
    );
    final descriptionStyle = (design.apple
            ? textTheme.bodySmall
            : textTheme.bodyMedium)
        ?.copyWith(
      color: disabled ??
          (design.apple ? design.secondaryLabel : colorScheme.onSurfaceVariant),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DefaultTextStyle.merge(style: titleStyle, child: title),
        if (description != null)
          DefaultTextStyle.merge(
            style: descriptionStyle,
            child: description!,
          ),
      ],
    );
  }
}

class _TileValue extends StatelessWidget {
  const _TileValue({required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    return DefaultTextStyle.merge(
      style: (design.apple
              ? Theme.of(context).textTheme.bodyLarge
              : Theme.of(context).textTheme.bodyMedium)
          ?.copyWith(
        color: enabled
            ? (design.apple
                ? design.secondaryLabel
                : Theme.of(context).colorScheme.onSurfaceVariant)
            : _disabledOn(context),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      child: child,
    );
  }
}

class SettingsCategoryTile extends StatelessWidget {
  const SettingsCategoryTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.description,
    this.external = false,
  });

  final IconData icon;
  final String title;
  final String? description;
  final bool external;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final design = KazumiDesignTokens.of(context);
    return InkWell(
      onTap: onTap,
      statesController: SplitListRow.statesOf(context),
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: SettingsTileFrame(
        twoLine: description != null,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: ShapeDecoration(
                color: colorScheme.secondaryContainer,
                shape: design.apple
                    ? RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(10),
                      )
                    : const CircleBorder(),
              ),
              child: Icon(
                icon,
                size: 18,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TileLabel(
                title: Text(title),
                description: description == null
                    ? null
                    : Text(
                        description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 24,
              child: design.apple
                  ? Icon(
                      external
                          ? CupertinoIcons.arrow_up_right
                          : CupertinoIcons.chevron_right,
                      size: 16,
                      color: design.tertiaryLabel,
                    )
                  : Icon(
                      external
                          ? KazumiIcons.openInNewRounded.resolve(context)
                          : KazumiIcons.chevronRightRounded.resolve(context),
                      size: external ? 20 : 24,
                      color: colorScheme.onSurfaceVariant,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the end stop that Flutter drops for a slider with divisions.
class _EndStopTrackShape extends GappedSliderTrackShape {
  const _EndStopTrackShape();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) =>
      super.paint(
        context,
        offset,
        parentBox: parentBox,
        sliderTheme: sliderTheme,
        enableAnimation: enableAnimation,
        textDirection: textDirection,
        thumbCenter: thumbCenter,
        secondaryOffset: secondaryOffset,
        isEnabled: isEnabled,
        additionalActiveTrackHeight: additionalActiveTrackHeight,
      );
}

class SettingsSliderTile extends StatelessWidget {
  const SettingsSliderTile({
    super.key,
    required this.title,
    required this.value,
    required this.valueLabel,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });

  final Widget title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _TileLabel(title: title)),
                const SizedBox(width: 12),
                _TileValue(child: Text(valueLabel)),
              ],
            ),
            if (KazumiDesignTokens.of(context).apple)
              SizedBox(
                height: 32,
                child: CupertinoSlider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  divisions: divisions,
                  activeColor: Theme.of(context).colorScheme.primary,
                  onChanged: onChanged,
                ),
              )
            else
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackShape: const _EndStopTrackShape(),
                  tickMarkShape: SliderTickMarkShape.noTickMark,
                ),
                child: Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: divisions,
                  showValueIndicator: ShowValueIndicator.never,
                  padding: EdgeInsets.zero,
                  onChanged: onChanged,
                ),
              ),
          ],
        ),
      );
}

class SettingsTile<T> extends StatelessWidget {
  /// Trailing disclosure chevron for navigable rows, matching the active
  /// platform (Cupertino chevron on Apple, Material chevron elsewhere).
  static Widget chevron(BuildContext context) {
    final apple = usesAppleDesign(context);
    return Icon(
      apple ? CupertinoIcons.chevron_right : Icons.chevron_right_rounded,
      size: apple ? 16 : 24,
      color: apple ? KazumiDesignTokens.of(context).tertiaryLabel : null,
    );
  }

  const SettingsTile({
    super.key,
    required this.title,
    this.description,
    this.trailing,
    this.value,
    this.onPressed,
    this.enabled = true,
  })  : _kind = _TileKind.plain,
        onToggle = null,
        initialValue = null,
        radioValue = null;

  /// Row taps pass null to [onToggle]; switch gestures pass the new value.
  const SettingsTile.switchTile({
    super.key,
    required this.title,
    required this.initialValue,
    required this.onToggle,
    this.description,
    this.enabled = true,
  })  : _kind = _TileKind.toggle,
        trailing = null,
        value = null,
        onPressed = null,
        radioValue = null;

  const SettingsTile.radioTile({
    super.key,
    required this.title,
    required T this.radioValue,
    this.description,
    this.enabled = true,
  })  : _kind = _TileKind.radio,
        trailing = null,
        value = null,
        onPressed = null,
        onToggle = null,
        initialValue = null;

  final Widget title;

  final Widget? description;
  final Widget? trailing;
  final Widget? value;
  final void Function(BuildContext context)? onPressed;
  final void Function(bool? value)? onToggle;
  final bool? initialValue;
  final T? radioValue;
  final bool enabled;
  final _TileKind _kind;

  VoidCallback? _tapHandler(BuildContext context) {
    if (!enabled) {
      return null;
    }
    switch (_kind) {
      case _TileKind.plain:
        return onPressed == null ? null : () => onPressed!(context);
      case _TileKind.toggle:
        return onToggle == null ? null : () => onToggle!(null);
      case _TileKind.radio:
        final registry = RadioGroup.maybeOf<T>(context);
        return registry == null ? null : () => registry.onChanged(radioValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRadio = _kind == _TileKind.radio;
    final radioGroup = isRadio ? RadioGroup.maybeOf<T>(context) : null;
    final radioSelected =
        isRadio && radioGroup?.groupValue == radioValue;
    final row = InkWell(
      onTap: _tapHandler(context),
      statesController: SplitListRow.statesOf(context),
      overlayColor: KazumiDesignTokens.rowOverlay(context),
      child: SettingsTileFrame(
        twoLine: description != null,
        child: Row(
          children: [
            Expanded(
              child: _TileLabel(
                title: title,
                description: description,
                enabled: enabled,
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 12),
              _TileValue(enabled: enabled, child: value!),
            ],
            if (trailing != null) ...[
              SizedBox(width: value == null ? 12 : 4),
              IconTheme.merge(
                data: IconThemeData(
                  color: enabled
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : _disabledOn(context),
                ),
                child: trailing!,
              ),
            ],
            if (_kind == _TileKind.toggle) ...[
              const SizedBox(width: 12),
              // Adaptive: renders the native Cupertino switch on iOS and
              // the Material switch everywhere else.
              Switch.adaptive(
                value: initialValue ?? false,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: enabled ? onToggle : null,
              ),
            ],
            if (isRadio) ...[
              const SizedBox(width: 12),
              if (KazumiDesignTokens.of(context).apple)
                // iOS grouped lists mark the selection with a tinted checkmark
                // instead of a Material radio ring.
                SizedBox.square(
                  dimension: 20,
                  child: radioSelected
                      ? Icon(
                          CupertinoIcons.checkmark,
                          size: 20,
                          color: enabled
                              ? Theme.of(context).colorScheme.primary
                              : _disabledOn(context),
                        )
                      : null,
                )
              else
                SizedBox.square(
                  dimension: 20,
                  child: Radio<T>(value: radioValue as T, enabled: enabled),
                ),
            ],
          ],
        ),
      ),
    );
    if (!isRadio) return row;
    // The Material branch renders an internal Radio<T>, which already provides
    // the single-choice semantics; wrapping it again would duplicate the node.
    // On Apple the checkmark replaces that radio, so restore the mutually
    // exclusive group, checked and disabled state here. MergeSemantics folds
    // the InkWell tap action into the one exposed node; `selected` is not set
    // (checked is the radio state).
    if (!KazumiDesignTokens.of(context).apple) return row;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: radioSelected,
        enabled: enabled,
        child: row,
      ),
    );
  }
}
