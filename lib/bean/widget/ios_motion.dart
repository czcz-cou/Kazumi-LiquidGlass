import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Response time (seconds) and damping ratio of the critically damped spring
/// that returns a pressed surface to rest when the finger lifts.
const double _pressReleaseResponse = 0.3;
const double _pressReleaseDamping = 1.0;

/// Critically damped release spring for [IosPressFeedback]. Built with the
/// designer-facing response/damping parameters from *Designing Fluid
/// Interfaces* (WWDC 2018): omega = 2*pi / response.
final SpringDescription _pressReleaseSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: math.pow(2 * math.pi / _pressReleaseResponse, 2).toDouble(),
  ratio: _pressReleaseDamping,
);

/// Press-down feedback for surfaces whose Material ink splash is disabled on
/// iOS (`splashFactory: NoSplash` in the app theme).
///
/// Apple's rule: feedback lands on touch-down, not on release — the surface
/// dips to 97% while the finger is down, then springs back with velocity
/// handoff when the finger lifts or the tap is cancelled (e.g. by a scroll).
class IosPressFeedback extends StatefulWidget {
  const IosPressFeedback({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
    this.behavior = HitTestBehavior.opaque,
    this.semanticLabel,
    this.pressedFillColor,
    this.pressedBorderRadius,
    this.includeSemantics = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final HitTestBehavior behavior;

  /// Optional accessibility label. When set, this widget owns the button
  /// semantics; callers should not wrap it in a second `Semantics(button: true)`.
  final String? semanticLabel;

  /// Optional touch-down highlight fill (iOS uses fill/value changes for tab
  /// bars and segmented controls instead of a large scale animation).
  final Color? pressedFillColor;

  /// Corner radius used when [pressedFillColor] is painted.
  final BorderRadius? pressedBorderRadius;

  /// Whether to add the default button semantics wrapper. Set to false when
  /// the caller already supplies richer semantics (e.g. selected tabs).
  final bool includeSemantics;

  @override
  State<IosPressFeedback> createState() => _IosPressFeedbackState();
}

class _IosPressFeedbackState extends State<IosPressFeedback>
    with SingleTickerProviderStateMixin {
  static const _pressDuration = Duration(milliseconds: 100);

  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1.0,
  );

  // Cached in didChangeDependencies so gesture callbacks fired while the
  // widget is being torn down never look up an ancestor on a deactivated
  // element.
  bool _disableAnimations = false;
  int? _pointer;
  bool _pressed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant IosPressFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A press that is in flight while the button becomes disabled must not
    // leave the surface stuck at the pressed scale once the finger lifts.
    if (widget.onTap == null && _pointer != null) {
      _pointer = null;
      _setPressed(false);
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    _pressed = pressed;
    // Only rebuild the widget tree when a pressed fill color actually depends
    // on `_pressed`; scale-only buttons (such as LiquidGlassCapsuleButton)
    // already animate through `_scale` without needing a frame-0 setState.
    if (widget.pressedFillColor != null && mounted) setState(() {});
    if (_disableAnimations) {
      _scale.value = pressed ? widget.pressedScale : 1.0;
      return;
    }
    if (pressed) {
      _scale.animateTo(
        widget.pressedScale,
        duration: _pressDuration,
        curve: Curves.easeOut,
      );
      return;
    }
    _scale.animateWith(
      SpringSimulation(
        _pressReleaseSpring,
        _scale.value,
        1.0,
        _scale.velocity,
        snapToEnd: true,
      ),
    );
  }

  bool _isInside(Offset globalPosition) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final local = box.globalToLocal(globalPosition);
    return local.dx >= 0 &&
        local.dy >= 0 &&
        local.dx <= box.size.width &&
        local.dy <= box.size.height;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.onTap == null || _pointer != null) return;
    _pointer = event.pointer;
    _setPressed(true);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    // iOS controls cancel the pressed look when the finger drags outside and
    // restore it if the finger drags back in before lifting.
    _setPressed(_isInside(event.position));
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer == _pointer) _resetPointer();
  }

  void _resetPointer() {
    _pointer = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.semanticLabel;
    final body = Listener(
      behavior: widget.behavior,
      onPointerDown: widget.onTap == null ? null : _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerEnd,
      onPointerCancel: _handlePointerEnd,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _scale,
          child: widget.child,
          builder: (context, child) {
            var content = child!;
            if (widget.pressedFillColor != null) {
              content = DecoratedBox(
                decoration: BoxDecoration(
                  color: _pressed
                      ? widget.pressedFillColor
                      : widget.pressedFillColor!.withValues(alpha: 0),
                  borderRadius: widget.pressedBorderRadius,
                ),
                child: content,
              );
            }
            return Transform.scale(scale: _scale.value, child: content);
          },
        ),
      ),
    );
    if (!widget.includeSemantics) return body;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: label,
      // `excludeSemantics` drops the inner GestureDetector's semantics, so the
      // node must carry the tap action itself or VoiceOver cannot activate it.
      onTap: label != null ? widget.onTap : null,
      excludeSemantics: label != null,
      child: body,
    );
  }
}
