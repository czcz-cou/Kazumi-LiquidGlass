import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'package:kazumi/bean/widget/expressive_motion.dart';
import 'package:kazumi/utils/apple_design.dart';

// The wheel wraps by repeating the options over a list long enough that its
// ends are never reached.
const int _pageCount = 100000;

/// Material 3 Expressive scroll field, ported from Compose Material3: an
/// endlessly wrapping two-digit wheel that snaps the selection to the center.
class ScrollField extends StatefulWidget {
  const ScrollField({
    super.key,
    required this.itemCount,
    required this.semanticLabel,
    required this.onChanged,
  }) : assert(itemCount > 0);

  final int itemCount;
  final String semanticLabel;

  /// Called with the centered item while the wheel scrolls, not only once it
  /// settles.
  final ValueChanged<int> onChanged;

  static const double height = 120;
  static const double baseItemExtent = 52;

  /// Legacy clamp kept for non-Apple platforms so their appearance stays
  /// unchanged; Apple platforms follow Dynamic Type without clamping.
  static const double legacyMaxTextScaleFactor = 1.3;

  /// How far the wheel slot grows with Dynamic Type relative to the theme's
  /// display-large size. At the default text size this is always 1.0, so the
  /// wheel is unchanged; non-Apple platforms stay at the fixed 120 pt wheel.
  static double _scaleFactor(BuildContext context) {
    if (!usesAppleDesign(context)) return 1.0;
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = Theme.of(context).textTheme.displayLarge?.fontSize ?? 57;
    return math.max(1.0, scaler.scale(fontSize) / fontSize);
  }

  static double extentFor(BuildContext context) =>
      baseItemExtent * _scaleFactor(context);

  static double widthFor(BuildContext context) {
    if (!usesAppleDesign(context)) return 100.0;
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = Theme.of(context).textTheme.displayLarge?.fontSize ?? 57;
    return math.max(100.0, scaler.scale(fontSize) * 1.35);
  }

  /// Wheel height for the current text size: the same three-row window, with
  /// every row scaled so digits are never clipped.
  static double heightFor(BuildContext context) =>
      math.max(height, extentFor(context) * 2);

  @override
  State<ScrollField> createState() => _ScrollFieldState();
}

class _ScrollFieldState extends State<ScrollField> {
  late final ValueNotifier<int> _currentPage;
  late final ScrollController _controller;

  /// Destination of the running programmatic scroll, so repeated key presses
  /// accumulate instead of restarting from the page under the center.
  int? _scrollTarget;
  bool _showFocusRing = false;
  double _extent = ScrollField.baseItemExtent;

