import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/settings/settings_large_app_bar.dart';
import 'package:kazumi/bean/widget/scroll_field.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  // SysAppBar reads desktop window settings through GStorage.
  late Directory hiveDir;
  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('kazumi_dyn_type_test_');
    final originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(hiveDir.path);
    addTearDown(() => PathProviderPlatform.instance = originalPaths);
    Hive.init(hiveDir.path);
    await GStorage.init();
  });
  tearDownAll(() async {
    await Hive.close();
    await hiveDir.delete(recursive: true);
  });
  final appleLight = KazumiAppleTheme.build(brightness: Brightness.light);

  group('Dynamic Type layout', () {
    setUp(() => SysAppBar.debugAppleLayoutOverride = true);
    tearDown(() => SysAppBar.debugAppleLayoutOverride = false);

    testWidgets('SysAppBar reserves two lines for a scaled title',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: const Scaffold(
          appBar: SysAppBar(title: Text('离线下载与缓存管理')),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.toolbarHeight, greaterThan(kToolbarHeight));
      // The title scales freely (not clamped to 1.34x) and stays in the bar.
      final title = tester.getSize(find.text('离线下载与缓存管理'));
      expect(title.height, greaterThan(44));
      expect(tester.getBottomLeft(find.text('离线下载与缓存管理')).dy,
          lessThanOrEqualTo(appBar.toolbarHeight!));
    });

    testWidgets('SysAppBar keeps an explicit custom height as a floor',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: const Scaffold(
          appBar: SysAppBar(toolbarHeight: 72, title: Text('追番')),
        ),
      ));
      await tester.pump();
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.toolbarHeight, greaterThanOrEqualTo(72));
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsLargeAppBar measures a wrapping large title',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: const Scaffold(
          body: CustomScrollView(
            slivers: [
              SettingsLargeAppBar(
                title: '外观设置',
                subtitle: '主题、颜色与显示',
                showBackButton: false,
              ),
              SliverToBoxAdapter(child: SizedBox(height: 400)),
            ],
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      final sliver = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      // The large headline grows with the SF Large Title at 3x.
      expect(sliver.expandedHeight, greaterThan(sliver.toolbarHeight + 64));

      final titles = tester.widgetList<Text>(find.text('外观设置')).toList();
      expect(titles, isNotEmpty);
      final scales = [
        for (final title in titles)
          MediaQuery.textScalerOf(tester.element(find.byWidget(title))).scale(17),
      ];
      // UIKit's inline navigation-bar title follows Dynamic Type just like
      // the large title, so neither title stays pinned at 17 pt.
      expect(scales, isNot(contains(17.0)));
      expect(scales, contains(51.0));
      // The toolbar also grows so the scaled inline title is not clipped.
      expect(sliver.toolbarHeight, greaterThan(64));
      // Long inline titles truncate with an ellipsis.
      final collapsed = titles.where((t) => t.maxLines == 1);
      expect(collapsed, isNotEmpty);
      expect(collapsed.first.overflow, TextOverflow.ellipsis);
    });

    testWidgets('ScrollField scales its wheel slot, width and height',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(3.0),
          ),
          child: Scaffold(
            body: Center(
              child: ScrollField(
                itemCount: 25,
                semanticLabel: '小时',
                onChanged: _ignore,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final size = tester.getSize(find.byType(ScrollField));
      expect(size.height, greaterThan(ScrollField.height));
      expect(size.width, greaterThan(100));
      final list = tester.widget<ListView>(find.byType(ListView));
      expect(list.itemExtent, greaterThan(ScrollField.baseItemExtent));
    });
  });
}

void _ignore(int _) {}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}
