import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/utils/kazumi_icons.dart';

void main() {
  Future<IconData> resolveWith(
    WidgetTester tester,
    TargetPlatform platform,
    KazumiIconPair pair,
  ) async {
    late IconData resolved;
    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: ThemeData(platform: platform),
      home: Builder(builder: (context) {
        resolved = pair.resolve(context);
        return const SizedBox.shrink();
      }),
    ));
    return resolved;
  }

  testWidgets('KazumiIconPair resolves Cupertino on Apple and Material elsewhere',
      (tester) async {
    expect(
      await resolveWith(tester, TargetPlatform.iOS, KazumiIcons.search),
      CupertinoIcons.search,
    );
    expect(
      await resolveWith(tester, TargetPlatform.android, KazumiIcons.search),
      Icons.search,
    );
    expect(
      await resolveWith(tester, TargetPlatform.iOS, KazumiIcons.arrowBack),
      CupertinoIcons.back,
    );
    expect(
      await resolveWith(tester, TargetPlatform.iOS, KazumiIcons.warningAmberRounded),
      CupertinoIcons.exclamationmark_triangle,
    );
  });

  testWidgets('Icon widget follows the resolved Apple glyph', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: Builder(
        builder: (context) => Icon(KazumiIcons.searchRounded.resolve(context)),
      ),
    ));
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, CupertinoIcons.search);
  });

  test('Apple navigation back buttons use the Cupertino chevron', () {
    for (final path in [
      'lib/bean/appbar/sys_app_bar.dart',
      'lib/bean/settings/settings_detail_scaffold.dart',
      'lib/pages/info/info_page.dart',
      'lib/pages/search/search_page.dart',
      'lib/pages/video/video_page.dart',
    ]) {
      expect(File(path).readAsStringSync(), contains('CupertinoIcons.back'),
          reason: path);
    }
  });

  test('onboarding and danmaku sheets no longer leak raw Material glyphs on Apple', () {
    expect(
      File('lib/pages/onboarding/onboarding_step_layout.dart').readAsStringSync(),
      contains('Icons.extension_rounded => CupertinoIcons.square_grid_2x2'),
    );
    final sheet =
        File('lib/pages/player/danmaku_source_sheet.dart').readAsStringSync();
    expect(sheet, contains('KazumiIcons.searchOff.resolve(context)'));
    expect(sheet, contains('KazumiIcons.subtitlesOffOutlined.resolve(context)'));
    expect(sheet, contains('KazumiIcons.filterListOff.resolve(context)'));
    final settings =
        File('lib/pages/settings/settings_page.dart').readAsStringSync();
    expect(settings, contains('category.icon.resolve(context)'));
  });
}
