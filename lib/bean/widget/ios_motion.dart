import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Apple-style spring described with the two designer-facing parameters from
/// *Designing Fluid Interfaces* (WWDC 2018):
///
/// * [damping] — damping ratio. `1.0` is critically damped (no overshoot);
///   values below `1.0` overshoot and oscillate. Bounce belongs only to
///   gestures that carried momentum.
/// * [response] — how quickly the value reaches its target, in seconds. It is
///   not a duration: the settle time emerges from the parameters.
class IosSpring {
  const IosSpring({required this.damping, required this.response});

  final double damping;
  final double response;

  /// Critically damped move / reposition spring (`1.0 / 0.4`).
  static const move = IosSpring(damping: 1.0, response: 0.4);

  /// Rotation spring (`0.8 / 0.4`).
  static const rotate = IosSpring(damping: 0.8, response: 0.4);

  /// Drawer / sheet spring (`0.8 / 0.3`).
  static const sheet = IosSpring(damping: 0.8, response: 0.3);

  /// Critically damped spring (`1.0 / 0.3`) for small controls.
  static const snappy = IosSpring(damping: 1.0, response: 0.3);

  /// Angular frequency of a unit-mass spring: ω = 2π / response.
  double get _omega => 2 * math.pi / response;

  /// [SpringDescription] for [SpringSimulation] and
  /// `AnimationController.animateWith`. A simulation retargets from the
  /// current value and velocity, which keeps motion interruptible.
  SpringDescription get description => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: _omega * _omega,
    ratio: damping,
  );

  /// Samples this spring from 0 to 1 with zero initial velocity, for implicit
  /// animations ([AnimatedScale], [AnimatedSlide], ...) that only accept a
  /// [Curve].
  Curve get curve => _IosSpringCurve(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is IosSpring &&
          other.damping == damping &&
          other.response == response;

  @override
  int get hashCode => Object.hash(damping, response);

  @override
  String toString() => 'IosSpring(damping: $damping, response: $response)';
}

class _IosSpringCurve extends Curve {
  _IosSpringCurve(this.spring);

  final IosSpring spring;

  late final SpringSimulation _simulation = SpringSimulation(
    spring.description,
    0.0,
    1.0,
    0.0,
    snapToEnd: false,
    tolerance: const Tolerance(distance: 1e-3, velocity: 1e-3),
  );

  /// Time (in seconds) the spring needs to settle from 0 to 1.
  ///
  /// [Curve.transform] hands us a normalised `t ∈ [0, 1]`, not seconds, so the
  /// normalised value has to be scaled onto the spring's real settle time.
  /// Feeding `t` straight into `SpringSimulation.x` made every implicit
  /// animation finish after 1 second of simulation — and jump to the end when
  /// the spring had not settled yet.
  late final double _duration = _computeSettleTime();

  double _computeSettleTime() {
    var time = 0.0;
    const step = 1 / 240;
    while (time < 10.0 && !_simulation.isDone(time)) {
      time += step;
    }
    return time;
  }

  @override
  double transformInternal(double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return _simulation.x(t * _duration);
  }
}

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
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final HitTestBehavior behavior;

  /// Optional accessibility label. When set, this widget owns the button
  /// semantics; callers should not wrap it in a second `Semantics(button: true)`.
  final String? semanticLabel;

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
  Offset? _downPosition;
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
      _downPosition = null;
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
        IosSpring.snappy.description,
        _scale.value,
        1.0,
        _scale.velocity,
        snapToEnd: true,
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.onTap == null || _pointer != null) return;
    _pointer = event.pointer;
    _downPosition = event.position;
    _setPressed(true);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _downPosition == null) return;
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _resetPointer();
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer == _pointer) _resetPointer();
  }

  void _resetPointer() {
    _pointer = null;
    _downPosition = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.semanticLabel;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: label,
      // `excludeSemantics` drops the inner GestureDetector's semantics, so the
      // node must carry the tap action itself or VoiceOver cannot activate it.
      onTap: label != null ? widget.onTap : null,
      excludeSemantics: label != null,
      child: Listener(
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
            builder: (context, child) =>
                Transform.scale(scale: _scale.value, child: child),
          ),
        ),
      ),
    );
  }
}
