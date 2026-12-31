import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/modules/my/watch_stats.dart';
import 'package:kazumi/pages/my/my_apple_view.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );

  // Regression: the stats card used a stretched Row inside a minHeight-only
  // ConstrainedBox. Inside the page's SliverToBoxAdapter the height is
  // unbounded, so the Row threw "BoxConstraints forces an infinite height"
  // and the whole Apple "我的" page rendered blank on device.
  testWidgets('MyAppleView lays out in an unbounded sliver with a full week',
      (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final stats = WatchStats(
      watchedEpisodeCount: 3,
      watchedBangumiCount: 1,
      downloadTaskCount: 2,
      week: [
        for (var i = 0; i < 7; i++)
          (date: DateTime(2026, 12, 25 + i), episodes: i % 3),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      theme: appleLight,
      home: LiquidGlassScope(
        enabled: true,
        useNativeViews: false,
        nativeAvailable: true,
        child: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: MyAppleView(
                  stats: stats,
                  ruleCount: 3,
                  onOpen: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.text('观看统计'), findsOneWidget);
    expect(find.text('历史记录'), findsOneWidget);
    expect(find.text('关于 Kazumi'), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
  });
}
