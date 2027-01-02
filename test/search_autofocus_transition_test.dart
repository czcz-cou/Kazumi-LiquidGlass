import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/modules/search/search_history_module.dart';
import 'package:kazumi/pages/history/history_record_tile.dart';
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

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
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

    // SearchPage isolates keyboard viewInsets inside the scroll body so the
    // app bar and Liquid Glass buttons never relayout as the keyboard rises.
    final scaffolds = tester
        .widgetList<Scaffold>(
          find.descendant(
            of: find.byType(SearchPage),
            matching: find.byType(Scaffold),
          ),
        )
        .toList();
    expect(scaffolds, isNotEmpty);
    for (final scaffold in scaffolds) {
      expect(scaffold.resizeToAvoidBottomInset, isFalse);
    }

    // Focus hands off near the end of the visual slide (~360 ms) instead of
    // waiting out the full 500 ms Cupertino deceleration tail.
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump();
    expect(field.focusNode!.hasFocus, isTrue);

    await tester.pumpAndSettle();
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets(
    'HistoryRecordTile defers NetworkImgLayer decoding during route transition',
    (tester) async {
      final history = History(
        BangumiItem(
          id: 1,
          type: 2,
          name: 'Test',
          nameCn: '测试番剧',
          summary: '',
          airDate: '2026-01-01',
          airWeekday: 1,
          rank: 1,
          images: {'large': 'https://example.com/cover.jpg'},
          tags: [],
          alias: [],
          ratingScore: 8.0,
          votes: 100,
          votesCount: [],
          info: '',
        ),
        1,
        'AGE',
        DateTime(2027, 1, 2, 12),
        '',
        '第1集',
      );

      Widget buildTile({required bool deferImage}) => MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: HistoryRecordTile(
            history: history,
            borderRadius: BorderRadius.circular(16),
            wide: false,
            deferImage: deferImage,
            collectType: CollectType.watching,
            onPlay: () {},
            onDetails: () {},
            onDelete: () async {},
            onChangeCollect: (_) {},
          ),
        ),
      );

      await tester.pumpWidget(buildTile(deferImage: true));
      expect(find.byType(NetworkImgLayer), findsNothing);

      await tester.pumpWidget(buildTile(deferImage: false));
      expect(find.byType(NetworkImgLayer), findsOneWidget);
    },
  );
}
