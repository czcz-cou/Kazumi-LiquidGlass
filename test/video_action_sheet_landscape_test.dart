import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/utils/apple_design.dart';

const List<String> _speedLabels = [
  '0.25x',
  '0.5x',
  '0.75x',
  '1.0x',
  '1.25x',
  '1.5x',
  '1.75x',
  '2.0x',
  '2.25x',
  '2.5x',
  '2.75x',
  '3.0x',
];

List<VideoActionSheetAction> _speedActions({void Function(String)? onTap}) => [
  for (final label in _speedLabels)
    VideoActionSheetAction(
      label: label,
      isDefault: label == '1.0x',
      onPressed: () => onTap?.call(label),
    ),
];

Future<void> _pumpHost(
  WidgetTester tester, {
  required Size size,
  required List<VideoActionSheetAction> actions,
  String? title,
  String? message,
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final theme = KazumiAppleTheme.build(brightness: brightness);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: padding,
          viewPadding: padding,
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showVideoActionSheet<void>(
                context: context,
                title: title,
                message: message,
                actions: actions,
              ),
              child: const Text('打开操作表'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSheet(
  WidgetTester tester, {
  required Size size,
  required List<VideoActionSheetAction> actions,
  String? title,
  String? message,
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) async {
  await _pumpHost(
    tester,
    size: size,
    actions: actions,
    title: title,
    message: message,
    padding: padding,
    textScale: textScale,
    brightness: brightness,
    disableAnimations: disableAnimations,
  );
  await tester.tap(find.text('打开操作表'));
  await tester.pumpAndSettle();
}

Element _cardElementFor(WidgetTester tester, String text) {
  Element? found;
  tester.element(find.text(text)).visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Material && widget.shape is RoundedSuperellipseBorder) {
      found = element;
      return false;
    }
    return true;
  });
  final result = found;
  if (result == null) {
    throw StateError('No action-sheet card found for "$text"');
  }
  return result;
}

Rect _cardRectFor(WidgetTester tester, String text) {
  final renderObject = _cardElementFor(tester, text).renderObject! as RenderBox;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  final bottomRight = renderObject.localToGlobal(
    renderObject.size.bottomRight(Offset.zero),
  );
  return Rect.fromPoints(topLeft, bottomRight);
}

List<double> _panelShadowAlphas(WidgetTester tester) {
  final alphas = <double>[];
  for (final element in find.byType(DecoratedBox).evaluate()) {
    final widget = element.widget;
    if (widget is! DecoratedBox) continue;
    final decoration = widget.decoration;
    if (decoration is ShapeDecoration &&
        decoration.shape is RoundedSuperellipseBorder &&
        decoration.shadows != null) {
      alphas.addAll(decoration.shadows!.map((shadow) => shadow.color.a));
    }
  }
  return alphas;
}

Future<void> _scrollUntilVisible(WidgetTester tester, String label) async {
  final scrollable = find.byType(SingleChildScrollView);
  for (var i = 0; i < 24; i++) {
    final textRect = tester.getRect(find.text(label));
    final cardRect = _cardRectFor(tester, label);
    if (textRect.top >= cardRect.top - 0.5 &&
        textRect.bottom <= cardRect.bottom + 0.5) {
      return;
    }
    await tester.drag(scrollable, const Offset(0, -220));
    await tester.pumpAndSettle();
  }
  throw StateError('Could not scroll "$label" into view');
}

void main() {
  testWidgets(
    'iPhone landscape shows a centered 340 pt panel with Cancel fully visible',
    (tester) async {
      await _openSheet(
        tester,
        size: const Size(956, 440),
        padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
        title: '倍速',
        actions: _speedActions(),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);

      final groupRect = _cardRectFor(tester, '0.25x');
      final cancelRect = _cardRectFor(tester, '取消');

      expect(groupRect.width, closeTo(340, 0.5));
      expect(groupRect.width, lessThan(360));
      expect(groupRect.width, lessThan(956 - 100));
      expect(cancelRect.width, closeTo(340, 0.5));
      expect(groupRect.center.dx, closeTo(478, 1.0));

      // Respects the landscape safe area: 21 pt bottom inset + 12 pt margin.
      expect(groupRect.top, greaterThanOrEqualTo(12 - 0.5));
      expect(cancelRect.bottom, closeTo(440 - 21 - 12, 0.5));
      expect(cancelRect.bottom, lessThanOrEqualTo(440));
      expect(cancelRect.height, greaterThanOrEqualTo(52));

      final totalHeight = cancelRect.bottom - groupRect.top;
      expect(totalHeight, lessThanOrEqualTo(440 - 21 - 24 + 0.5));
      expect(
        (groupRect.top + cancelRect.bottom) / 2,
        closeTo((440 - 21) / 2, 1.0),
      );
      expect(cancelRect.top - groupRect.bottom, greaterThanOrEqualTo(12 - 0.5));

      final material = tester
          .element(find.text('0.25x'))
          .findAncestorWidgetOfExactType<Material>()!;
      final design = KazumiDesignTokens.of(tester.element(find.text('0.25x')));
      expect(material.color, design.palette.secondarySystemGroupedBackground);
      expect(material.color!.a, 1.0);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    },
  );

  testWidgets('compact panel height wraps short menus and stays centered', (
    tester,
  ) async {
    await _openSheet(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      actions: _speedActions().take(4).toList(),
    );

    final groupRect = _cardRectFor(tester, '0.25x');
    final cancelRect = _cardRectFor(tester, '取消');
    final totalHeight = cancelRect.bottom - groupRect.top;
    expect(totalHeight, lessThan(440 - 21 - 24 - 20));
    expect(
      (groupRect.top + cancelRect.bottom) / 2,
      closeTo((440 - 21) / 2, 1.0),
    );
    expect(cancelRect.bottom, lessThan(440 - 21 - 12 + 0.5));
  });

  testWidgets('tall landscape menu scrolls inside the card while Cancel stays pinned', (
    tester,
  ) async {
    String? tapped;
    await _openSheet(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      title: '倍速',
      actions: _speedActions(onTap: (label) => tapped = label),
    );
    final cancelBefore = _cardRectFor(tester, '取消');

    await _scrollUntilVisible(tester, '3.0x');
    expect(tester.takeException(), isNull);
    final lastRect = tester.getRect(find.text('3.0x'));
    final groupRect = _cardRectFor(tester, '3.0x');
    expect(lastRect.top, greaterThanOrEqualTo(groupRect.top - 0.5));
    expect(lastRect.bottom, lessThanOrEqualTo(groupRect.bottom + 0.5));
    expect(_cardRectFor(tester, '取消'), cancelBefore);

    await tester.tap(find.text('3.0x'));
    await tester.pumpAndSettle();
    expect(tapped, '3.0x');
  });

  testWidgets('landscape enters with fade and slight scale, not a bottom slide', (
    tester,
  ) async {
    await _pumpHost(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      title: '倍速',
      actions: _speedActions(),
    );
    await tester.tap(find.text('打开操作表'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final activeScales = tester
        .widgetList<ScaleTransition>(find.byType(ScaleTransition))
        .where((transition) {
          final value = transition.scale.value;
          return value > 0.9 && value < 1.0;
        })
        .toList();
    final activeFades = tester
        .widgetList<FadeTransition>(find.byType(FadeTransition))
        .where((transition) {
          final value = transition.opacity.value;
          return value > 0 && value < 1;
        })
        .toList();
    expect(activeScales, isNotEmpty);
    expect(activeFades, isNotEmpty);

    final midGroup = _cardRectFor(tester, '0.25x');
    expect(midGroup.center.dx, closeTo(478, 1.0));
    expect(midGroup.width, lessThan(340));
    expect(midGroup.width, greaterThan(300));

    await tester.pumpAndSettle();
    expect(_cardRectFor(tester, '0.25x').width, closeTo(340, 0.5));
  });

  testWidgets('iPhone portrait keeps the original bottom layout', (
    tester,
  ) async {
    await _openSheet(
      tester,
      size: const Size(402, 874),
      padding: const EdgeInsets.only(top: 59, bottom: 34),
      title: '倍速',
      actions: _speedActions().take(4).toList(),
    );

    final groupRect = _cardRectFor(tester, '0.25x');
    final cancelRect = _cardRectFor(tester, '取消');
    expect(groupRect.width, closeTo(402 - 16, 0.5));
    expect(groupRect.left, closeTo(8, 0.5));
    expect(cancelRect.left, closeTo(8, 0.5));
    expect(cancelRect.right, closeTo(402 - 8, 0.5));
    expect(cancelRect.bottom, closeTo(874 - 34 - 8, 0.5));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('iPad landscape keeps the original full-width bottom sheet', (
    tester,
  ) async {
    await _openSheet(
      tester,
      size: const Size(1366, 1024),
      padding: const EdgeInsets.only(bottom: 20),
      actions: _speedActions().take(4).toList(),
    );

    final groupRect = _cardRectFor(tester, '0.25x');
    final cancelRect = _cardRectFor(tester, '取消');
    expect(groupRect.width, closeTo(1366 - 16, 0.5));
    expect(groupRect.left, closeTo(8, 0.5));
    expect(cancelRect.bottom, closeTo(1024 - 20 - 8, 0.5));
  });

  testWidgets('landscape compact panel handles large Dynamic Type without overflow', (
    tester,
  ) async {
    await _openSheet(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      title: '倍速',
      actions: _speedActions(),
      textScale: 3.0,
    );
    expect(tester.takeException(), isNull);

    final groupRect = _cardRectFor(tester, '0.25x');
    final cancelRect = _cardRectFor(tester, '取消');
    expect(groupRect.width, closeTo(340, 0.5));
    expect(groupRect.top, greaterThanOrEqualTo(12 - 0.5));
    expect(cancelRect.bottom, lessThanOrEqualTo(440 - 21 - 12 + 0.5));
    final cancelTextRect = tester.getRect(find.text('取消'));
    expect(cancelTextRect.top, greaterThanOrEqualTo(cancelRect.top - 0.5));
    expect(cancelTextRect.bottom, lessThanOrEqualTo(cancelRect.bottom + 0.5));

    await _scrollUntilVisible(tester, '3.0x');
    expect(tester.takeException(), isNull);
    final lastRect = tester.getRect(find.text('3.0x'));
    final scrolledGroupRect = _cardRectFor(tester, '3.0x');
    expect(lastRect.top, greaterThanOrEqualTo(scrolledGroupRect.top - 0.5));
    expect(lastRect.bottom, lessThanOrEqualTo(scrolledGroupRect.bottom + 0.5));
    expect(_cardRectFor(tester, '取消'), cancelRect);
  });

  testWidgets('compact panel shadow is softer in dark mode', (tester) async {
    await _openSheet(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      actions: _speedActions().take(4).toList(),
    );
    final lightAlphas = _panelShadowAlphas(tester);
    expect(lightAlphas, isNotEmpty);
    expect(
      lightAlphas.every((alpha) => (alpha - 0.22).abs() < 0.001),
      isTrue,
    );

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await _openSheet(
      tester,
      size: const Size(956, 440),
      padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      actions: _speedActions().take(4).toList(),
      brightness: Brightness.dark,
    );
    final darkAlphas = _panelShadowAlphas(tester);
    expect(darkAlphas, isNotEmpty);
    expect(
      darkAlphas.every((alpha) => alpha < 0.22 && alpha > 0),
      isTrue,
    );
    expect(darkAlphas.first, closeTo(0.12, 0.001));
  });
}
