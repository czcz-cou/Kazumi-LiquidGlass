import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/utils/apple_design.dart';

// 视频卡片 - 垂直布局
class BangumiCardV extends StatelessWidget {
  const BangumiCardV({super.key, required this.bangumiItem});

  final BangumiItem bangumiItem;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 0.65,
          child: LayoutBuilder(
            builder: (context, constraints) => Hero(
              transitionOnUserGestures: true,
              flightShuttleBuilder: NetworkImgLayer.heroFlightShuttleBuilder,
              tag: bangumiItem.id,
              child: NetworkImgLayer(
                src: bangumiItem.images['large'] ?? '',
                width: constraints.maxWidth,
                height: constraints.maxHeight,
              ),
            ),
          ),
        ),
        BangumiContent(bangumiItem: bangumiItem),
      ],
    );
    void onTap() => context.pushNamed('/info/', arguments: bangumiItem);
    final card = Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(onTap: onTap, child: content),
    );
    // iOS/macOS disable the Material ink splash, so give cards a spring-loaded
    // press-down scale instead of leaving taps without feedback. The scale
    // wraps the whole Card (background included) so shrinking never reveals
    // an inner white frame. The feedback uses an implicit animation instead of
    // a per-card AnimationController, so an infinite grid does not register
    // one Ticker per cover.
    if (!usesAppleDesign(context)) return card;
    return _CardPressFeedback(onTap: onTap, child: card);
  }
}

class _CardPressFeedback extends StatefulWidget {
  const _CardPressFeedback({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_CardPressFeedback> createState() => _CardPressFeedbackState();
}

class _CardPressFeedbackState extends State<_CardPressFeedback> {
  bool _pressed = false;
  int? _pointer;
  Offset? _downPosition;

  void _setPressed(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  void _resetPointer() {
    _pointer = null;
    _downPosition = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      onTap: widget.onTap,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (_pointer != null) return;
          _pointer = event.pointer;
          _downPosition = event.position;
          _setPressed(true);
        },
        onPointerMove: (event) {
          if (event.pointer != _pointer) return;
          final down = _downPosition;
          if (down != null &&
              (event.position - down).distance > kTouchSlop) {
            // The gesture became a scroll: drop the pressed look.
            _resetPointer();
          }
        },
        onPointerUp: (event) {
          if (event.pointer == _pointer) _resetPointer();
        },
        onPointerCancel: (event) {
          if (event.pointer == _pointer) _resetPointer();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class BangumiContent extends StatelessWidget {
  const BangumiContent({super.key, required this.bangumiItem});

  final BangumiItem bangumiItem;

  @override
  Widget build(BuildContext context) {
    final ts = MediaQuery.textScalerOf(context);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(5, 3, 5, 1),
        child: LayoutBuilder(builder: (context, constraints) {
          final style = DefaultTextStyle.of(context).style.copyWith(
            fontWeight: FontWeight.w500,
            letterSpacing: 0.3,
          );
          final apple = usesAppleDesign(context);
          final textScaler = apple ? ts : ts.clamp(maxScaleFactor: 1.1);
          final painter = TextPainter(
            text: TextSpan(text: bangumiItem.nameCn, style: style),
            textDirection: Directionality.of(context),
            textScaler: textScaler,
          );
          final lines = (constraints.maxHeight / painter.preferredLineHeight)
              .floor()
              .clamp(1, apple ? 4 : 3);
          painter.dispose();
          return Text(
            bangumiItem.nameCn,
            textAlign: TextAlign.start,
            style: style,
            textScaler: textScaler,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
          );
        }),
      ),
    );
  }
}
