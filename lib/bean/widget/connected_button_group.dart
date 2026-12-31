import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/expressive_motion.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';

// Compose Material 3 connected button group tokens, small size.
const double _height = 40;
const double _gap = 2;
const double _innerCorner = 8;
const double _pressedInnerCorner = 4;

/// Single-choice control.
///
/// Apple platforms render a native-looking segmented control (gray track,
/// sliding white thumb). Other platforms keep the Material 3 Expressive
/// connected button group.
class ConnectedButtonGroup<T> extends StatelessWidget {
  const ConnectedButtonGroup({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.expanded = true,
    this.color,
  });

  final List<ButtonSegment<T>> segments;
  final T? selected;

  /// Null disables the group.
  final ValueChanged<T>? onSelected;
  final bool expanded;

  /// Container of the unselected segments.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final onSelected = this.onSelected;
    if (usesAppleTouchUI(context)) {
      return _AppleSegmentedControl<T>(
        segments: segments,
        selected: selected,
        onSelected: onSelected,
        expanded: expanded,
      );
    }
    return Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      spacing: _gap,
      children: [
        for (final (index, segment) in segments.indexed)
          Flexible(
            flex: expanded ? 1 : 0,
            fit: expanded ? FlexFit.tight : FlexFit.loose,
            child: _ConnectedButton(
              segment: segment,
              expanded: expanded,
              color: color,
              selected: segment.value == selected,
              leading: index == 0,
              trailing: index == segments.length - 1,
              onPressed: onSelected == null || !segment.enabled
                  ? null
                  : () => onSelected(segment.value),
            ),
          ),
      ],
    );
  }
}

class _AppleSegmentedControl<T> extends StatelessWidget {
  const _AppleSegmentedControl({
    required this.segments,
    required this.selected,
    required this.onSelected,
    required this.expanded,
  });

  final List<ButtonSegment<T>> segments;
  final T? selected;
  final ValueChanged<T>? onSelected;
  final bool expanded;

  static const double _gutter = 2;
  static const double _thumbRadius = 9;

  static List<BoxShadow> _thumbShadows(Brightness brightness) => [
        BoxShadow(
          color: Colors.black.withValues(
            alpha: brightness == Brightness.dark ? 0.30 : 0.12,
          ),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: Colors.black.withValues(
            alpha: brightness == Brightness.dark ? 0.18 : 0.06,
          ),
          blurRadius: 1,
          offset: const Offset(0, 0.5),
        ),
      ];

