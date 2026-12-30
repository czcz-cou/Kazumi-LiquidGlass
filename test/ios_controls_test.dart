import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );

  Widget host(ThemeData theme, Widget child) => MaterialApp(
        theme: theme,
        home: Scaffold(body: Center(child: child)),
      );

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

      // Two actions sit side by side inside one row.
      final cancel = tester.widget<Text>(find.text('取消'));
      final destructive = tester.widget<Text>(find.text('删除'));
      expect(destructive.style?.color, appleLight.colorScheme.error);
      expect(cancel.style?.color, appleLight.colorScheme.primary);
      expect(destructive.style?.fontWeight, FontWeight.w600);
      expect(cancel.style?.fontWeight, FontWeight.w400);
      expect(
        find.ancestor(of: find.text('删除'), matching: find.byType(Row)),
        findsWidgets,
      );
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
