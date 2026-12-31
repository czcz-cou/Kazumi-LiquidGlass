import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );

  Widget menuButton(List<String> picked) => KazumiMenuButton(
        menuChildren: [
          for (final tag in ['热门番组', '日常', '原创'])
            KazumiMenuItem(
              label: tag,
              selected: tag == '日常',
              onPressed: () => picked.add(tag),
            ),
        ],
        builder: (context, toggle) => TextButton(
          onPressed: toggle,
          child: const Text('热门番组'),
        ),
      );

  testWidgets('Apple theme opens the Cupertino pull-down menu and selects',
      (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: appleLight,
      home: Scaffold(body: menuButton(picked)),
    ));

    await tester.tap(find.text('热门番组'));
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoMenuItem), findsNWidgets(3));
    expect(find.byType(MenuItemButton), findsNothing);

    await tester.tap(find.text('原创').last);
    await tester.pumpAndSettle();
    expect(picked, ['原创']);
  });

  testWidgets('Material theme keeps the Material menu', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: Scaffold(body: menuButton(<String>[])),
    ));

    await tester.tap(find.text('热门番组'));
    await tester.pumpAndSettle();

    expect(find.byType(MenuItemButton), findsNWidgets(3));
    expect(find.byType(CupertinoMenuItem), findsNothing);
  });
}
