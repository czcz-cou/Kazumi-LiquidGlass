import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/image_preview.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/search/search_history_module.dart';
import 'package:kazumi/pages/logs/logs_page.dart';
import 'package:kazumi/pages/plugin_editor/plugin_editor_page.dart';
import 'package:kazumi/pages/search/image_search_page.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/pages/settings/proxy/proxy_editor_page.dart';
import 'package:kazumi/plugins/plugins.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/repositories/collect_repository.dart';
import 'package:kazumi/repositories/search_history_repository.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

class _EmptyCollectRepository implements ICollectRepository {
  @override
  Set<int> getBangumiIdsByType(CollectType type) => <int>{};

  @override
  Set<int> getBangumiIdsByTypes(List<CollectType> types) => <int>{};

  @override
  bool getTimelineNotShowAbandonedBangumis() => false;

  @override
  Future<void> updateTimelineNotShowAbandonedBangumis(bool value) async {}

  @override
  bool getTimelineNotShowWatchedBangumis() => false;

  @override
  Future<void> updateTimelineNotShowWatchedBangumis(bool value) async {}

  @override
  bool getTimelineOnlyShowWatchingBangumis() => false;

  @override
  Future<void> updateTimelineOnlyShowWatchingBangumis(bool value) async {}

  @override
  bool getPrivateMode() => false;
}

class _EmptyHistoryRepository implements ISearchHistoryRepository {
  @override
  List<SearchHistory> getAllHistories() => const <SearchHistory>[];

  @override
  Future<bool> saveHistory(String keyword) async => true;

  @override
  Future<void> deleteHistory(SearchHistory history) async {}

  @override
  Future<void> clearAllHistories() async {}

  @override
  Future<void> deleteDuplicates(String keyword) async {}

  @override
  bool isHistoryFull(int maxCount) => false;

  @override
  Future<void> deleteOldest() async {}
}

String _strippedSource(String path) => File(path)
    .readAsStringSync()
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//.*'), '');

