import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/modules/bangumi/sync_priority.dart';
import 'package:kazumi/modules/collect/collect_sync_plan.dart';
import 'package:kazumi/pages/collect/collect_sync_dialog.dart';
import 'package:kazumi/pages/settings/sync/sync_settings_widgets.dart';
import 'package:kazumi/pages/video/episode_range_strip.dart';
import 'package:kazumi/utils/apple_design.dart';

/// Reads a source file with comments stripped, so documentation that mentions
/// old APIs does not trip the layout assertions.
String _stripped(String path) => File(path)
    .readAsStringSync()
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//.*'), '');

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );

  group('R6 — skip-rules dialog', () {
    testWidgets('Material dialog honours width constraint and autofocus',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(),
        home: Scaffold(
          body: KazumiAlertDialog(
            constraints: const BoxConstraints(maxWidth: 560),
            actions: [
              KazumiAlertAction(label: '仍然继续', onPressed: () {}),
              KazumiAlertAction(
                label: '返回添加',
                isDefault: true,
                autofocus: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ));

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.constraints?.maxWidth, 560);
      final filled = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '返回添加'),
      );
      expect(filled.autofocus, isTrue);
    });

    test('source keeps the Material-only 560 pt width and autofocus action', () {
      final source = _stripped('lib/pages/onboarding/onboarding_page.dart');
      expect(
        RegExp(
          r'usesAppleDesign\(context\)\s*\?\s*null\s*:\s*const BoxConstraints\(maxWidth: 560\)',
        ).hasMatch(source),
        isTrue,
      );
      expect(source.contains('autofocus: true'), isTrue);
    });
  });

  group('R6 — captcha verification frame', () {
    test('Material branch keeps the bespoke left-aligned header', () {
      final source = _stripped('lib/pages/info/source_captcha_flow.dart');
      expect(source.contains('AlertDialog('), isTrue);
      expect(source.contains('Icons.verified_user_outlined'), isTrue);
      expect(source.contains('headlineSmall'), isTrue);
      expect(source.contains('kazumiMaterialAlertActions'), isTrue);
    });
  });

  group('R6 — CollectSyncDialog', () {
    Future<bool> onSync(
      CollectSyncStep step, {
      required ValueChanged<String> onError,
      required void Function(String message, int current, int total) onProgress,
    }) async =>
        true;

    Widget build(ThemeData theme) => MaterialApp(
          theme: theme,
          home: Scaffold(
            body: CollectSyncDialog(
              plan: const CollectSyncPlan(
                webDavEnabled: true,
                webDavCollectiblesEnabled: true,
                bangumiEnabled: true,
              ),
              priority: BangumiSyncPriority.localFirst,
              onSync: onSync,
            ),
          ),
        );

    testWidgets('Material keeps the bespoke AlertDialog with badge header',
        (tester) async {
      await tester.pumpWidget(build(ThemeData()));

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byKey(KazumiAlertDialog.cardKey), findsNothing);

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      final theme = Theme.of(tester.element(find.byType(AlertDialog)));
      expect(dialog.backgroundColor, theme.colorScheme.surfaceContainerHigh);

      final title = tester.widget<Text>(find.text('同步收藏'));
      expect(title.style, theme.textTheme.headlineSmall);

      // The step rows are still rendered inside the bespoke body.
      expect(find.text('WebDAV 收藏'), findsOneWidget);
      expect(find.text('Bangumi 状态'), findsOneWidget);
    });

    testWidgets('Apple renders the unified KazumiAlertDialog card',
        (tester) async {
      await tester.pumpWidget(build(appleLight));

      expect(find.byKey(KazumiAlertDialog.cardKey), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('New-2 — SettingsTile radio semantics', () {
    testWidgets('Apple exposes checked/group semantics without selected flag',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(MaterialApp(
          theme: appleLight,
          home: Scaffold(
            body: RadioGroup<int>(
              groupValue: 1,
              onChanged: (_) {},
              child: Column(
                children: [
                  SettingsTile.radioTile(
                      title: const Text('选项一'), radioValue: 1),
                  SettingsTile.radioTile(
                      title: const Text('选项二'), radioValue: 2),
                ],
              ),
            ),
          ),
        ));

        final selected =
            tester.getSemantics(find.byType(SettingsTile<int>).first);
        expect(
          selected,
          isSemantics(
            isChecked: true,
            isInMutuallyExclusiveGroup: true,
            isSelected: false,
          ),
        );
        // Apple drops the Material radio widget.
        expect(find.byType(Radio<int>), findsNothing);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('Material keeps the internal Radio and tappable selection',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        int? changed;
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(),
          home: Scaffold(
            body: RadioGroup<int>(
              groupValue: 1,
              onChanged: (value) => changed = value,
              child: Column(
                children: [
                  SettingsTile.radioTile(
                      title: const Text('选项一'), radioValue: 1),
                  SettingsTile.radioTile(
                      title: const Text('选项二'), radioValue: 2),
                ],
              ),
            ),
          ),
        ));

        expect(find.byType(Radio<int>), findsNWidgets(2));
        await tester.tap(find.text('选项二'));
        await tester.pump();
        expect(changed, 2);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('R4 — SyncTextField Apple branch', () {
    testWidgets('programmatic controller change re-syncs validation',
        (tester) async {
      final formKey = GlobalKey<FormState>();
      final controller = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: Form(
            key: formKey,
            child: SyncTextField(
              controller: controller,
              label: '地址',
              validator: (v) => (v == null || v.isEmpty) ? '必填' : null,
            ),
          ),
        ),
      ));

      await tester.enterText(find.byType(CupertinoTextField), 'abc');
      expect(formKey.currentState!.validate(), isTrue);
      expect(find.text('必填'), findsNothing);

      // Clearing the controller programmatically does not fire onChanged, but
      // the FormField state must still follow the controller text.
      controller.clear();
      await tester.pump();
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('必填'), findsOneWidget);
    });

    testWidgets('external errorText takes priority over validator',
        (tester) async {
      final formKey = GlobalKey<FormState>();
      final controller = TextEditingController(text: 'abc');
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: Form(
            key: formKey,
            child: SyncTextField(
              controller: controller,
              label: '地址',
              errorText: '外部错误',
              validator: (v) => (v == null || v.isEmpty) ? '必填' : null,
            ),
          ),
        ),
      ));

      // Valid input passes validation, but the external error still shows.
      expect(formKey.currentState!.validate(), isTrue);
      expect(find.text('外部错误'), findsOneWidget);
    });
  });

  group('R7 — compact pill hit targets', () {
    test('source reserves a 44 pt hit area for filter and range pills', () {
      final filters = _stripped('lib/pages/search/search_filters.dart');
      expect(filters.contains('static const height = 44.0'), isTrue);
      expect(filters.contains('height: 44'), isTrue);
      expect(filters.contains('IosPressFeedback('), isTrue);

      final strip = _stripped('lib/pages/video/episode_range_strip.dart');
      expect(strip.contains('height: 44'), isTrue);
      expect(strip.contains('IosPressFeedback('), isTrue);
    });

    testWidgets('range pill keeps a 44 pt hit area with a compact visual',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: EpisodeRangeStrip(
            height: 44,
            ranges: EpisodeRanges(120),
            selectedIndex: 0,
            activeRangeIndex: null,
            onSelected: (_) {},
          ),
        ),
      ));

      final label = find.text('1–50');
      expect(label, findsOneWidget);

      final hitBox = tester.widget<SizedBox>(
        find.ancestor(of: label, matching: find.byType(SizedBox)).first,
      );
      expect(hitBox.height, 44);

      final visual = tester.widget<Material>(
        find.ancestor(of: label, matching: find.byType(Material)).first,
      );
      expect(tester.getSize(find.byWidget(visual)).height, lessThan(44));
    });
  });
}