  @override
  void initState() {
    super.initState();
    const middle = _pageCount ~/ 2;
    _currentPage = ValueNotifier<int>(middle - middle % widget.itemCount);
    _controller = ScrollController(
      initialScrollOffset: _currentPage.value * _extent,
    )..addListener(_handleScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final extent = ScrollField.extentFor(context);
    if (extent == _extent) return;
    final page = _currentPage.value;
    _extent = extent;
    // Keep the same option centered after the slot height changes with the
    // user's text size.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.jumpTo(page * _extent);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _currentPage.dispose();
    super.dispose();
  }

  String _labelAt(int page) {
    return (page % widget.itemCount).toString().padLeft(2, '0');
  }

  void _handleScroll() {
    final page = (_controller.offset / _extent).round();
    if (page == _currentPage.value) return;
    _currentPage.value = page;
    widget.onChanged(page % widget.itemCount);
  }

  void _scrollToPage(int page) {
    final offset = page * _extent;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(offset);
      return;
    }
    _scrollTarget = page;
    _controller
        .animateTo(
          offset,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (_scrollTarget == page) _scrollTarget = null;
        });
  }

  void _step(int delta) {
    _scrollToPage((_scrollTarget ?? _currentPage.value) + delta);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scrollBehavior = ScrollConfiguration.of(context);
    final height = ScrollField.heightFor(context);
    final width = ScrollField.widthFor(context);

    final wheel = ScrollConfiguration(
      behavior: scrollBehavior.copyWith(
        scrollbars: false,
        overscroll: false,
        dragDevices: {...scrollBehavior.dragDevices, PointerDeviceKind.mouse},
      ),
      child: ListView.builder(
        controller: _controller,
        physics: _ScrollFieldPhysics(extent: _extent),
        padding: EdgeInsets.symmetric(vertical: (height - _extent) / 2),
        itemExtent: _extent,
        itemCount: _pageCount,
        itemBuilder: (context, page) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _scrollToPage(page),
            child: ValueListenableBuilder<int>(
              valueListenable: _currentPage,
              builder: (context, currentPage, _) {
                return _ScrollFieldItem(
                  label: _labelAt(page),
                  selected: currentPage == page,
                );
              },
            ),
          );
        },
      ),
    );

    return SizedBox(
      width: width,
      height: height,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(1),
        },
        child: FocusableActionDetector(
          onShowFocusHighlight: (value) {
            setState(() => _showFocusRing = value);
          },
          child: ValueListenableBuilder<int>(
            valueListenable: _currentPage,
            builder: (context, currentPage, child) {
              return Semantics(
                container: true,
                label: widget.semanticLabel,
                value: _labelAt(currentPage),
                increasedValue: _labelAt(currentPage + 1),
                decreasedValue: _labelAt(currentPage - 1),
                onIncrease: () => _step(1),
                onDecrease: () => _step(-1),
                child: child,
              );
            },
            child: ExcludeSemantics(
              child: Material(
                color: colors.surfaceContainerLowest,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: _showFocusRing
                      ? BorderSide(color: colors.secondary, width: 3)
                      : BorderSide.none,
                ),
                child: usesAppleDesign(context)
                    ? wheel
                    : MediaQuery.withClampedTextScaling(
                        maxScaleFactor: ScrollField.legacyMaxTextScaleFactor,
                        child: wheel,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScrollFieldItem extends StatelessWidget {
  const _ScrollFieldItem({required this.label, required this.selected});

  // displayMedium (45) unselected, displayLargeEmphasized (57) selected.
  static const double _unselectedScale = 45 / 57;

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // The size change is a paint-time scale and the weight switches discretely:
    // interpolating either one in the text style would re-shape the glyphs on
    // every frame.
    final style = theme.textTheme.displayLarge!.copyWith(
      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
      letterSpacing: 0,
    );

    // The display line is taller than the slot and overflows it evenly.
    return OverflowBox(
      maxHeight: double.infinity,
      child: SpringBuilder(
        value: selected ? 1 : 0,
        spring: ExpressiveMotion.fastSpatial,
        builder: (context, selection, _) {
          final t = selection.clamp(0.0, 1.0);
          return Transform.scale(
            scale: _unselectedScale + (1 - _unselectedScale) * t,
            child: Text(
              label,
              softWrap: false,
              textAlign: TextAlign.center,
              style: style.copyWith(
                color: Color.lerp(colors.outline, colors.onSurface, t),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Lets a fling keep its momentum and lands it exactly on an item.
class _ScrollFieldPhysics extends ScrollPhysics {
  const _ScrollFieldPhysics({required this.extent, super.parent});

  final double extent;

  // Critically damped, as stiff as the Compose pager snap.
  static final SpringDescription _snapSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 1);

  @override
  _ScrollFieldPhysics applyTo(ScrollPhysics? ancestor) {
    return _ScrollFieldPhysics(extent: extent, parent: buildParent(ancestor));
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    double snap(double pixels) => (pixels / extent).round() * extent;

    final natural = super.createBallisticSimulation(position, velocity);
    final target = snap(natural?.x(double.infinity) ?? position.pixels);
    final tolerance = toleranceFor(position);
    if (target != snap(position.pixels)) {
      return FrictionSimulation.through(
        position.pixels,
        target,
        velocity,
        tolerance.velocity * velocity.sign,
      );
    }
    // Exact rather than within tolerance: the friction simulation stops a
    // fraction of a pixel short, and the spring finishes the landing.
    if (velocity.abs() < tolerance.velocity && target == position.pixels) {
      return null;
    }
    return ScrollSpringSimulation(
      _snapSpring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
