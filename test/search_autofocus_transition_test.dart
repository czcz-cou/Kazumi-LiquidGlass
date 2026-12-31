import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/search/search_history_module.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/pages/search/search_page.dart';
import 'package:kazumi/repositories/collect_repository.dart';
import 'package:kazumi/repositories/search_history_repository.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/apple_design.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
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

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  ).copyWith(platform: TargetPlatform.iOS);

  late Directory directory;
  late PathProviderPlatform originalPathProvider;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('kazumi_search_focus_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
  });

  tearDownAll(() async {
    await Hive.close();
    PathProviderPlatform.instance = originalPathProvider;
    final testRoot = directory.absolute.path;
    expect(testRoot.startsWith(Directory.systemTemp.absolute.path), isTrue);
    await directory.delete(recursive: true);
  });

  // Regression: the Apple search field used to autofocus on the push
  // transition's first frame, so the keyboard animation and its view-inset
  // rebuilds landed on top of the route's first layout and read as the slide
  // hitching at the start. Focus must wait until the route settles.
  testWidgets('Apple search field focuses after the push transition settles',
      (tester) async {
    final controller = SearchPageController(
      _EmptyCollectRepository(),
      _EmptyHistoryRepository(),
    );

    await tester.pumpWidget(MaterialApp(
      theme: appleLight,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LiquidGlassScope(
                    enabled: true,
                    useNativeViews: false,
                    nativeAvailable: false,
                    child: SearchPage(controller: controller),
                  ),
                ),
              ),
              child: const Text('open search'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open search'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final field = tester.widget<CupertinoSearchTextField>(
      find.byType(CupertinoSearchTextField),
    );
    expect(field.autofocus, isFalse);
    expect(field.focusNode!.hasFocus, isFalse);

    await tester.pumpAndSettle();
    expect(field.focusNode!.hasFocus, isTrue);
  });
}
