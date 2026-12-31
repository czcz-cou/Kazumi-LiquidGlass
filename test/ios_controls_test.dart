import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/dialog/dialog.dart';
import 'package:kazumi/bean/widget/apple_materials.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
  );

  Widget host(ThemeData theme, Widget child) => MaterialApp(
        theme: theme,
        home: Scaffold(body: Center(child: child)),
      );

  /// Opens [builder] through the real [KazumiDialog.show] route so the dialog
  /// receives the same tight, full-screen constraints as in the app.
  Future<void> openViaKazumiDialog(
    WidgetTester tester,
    WidgetBuilder builder, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme ?? appleLight,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => KazumiDialog.show<void>(
                context: context,
                builder: builder,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('KazumiAlertDialog inside a dialog route (C1 regression)', () {
    testWidgets('stays a compact card instead of filling the screen',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await openViaKazumiDialog(
        tester,
        (_) => KazumiAlertDialog(
          title: '删除追番记录',
          message: '此操作无法撤销。',
          actions: [
            KazumiAlertAction(label: '取消', onPressed: () {}),
            KazumiAlertAction(
              label: '删除',
              isDefault: true,
              isDestructive: true,
              onPressed: () {},
            ),
          ],
        ),
      );

      final card = find.byKey(KazumiAlertDialog.cardKey);
      expect(card, findsOneWidget);
      final size = tester.getSize(card);
      expect(size.width, lessThanOrEqualTo(320));
      expect(size.width, greaterThanOrEqualTo(250));
      // Centred horizontally and vertically inside the 390 x 844 viewport.
      final center = tester.getCenter(card);
      expect(center.dx, closeTo(195, 1.0));
      expect(center.dy, closeTo(422, 1.0));
      expect(size.height, lessThan(844 * 0.84 + 1));
    });

    testWidgets('rich body card is at most 320 pt wide', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await openViaKazumiDialog(
        tester,
        (_) => KazumiAlertDialog(
          title: '跳过片头',
          content: const TextField(
            decoration: InputDecoration(hintText: '秒数'),
          ),
          actions: [
            KazumiAlertAction(label: '取消', onPressed: () {}),
            KazumiAlertAction(label: '确定', isDefault: true, onPressed: () {}),
          ],
        ),
      );

      final size = tester.getSize(find.byKey(KazumiAlertDialog.cardKey));
      expect(size.width, lessThanOrEqualTo(320));
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('tapping the modal barrier outside the card dismisses it',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await openViaKazumiDialog(
        tester,
        (_) => KazumiAlertDialog(
          title: '提示',
          message: '点空白处应可关闭',
          actions: [KazumiAlertAction(label: '好', onPressed: () {})],
        ),
      );
      expect(find.byType(KazumiAlertDialog), findsOneWidget);

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(find.byType(KazumiAlertDialog), findsNothing);
    });

    testWidgets('lifts above the software keyboard inset', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await openViaKazumiDialog(
        tester,
        (_) => KazumiAlertDialog(
          title: '命名',
          content: const TextField(),
          actions: [KazumiAlertAction(label: '好', onPressed: () {})],
        ),
      );

      final card = find.byKey(KazumiAlertDialog.cardKey);
      final rect = tester.getRect(card);
      const keyboardTop = 844 - 300;
      expect(rect.bottom, lessThanOrEqualTo(keyboardTop));
      // The dialog still sits in the area above the keyboard.
      expect(rect.top, greaterThanOrEqualTo(0));
    });

    testWidgets('card clips to its rounded shape', (tester) async {
      await tester.pumpWidget(host(
        appleLight,
        const KazumiAlertDialog(
          title: '裁切',
          actions: [KazumiAlertAction(label: '好')],
        ),
      ));

      final surface = tester.widget<AppleMaterialSurface>(
        find.byKey(KazumiAlertDialog.cardKey),
      );
      expect(surface.borderRadius, BorderRadius.circular(28));
      expect(surface.superellipse, isTrue);
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(KazumiAlertDialog.cardKey),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.clipBehavior, Clip.antiAlias);
      expect(material.shape, isA<RoundedSuperellipseBorder>());
    });
  });

  group('KazumiAlertDialog on Apple platforms', () {
    testWidgets('renders an iOS alert card instead of a Material dialog',
        (tester) async {
      await tester.pumpWidget(host(
        appleLight,
        KazumiAlertDialog(
          title: '删除追番记录',
          message: '此操作无法撤销。',
          actions: [
            KazumiAlertAction(
              label: '取消',
              onPressed: () => Navigator.of(tester.element(find.byType(
                Scaffold,
              ))).maybePop(),
            ),
            KazumiAlertAction(
              label: '删除',
              isDefault: true,
              isDestructive: true,
              onPressed: () {},
            ),
          ],
        ),
      ));

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('删除追番记录'), findsOneWidget);
      expect(find.text('此操作无法撤销。'), findsOneWidget);
      // Title is semibold, message regular and secondary.
      final title = tester.widget<Text>(find.text('删除追番记录'));
      expect(title.style?.fontWeight, FontWeight.w600);
      expect(title.style?.fontSize, 17);
      final message = tester.widget<Text>(find.text('此操作无法撤销。'));
      expect(message.style?.fontSize, 13);

      // The destructive action is tinted with the system error colour.
      final cancel = tester.widget<Text>(find.text('取消'));
      final destructive = tester.widget<Text>(find.text('删除'));
      expect(destructive.style?.color, appleLight.colorScheme.error);
      expect(cancel.style?.color, appleLight.colorScheme.primary);
      expect(destructive.style?.fontWeight, FontWeight.w600);
      expect(cancel.style?.fontWeight, FontWeight.w400);
    });

    testWidgets('stacks three or more actions vertically and runs the action',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(host(
        appleLight,
        KazumiAlertDialog(
          title: '选择操作',
          actions: [
            KazumiAlertAction(label: '复制标题', onPressed: () => tapped = true),
            KazumiAlertAction(label: '保存封面', onPressed: () {}),
            KazumiAlertAction(label: '取消', isDefault: true, onPressed: () {}),
          ],
        ),
      ));

      final labels = ['复制标题', '保存封面', '取消'];
      final tops = [
        for (final label in labels) tester.getTopLeft(find.text(label)).dy,
      ];
      expect(tops[0] < tops[1] && tops[1] < tops[2], isTrue);

      await tester.tap(find.text('复制标题'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('keeps rich content and disabled actions usable',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(host(
        appleLight,
        KazumiAlertDialog(
          title: '命名',
          content: const TextField(decoration: InputDecoration(hintText: '名称')),
          actions: [
            KazumiAlertAction(label: '取消', onPressed: () {}),
            KazumiAlertAction(
              label: '确定',
              isDefault: true,
              enabled: false,
              onPressed: () => tapped = true,
            ),
          ],
        ),
      ));

      expect(find.byType(TextField), findsOneWidget);
      await tester.tap(find.text('确定'));
      await tester.pump();
      expect(tapped, isFalse);
      final disabled = tester.widget<Text>(find.text('确定'));
      expect(disabled.style?.color, KazumiDesignTokens.of(
        tester.element(find.text('确定')),
      ).tertiaryLabel);
    });
  });

  group('KazumiAlertDialog on Material platforms', () {
    testWidgets('keeps the Material AlertDialog with filled default action',
        (tester) async {
      var confirmed = false;
      await tester.pumpWidget(host(
        ThemeData(),
        KazumiAlertDialog(
          icon: Icons.delete_outline,
          title: '删除追番记录',
          message: '此操作无法撤销。',
          actions: [
            KazumiAlertAction(label: '取消', onPressed: () {}),
            KazumiAlertAction(
              label: '删除',
              isDefault: true,
              isDestructive: true,
              onPressed: () => confirmed = true,
            ),
          ],
        ),
      ));

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.widgetWithText(TextButton, '取消'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '删除'), findsOneWidget);

      await tester.tap(find.text('删除'));
      await tester.pump();
      expect(confirmed, isTrue);
    });
  });
}
