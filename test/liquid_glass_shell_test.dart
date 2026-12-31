import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );

  // Regression: the Liquid Glass shell used to snapshot the shell-level
  // MediaQuery and re-inject it into the body. With the keyboard open, that
  // handed the keyboard inset to nested page Scaffolds a second time, so
  // their body collapsed to zero height (blank page, clipped search field).
  testWidgets('Liquid Glass shell body keeps page height while keyboard is up',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    tester.view.viewInsets = const FakeViewPadding(bottom: 400 * 3);
    addTearDown(tester.view.reset);

    const bodyKey = ValueKey('page-body');
    await tester.pumpWidget(MaterialApp(
      theme: appleLight,
      home: Scaffold(
        extendBody: true,
        body: LiquidGlassTabBarInset(
          bottomInset: 90,
          child: Scaffold(
            appBar: AppBar(toolbarHeight: 72, title: const Text('追番')),
            body: const SizedBox.expand(key: bodyKey),
          ),
        ),
        bottomNavigationBar: const SizedBox(height: 90),
      ),
    ));

    expect(tester.takeException(), isNull);
    final body = tester.getRect(find.byKey(bodyKey));
    // 874 - 62 (status) - 72 (toolbar) - 400 (keyboard) = 340
    expect(body.height, 340);

    final context = tester.element(find.byKey(bodyKey));
    expect(MediaQuery.paddingOf(context).bottom, 90);
    expect(MediaQuery.viewInsetsOf(context).bottom, 0);
  });
}
