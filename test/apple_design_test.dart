import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/bean/widget/tonal_card.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final light = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );
  final dark = KazumiAppleTheme.build(
    brightness: Brightness.dark,
    seedColor: Colors.green,
  );

  group('KazumiAppleTheme', () {
    test('uses Apple system colors and the SF type ramp in light mode', () {
      expect(light.platform, TargetPlatform.iOS);
      expect(light.scaffoldBackgroundColor, AppleSystemColors.lightGroupedBackground);
      expect(light.colorScheme.primary, AppleSystemColors.systemGreen);
      expect(light.colorScheme.onSurface, AppleSystemColors.lightLabel);
      expect(light.colorScheme.surfaceContainerLow,
          AppleSystemColors.lightSecondaryGroupedBackground);
      expect(light.splashFactory, NoSplash.splashFactory);

      expect(light.textTheme.displaySmall?.fontSize, 34);
      expect(light.textTheme.displaySmall?.fontWeight, FontWeight.w700);
      expect(light.textTheme.bodyLarge?.fontSize, 17);
      expect(light.textTheme.bodyMedium?.fontSize, 15);
      expect(light.textTheme.bodySmall?.fontSize, 13);
      expect(light.textTheme.titleMedium?.fontSize, 17);
      expect(light.textTheme.titleMedium?.fontWeight, FontWeight.w600);
    });

    test('carries Kazumi design tokens through the theme extension', () {
      final tokens = light.extension<KazumiDesignTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.apple, isTrue);
      expect(tokens.cardBackground,
          AppleSystemColors.lightSecondaryGroupedBackground);
      expect(tokens.separator, AppleSystemColors.lightSeparator);
      expect(tokens.pageInset, 16);
      expect(tokens.cardRadius, 16);
    });

    test('adapts to dark mode', () {
      expect(dark.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, AppleSystemColors.darkGroupedBackground);
      expect(dark.colorScheme.primary, const Color(0xFF30D158));
      expect(dark.colorScheme.onSurface, AppleSystemColors.darkLabel);
      expect(dark.colorScheme.onSurfaceVariant,
          AppleSystemColors.darkSecondaryLabel);
      final tokens = dark.extension<KazumiDesignTokens>()!;
      expect(tokens.cardBackground,
          AppleSystemColors.darkSecondaryGroupedBackground);
      expect(tokens.fill, AppleSystemColors.darkFill);
    });

    test('maps every preset seed onto an Apple system accent', () {
      expect(appleAccentFor(Colors.blue, Brightness.light),
          AppleSystemColors.systemBlue);
      expect(appleAccentFor(Colors.blue, Brightness.dark),
          const Color(0xFF0A84FF));
      expect(appleAccentFor(Colors.pink, Brightness.light),
          AppleSystemColors.systemPink);
    });
  });

  group('Apple design widgets', () {
    testWidgets('usesAppleDesign follows the active theme platform',
        (tester) async {
      late bool apple;
      late bool material;
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: Builder(builder: (context) {
          apple = usesAppleDesign(context);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(),
        home: Builder(builder: (context) {
          material = usesAppleDesign(context);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpAndSettle();
      expect(apple, isTrue);
      expect(material, isFalse);
    });

    testWidgets('LoadingIndicator becomes the native iOS spinner',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: const Scaffold(body: Center(child: LoadingIndicator())),
      ));
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);

      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(),
        home: const Scaffold(body: Center(child: LoadingIndicator())),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
    });

    testWidgets('ConnectedButtonGroup renders a sliding segmented control',
        (tester) async {
      int? selected;
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: Scaffold(
          body: ConnectedButtonGroup<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('全部')),
              ButtonSegment(value: 1, label: Text('在看')),
            ],
            selected: 0,
            onSelected: (value) => selected = value,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('在看'), findsOneWidget);
      expect(find.byType(AnimatedPositioned), findsOneWidget);

      await tester.tap(find.text('在看'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('SplitListGroup drops the gap between Apple grouped rows',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: const Scaffold(
          body: SplitListGroup(children: [Text('A'), Text('B')]),
        ),
      ));
      final column = tester.widget<Column>(find.descendant(
        of: find.byType(SplitListGroup),
        matching: find.byType(Column),
      ));
      expect(column.children.length, 2);

      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(),
        home: const Scaffold(
          body: SplitListGroup(children: [Text('A'), Text('B')]),
        ),
      ));
      await tester.pumpAndSettle();
      final materialColumn = tester.widget<Column>(find.descendant(
        of: find.byType(SplitListGroup),
        matching: find.byType(Column),
      ));
      expect(materialColumn.children.length, 3);
    });

    testWidgets('StateIconBadge and TonalCard use Apple tokens',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: light,
        home: const Scaffold(
          body: Column(children: [
            StateIconBadge(
              icon: Icons.inbox,
              size: 64,
              iconSize: 28,
              backgroundColor: Colors.black12,
              foregroundColor: Colors.black,
            ),
            TonalCard(child: Text('card')),
          ]),
        ),
      ));
      expect(find.byType(ShapeBadge), findsNothing);
      final material = tester.widget<Material>(find.descendant(
        of: find.byType(TonalCard),
        matching: find.byType(Material),
      ));
      expect(material.color, AppleSystemColors.lightSecondaryGroupedBackground);
    });
  });
}