void main() {
  late Directory hiveDir;
  late PathProviderPlatform originalPaths;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('kazumi_lg_batch2_');
    originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(hiveDir.path);
    Hive.init(hiveDir.path);
    await GStorage.init();
  });

  tearDownAll(() async {
    await Hive.close();
    PathProviderPlatform.instance = originalPaths;
    await hiveDir.delete(recursive: true);
  });

  final appleLight = KazumiAppleTheme.build(brightness: Brightness.light);

  Widget wrapHost({
    required bool glassEnabled,
    required Widget child,
    ThemeData? theme,
  }) {
    return LiquidGlassScope(
      enabled: glassEnabled,
      child: MaterialApp(
        theme: theme ?? appleLight,
        home: child,
      ),
    );
  }

  group('Batch 2 — LiquidGlassActionButton', () {
    testWidgets(
      'renders neutral 44pt LiquidGlassCapsuleButton when glass is on',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: true,
            child: Scaffold(
              body: Center(
                child: LiquidGlassActionButton(
                  tooltip: '恢复默认',
                  icon: CupertinoIcons.arrow_counterclockwise,
                  onPressed: () => tapped = true,
                ),
              ),
            ),
          ),
        );

        final button = tester.widget<LiquidGlassCapsuleButton>(
          find.byType(LiquidGlassCapsuleButton),
        );
        expect(button.prominent, isFalse);
        expect(button.tooltip, '恢复默认');
        expect(find.byType(IconButton), findsNothing);

        final size = tester.getSize(find.byType(LiquidGlassCapsuleButton));
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));

        await tester.tap(find.byType(LiquidGlassCapsuleButton));
        await tester.pump();
        expect(tapped, isTrue);
      },
    );

    testWidgets(
      'falls back to IconButton or fallbackBuilder when glass is off',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: false,
            child: Scaffold(
              body: Column(
                children: [
                  LiquidGlassActionButton(
                    tooltip: '下载设置',
                    icon: CupertinoIcons.gear,
                    onPressed: () => tapped = true,
                  ),
                  LiquidGlassActionButton(
                    tooltip: '返回',
                    icon: CupertinoIcons.back,
                    onPressed: () {},
                    fallbackBuilder: (_) => BackButton(onPressed: () {}),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
        expect(find.byType(BackButton), findsOneWidget);

        await tester.tap(find.byTooltip('下载设置'));
        await tester.pump();
        expect(tapped, isTrue);
      },
    );
  });

  group('Batch 2 — 3 remaining FABs become neutral Liquid Glass', () {
    testWidgets('LogsPage switches between neutral glass buttons and FABs', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapHost(glassEnabled: true, child: const LogsPage()),
      );
      await tester.pump();

      expect(find.byType(FloatingActionButton), findsNothing);
      final buttons = tester
          .widgetList<LiquidGlassCapsuleButton>(
            find.byType(LiquidGlassCapsuleButton),
          )
          .where((b) => b.tooltip == '清空日志' || b.tooltip == '复制日志')
          .toList();
      expect(buttons, hasLength(2));
      for (final button in buttons) {
        expect(button.prominent, isFalse);
      }

      await tester.pumpWidget(
        wrapHost(glassEnabled: false, child: const LogsPage()),
      );
      await tester.pump();
      expect(find.byType(FloatingActionButton), findsNWidgets(2));
      expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
    });

    testWidgets(
      'ProxyEditorPage uses neutral glass capsule when glass is on and FAB when off',
      (tester) async {
        await tester.pumpWidget(
          wrapHost(glassEnabled: true, child: const ProxyEditorPage()),
        );
        await tester.pump();

        expect(find.byType(FloatingActionButton), findsNothing);
        final saveButton = tester
            .widgetList<LiquidGlassCapsuleButton>(
              find.byType(LiquidGlassCapsuleButton),
            )
            .singleWhere((b) => b.label == '保存并测试');
        expect(saveButton.prominent, isFalse);

        await tester.pumpWidget(
          wrapHost(glassEnabled: false, child: const ProxyEditorPage()),
        );
        await tester.pump();
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
      },
    );

    testWidgets(
      'PluginEditorPage uses neutral glass save button and glass test action in narrow layout',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = PluginsController(
          catalogLoader: (_) async => const [],
        );
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: true,
            child: PluginEditorPage(
              plugin: Plugin.fromTemplate(),
              controller: controller,
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(FloatingActionButton), findsNothing);
        final buttons = tester
            .widgetList<LiquidGlassCapsuleButton>(
              find.byType(LiquidGlassCapsuleButton),
            )
            .toList();
        final saveButton = buttons.singleWhere((b) => b.tooltip == '保存规则');
        final testButton = buttons.singleWhere((b) => b.tooltip == '测试规则');
        expect(saveButton.prominent, isFalse);
        expect(testButton.prominent, isFalse);

        await tester.pumpWidget(
          wrapHost(
            glassEnabled: false,
            child: PluginEditorPage(
              plugin: Plugin.fromTemplate(),
              controller: controller,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
      },
    );
  });

  group('Batch 2 — top bar actions and leading back buttons', () {
    testWidgets('SettingsListPage reset action adapts with Liquid Glass', (
      tester,
    ) async {
      var resetCount = 0;
      Widget buildPage(bool glass) => wrapHost(
        glassEnabled: glass,
        child: SettingsListPage(
          title: '播放设置',
          sections: const [],
          onReset: () => resetCount++,
        ),
      );

      await tester.pumpWidget(buildPage(true));
      final resetGlass = tester
          .widgetList<LiquidGlassCapsuleButton>(
            find.byType(LiquidGlassCapsuleButton),
          )
          .singleWhere((b) => b.tooltip == '恢复默认');
      expect(resetGlass.prominent, isFalse);
      await tester.tap(find.byTooltip('恢复默认'));
      await tester.pump();
      expect(resetCount, 1);

      await tester.pumpWidget(buildPage(false));
      expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
      expect(find.byTooltip('恢复默认'), findsOneWidget);
    });

    testWidgets(
      'SettingsDetailScaffold uses glass back button when glass is on',
      (tester) async {
        var backed = 0;
        Widget buildScaffold({
          required bool glass,
          required bool embedded,
        }) => wrapHost(
          glassEnabled: glass,
          child: SettingsPaneScope(
            embedded: embedded,
            showBackButton: true,
            onBack: () => backed++,
            child: const SettingsDetailScaffold(
              title: Text('关于'),
              body: SizedBox.shrink(),
            ),
          ),
        );

        for (final embedded in [false, true]) {
          await tester.pumpWidget(
            buildScaffold(glass: true, embedded: embedded),
          );
          final backBtn = tester.widget<LiquidGlassCapsuleButton>(
            find.byType(LiquidGlassCapsuleButton),
          );
          expect(backBtn.prominent, isFalse);
          await tester.tap(find.byType(LiquidGlassCapsuleButton));
          await tester.pump();

          await tester.pumpWidget(
            buildScaffold(glass: false, embedded: embedded),
          );
          expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
          expect(
            find.ancestor(
              of: find.byIcon(CupertinoIcons.back),
              matching: find.byType(IconButton),
            ),
            findsOneWidget,
          );
        }
        expect(backed, 2);
      },
    );

    testWidgets(
      'ImageSearchPage drops hardcoded AppBar background and uses glass help action',
      (tester) async {
        final controller = SearchPageController(
          _EmptyCollectRepository(),
          _EmptyHistoryRepository(),
        );
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: true,
            child: ImageSearchPage(controller: controller),
          ),
        );
        await tester.pump();

        final sysAppBar = tester.widget<SysAppBar>(find.byType(SysAppBar));
        expect(sysAppBar.backgroundColor, isNull);
        expect(find.byType(KazumiNavBarBackground), findsOneWidget);
        final helpBtn = tester
            .widgetList<LiquidGlassCapsuleButton>(
              find.byType(LiquidGlassCapsuleButton),
            )
            .singleWhere((b) => b.tooltip == '搜图小贴士');
        expect(helpBtn.prominent, isFalse);

        await tester.pumpWidget(
          wrapHost(
            glassEnabled: false,
            child: ImageSearchPage(controller: controller),
          ),
        );
        await tester.pump();
        expect(
          tester.widget<SysAppBar>(find.byType(SysAppBar)).backgroundColor,
          isNotNull,
        );
        expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
      },
    );
  });

  group('Batch 2 — ImageViewer clear Liquid Glass overlays', () {
    testWidgets(
      'uses clear glass close button and counter pill when glass is on',
      (tester) async {
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: true,
            child: ImageViewer(
              imageUrls: const [
                'https://example.com/1.jpg',
                'https://example.com/2.jpg',
              ],
            ),
          ),
        );

        final closeBtn = tester.widget<LiquidGlassCapsuleButton>(
          find.byType(LiquidGlassCapsuleButton),
        );
        expect(closeBtn.variant, LiquidGlassVariant.clear);
        expect(closeBtn.prominent, isFalse);
        expect(closeBtn.tooltip, '关闭');
        // Dark theme keeps the clear close glyph crisp white on the black canvas
        // even when the app itself is in light mode.
        expect(
          Theme.of(tester.element(find.byType(LiquidGlassCapsuleButton)))
              .brightness,
          Brightness.dark,
        );

        final pillSurface = tester.widget<LiquidGlassSurface>(
          find.ancestor(
            of: find.text('1 / 2'),
            matching: find.byType(LiquidGlassSurface),
          ),
        );
        expect(pillSurface.variant, LiquidGlassVariant.clear);
        expect(pillSurface.useNative, isFalse);

        await tester.pumpWidget(
          wrapHost(
            glassEnabled: false,
            child: ImageViewer(
              imageUrls: const [
                'https://example.com/1.jpg',
                'https://example.com/2.jpg',
              ],
            ),
          ),
        );
        expect(find.byType(LiquidGlassCapsuleButton), findsNothing);
        expect(find.byType(LiquidGlassSurface), findsNothing);
        expect(find.text('1 / 2'), findsOneWidget);
      },
    );
  });

  group('Batch 2 — cleanup regressions', () {
    test('side menu, info card, top bars and theme copy match Batch 2 spec', () {
      final menu = _strippedSource('lib/pages/menu/menu.dart');
      final sideMenu = menu.substring(
        menu.indexOf('class _AppleSideMenu'),
        menu.indexOf('class _AppleSideDestination'),
      );
      expect(sideMenu.contains('isLiquidGlassEnabled(context)'), isTrue);

      final infoCard = _strippedSource('lib/bean/card/bangumi_info_card.dart');
      expect(infoCard.contains('isLiquidGlassEnabled(context)'), isTrue);
      expect(infoCard.contains('minHeight: 50'), isTrue);

      final themePage =
          _strippedSource('lib/pages/settings/theme_settings_page.dart');
      expect(themePage.contains('需重启页面生效'), isFalse);
      expect(themePage.contains('关闭后立即切换为不透明界面'), isTrue);

      for (final path in [
        'lib/pages/download/download_page.dart',
        'lib/pages/plugin_editor/plugin_view_page.dart',
        'lib/pages/plugin_editor/plugin_catalog_view.dart',
        'lib/pages/settings/settings_page.dart',
      ]) {
        final src = _strippedSource(path);
        expect(
          src.contains('LiquidGlassActionButton('),
          isTrue,
          reason: '$path should route its top-bar action through LiquidGlassActionButton',
        );
      }
    });

    testWidgets(
      '50pt CollectButton capsule inside minHeight 50 constraint is never squeezed to 40pt',
      (tester) async {
        await tester.pumpWidget(
          wrapHost(
            glassEnabled: true,
            child: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 120,
                      minHeight: 50,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: LiquidGlassCapsuleButton(
                          tooltip: '未追',
                          label: '未追',
                          icon: CupertinoIcons.heart,
                          onPressed: () {},
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final size = tester.getSize(find.byType(LiquidGlassCapsuleButton));
        expect(size.height, greaterThanOrEqualTo(50));
      },
    );
  });
}