  Widget _label(
    BuildContext context,
    ButtonSegment<T> segment, {
    required bool isSelected,
    required Color color,
  }) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 5,
      children: [
        if (segment.icon != null)
          IconTheme.merge(
            data: IconThemeData(color: color, size: 16),
            child: segment.icon!,
          ),
        if (segment.label != null)
          Flexible(
            child: DefaultTextStyle.merge(
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
              child: segment.label!,
            ),
          ),
      ],
    );
  }

  Widget _slot(
    BuildContext context,
    ButtonSegment<T> segment,
    int index, {
    required double visualHeight,
    ShapeDecoration? thumbDecoration,
  }) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final isSelected = index == segments.indexWhere((s) => s.value == selected);
    final enabled = onSelected != null && segment.enabled;
    final color = !enabled
        ? design.tertiaryLabel
        : isSelected
            ? theme.colorScheme.onSurface
            : design.secondaryLabel;
    void activate() {
      KazumiHaptics.play(KazumiHaptic.selection);
      onSelected!(segment.value);
    }

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: _label(
        context,
        segment,
        isSelected: isSelected,
        color: color,
      ),
    );
    // Compact segments keep their 32 pt visual pill while the semantic and
    // pointer target always spans Apple's 44 pt minimum.
    Widget visual = thumbDecoration == null
        ? content
        : ConstrainedBox(
            constraints: BoxConstraints(minHeight: visualHeight, minWidth: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: thumbDecoration,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: visualHeight,
                    minWidth: 44,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: content,
                  ),
                ),
              ),
            ),
          );

    final button = Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: FocusableActionDetector(
          enabled: enabled,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<Intent>(
              onInvoke: (_) {
                activate();
                return null;
              },
            ),
          },
          child: IosPressFeedback(
            onTap: enabled ? activate : null,
            includeSemantics: false,
            // Segmented controls lean on a fill highlight, not a big scale.
            pressedScale: 0.98,
            pressedFillColor: design.fill,
            pressedBorderRadius: BorderRadius.circular(_thumbRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: visual,
              ),
            ),
          ),
        ),
      ),
    );
    final tooltip = segment.tooltip;
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final enabled = onSelected != null;
    final selectedIndex = segments.indexWhere((s) => s.value == selected);
    final height = math.max(
      36.0,
      MediaQuery.textScalerOf(context).scale(13) + 20.0,
    );
    // Visual track height is `height` (≥ 36); the touch target is always at
    // least 44 pt tall and is centered on the track.
    final targetHeight = math.max(height, 44.0);
    final verticalInset = (targetHeight - height) / 2;
    final visualHeight = height - _gutter * 2;
    final track = design.tertiaryFill;
    final thumbColor = theme.brightness == Brightness.dark
        ? design.palette.systemGray2
        : design.palette.systemBackground;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final trackShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(10),
    );

    final thumbDecoration = ShapeDecoration(
      color: thumbColor,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(_thumbRadius),
      ),
      shadows: _thumbShadows(theme.brightness),
    );

    if (!expanded) {
      return Opacity(
        opacity: enabled ? 1 : 0.55,
        child: SizedBox(
          height: targetHeight,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: verticalInset,
                bottom: verticalInset,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(color: track, shape: trackShape),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _gutter),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (index, segment) in segments.indexed)
                      _slot(
                        context,
                        segment,
                        index,
                        visualHeight: visualHeight,
                        thumbDecoration: index == selectedIndex
                            ? thumbDecoration
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: SizedBox(
        height: targetHeight,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: verticalInset,
              bottom: verticalInset,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: track, shape: trackShape),
                  child: Padding(
                    padding: const EdgeInsets.all(_gutter),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final count = segments.length;
                        final slotWidth =
                            count == 0 ? 0.0 : constraints.maxWidth / count;
                        final hasSelection =
                            selectedIndex >= 0 && selectedIndex < count;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            if (hasSelection)
                              AnimatedPositioned(
                                duration: duration,
                                curve: Curves.easeOutCubic,
                                left: selectedIndex * slotWidth,
                                top: 0,
                                bottom: 0,
                                width: slotWidth,
                                child: DecoratedBox(decoration: thumbDecoration),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _gutter),
              child: Row(
                children: [
                  for (final (index, segment) in segments.indexed)
                    Expanded(
                      child: _slot(
                        context,
                        segment,
                        index,
                        visualHeight: visualHeight,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectedButton extends StatefulWidget {
  const _ConnectedButton({
    required this.segment,
    required this.expanded,
    required this.color,
    required this.selected,
    required this.leading,
    required this.trailing,
    required this.onPressed,
  });

  final ButtonSegment<Object?> segment;
  final bool expanded;
  final Color? color;
  final bool selected;
  final bool leading;
  final bool trailing;
  final VoidCallback? onPressed;

  @override
  State<_ConnectedButton> createState() => _ConnectedButtonState();
}

class _ConnectedButtonState extends State<_ConnectedButton> {
  final _states = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_handleStates);
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  void _handleStates() => runOutsideBuild(() {
        if (!mounted) return;
        final pressed = _states.value.contains(WidgetState.pressed);
        if (pressed != _pressed) setState(() => _pressed = pressed);
      });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final segment = widget.segment;
    final height = math.max(
      _height,
      MediaQuery.textScalerOf(context).scale(20) + 20,
    );
    final (background, foreground) = widget.selected
        ? (colors.primary, colors.onPrimary)
        : (widget.color ?? colors.surfaceContainer, colors.onSurfaceVariant);

    final button = SpringBuilder(
      value: _pressed
          ? _pressedInnerCorner
          : widget.selected
              ? height / 2
              : _innerCorner,
      spring: ExpressiveMotion.fastSpatial,
      builder: (context, corner, child) {
        final outer = Radius.circular(height / 2);
        final inner = Radius.circular(corner.clamp(0, height / 2));
        return TextButton(
          onPressed: widget.onPressed,
          statesController: _states,
          style: ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(48, height)),
            // A stretched segment centers its content and only needs an inset.
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(
                horizontal: widget.expanded
                    ? 8
                    : segment.label == null
                        ? 12
                        : 16,
              ),
            ),
            visualDensity: VisualDensity.standard,
            animationDuration: Duration.zero,
            iconSize: const WidgetStatePropertyAll(20),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? colors.onSurface.withValues(alpha: 0.1)
                  : background,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? colors.onSurface.withValues(alpha: 0.38)
                  : foreground,
            ),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.pressed) ||
                  states.contains(WidgetState.focused)) {
                return foreground.withValues(alpha: 0.1);
              }
              if (states.contains(WidgetState.hovered)) {
                return foreground.withValues(alpha: 0.08);
              }
              return null;
            }),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadiusDirectional.horizontal(
                  start: widget.leading ? outer : inner,
                  end: widget.trailing ? outer : inner,
                ),
              ),
            ),
          ),
          child: child!,
        );
      },
      child: Semantics(
        selected: widget.selected,
        inMutuallyExclusiveGroup: true,
        child: DefaultTextStyle.merge(
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (segment.icon != null) segment.icon!,
              if (segment.label != null) Flexible(child: segment.label!),
            ],
          ),
        ),
      ),
    );

    final tooltip = segment.tooltip;
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
