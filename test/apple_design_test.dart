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
  final light = KazumiAppleTheme.build(brightness: Brightness.light);
  final dark = KazumiAppleTheme.build(brightness: Brightness.dark);
  final lightPalette = AppleSystemPalette.current.resolve(Brightness.light);
  final darkPalette = AppleSystemPalette.current.resolve(Brightness.dark);

  group('KazumiAppleTheme', () {
    test('uses Apple semantic colors and the SF type ramp in light mode', () {
      expect(light.platform, TargetPlatform.iOS);
      expect(
          light.scaffoldBackgroundColor, lightPalette.systemGroupedBackground);
      expect(light.colorScheme.primary, lightPalette.systemBlue);
      expect(light.colorScheme.onSurface, lightPalette.label);
      expect(light.colorScheme.surfaceContainerLow,
          lightPalette.secondarySystemGroupedBackground);
      expect(light.splashFactory, NoSplash.splashFactory);

      // Every Material slot maps onto the SF Pro ramp.
      expect(light.textTheme.displayLarge?.fontSize, 34);
      expect(light.textTheme.displayLarge?.fontWeight, FontWeight.w700);
      expect(light.textTheme.displayMedium?.fontSize, 28);
      expect(light.textTheme.displaySmall?.fontSize, 22);
      expect(light.textTheme.headlineLarge?.fontSize, 22);
      expect(light.textTheme.headlineMedium?.fontSize, 20);
      expect(light.textTheme.headlineSmall?.fontSize, 20);
      expect(light.textTheme.titleMedium?.fontSize, 17);
      expect(light.textTheme.titleMedium?.fontWeight, FontWeight.w600);
      expect(light.textTheme.bodyLarge?.fontSize, 17);
      expect(light.textTheme.bodyMedium?.fontSize, 15);
      expect(light.textTheme.bodySmall?.fontSize, 13);
      expect(light.textTheme.labelLarge?.fontSize, 17);
      expect(light.textTheme.labelSmall?.fontSize, 13);
      expect(AppleTextStyles.largeTitle.fontSize, 34);
      expect(AppleTextStyles.title1.fontSize, 28);
      expect(AppleTextStyles.title2.fontSize, 22);
      expect(AppleTextStyles.title3.fontSize, 20);
      expect(AppleTextStyles.headline.fontSize, 17);
      expect(AppleTextStyles.callout.fontSize, 16);
      expect(AppleTextStyles.subheadline.fontSize, 15);
      expect(AppleTextStyles.footnote.fontSize, 13);
      expect(AppleTextStyles.caption1.fontSize, 12);
      expect(AppleTextStyles.caption2.fontSize, 11);
    });

    test('uses one fixed system-blue accent regardless of themes', () {
      expect(light.colorScheme.primary, lightPalette.systemBlue);
      expect(light.colorScheme.secondary, lightPalette.systemBlue);
      expect(light.colorScheme.tertiary, lightPalette.systemBlue);
      expect(dark.colorScheme.primary, darkPalette.systemBlue);
      expect(
          KazumiAppleTheme.colorSchemeFor(brightness: Brightness.dark).primary,
          darkPalette.systemBlue);
      expect(light.textButtonTheme.style!.foregroundColor!.resolve({}),
          lightPalette.systemBlue);
    });

    test('carries Kazumi design tokens through the theme extension', () {
      final tokens = light.extension<KazumiDesignTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.apple, isTrue);
      expect(tokens.cardBackground,
          lightPalette.secondarySystemGroupedBackground);
      expect(tokens.separator, lightPalette.separator);
      expect(tokens.pageInset, 16);
      expect(tokens.cardRadius, 16);
      expect(tokens.label, lightPalette.label);
    });

    test('adapts to dark mode', () {
      expect(dark.brightness, Brightness.dark);
      expect(
          dark.scaffoldBackgroundColor, darkPalette.systemGroupedBackground);
      expect(dark.colorScheme.primary, darkPalette.systemBlue);
      expect(dark.colorScheme.onSurface, darkPalette.label);
      expect(dark.colorScheme.onSurfaceVariant, darkPalette.secondaryLabel);
      final tokens = dark.extension<KazumiDesignTokens>()!;
      expect(tokens.cardBackground,
          darkPalette.secondarySystemGroupedBackground);
      expect(tokens.fill, darkPalette.systemFill);
    });

    test('resolves the increased-contrast palette and custom palettes', () {
      final hc = KazumiAppleTheme.build(
        brightness: Brightness.light,
        highContrast: true,
      );
      final hcPalette = AppleSystemPalette.current
          .resolve(Brightness.light, highContrast: true);
      expect(hc.colorScheme.primary, hcPalette.systemBlue);
      expect(hc.scaffoldBackgroundColor, hcPalette.systemGroupedBackground);

      const customValue = Color(0xFF123456);
      final custom = AppleColorSet({
        for (final key in AppleColorSet.keys) key: customValue,
      });
      AppleSystemPalette.debugOverride(AppleSystemPalette(
        light: custom,
        dark: custom,
        lightHighContrast: custom,
        darkHighContrast: custom,
      ));
      try {
        final built = KazumiAppleTheme.build(
          brightness: Brightness.light,
          highContrast: true,
        );
        expect(built.colorScheme.primary, customValue);
        expect(built.scaffoldBackgroundColor, customValue);
        expect(
          built.extension<KazumiDesignTokens>()!.secondaryLabel,
          customValue,
        );
      } finally {
        AppleSystemPalette.debugOverride(null);
      }
    });

    test('parses channel payloads and rejects incomplete payloads', () {
      final raw = <String, int>{
        for (final key in AppleColorSet.keys) key: 0xFF336699,
      };
      final parsed = AppleColorSet.fromChannelMap(raw);
      expect(parsed.systemBlue, const Color(0xFF336699));
      expect(parsed.isComplete, isTrue);
      expect(
        () => AppleColorSet.fromChannelMap({'label': 0xFF000000}),
        throwsFormatException,
      );
    });

    test('bold text raises the SF weights without changing sizes', () {
      final regular = appleTextTheme();
      final bold = appleTextTheme(boldText: true);
      expect(regular.bodyLarge?.fontSize, bold.bodyLarge?.fontSize);
      expect(regular.bodyLarge?.fontWeight, FontWeight.w400);
      expect(bold.bodyLarge?.fontWeight, FontWeight.w600);
      expect(regular.titleMedium?.fontWeight, FontWeight.w600);
      expect(bold.titleMedium?.fontWeight, FontWeight.w700);
      expect(bold.displayLarge?.fontWeight, FontWeight.w700);
    });

    test('semantic text colors stay legible on their system surfaces', () {
      for (final palette in [lightPalette, darkPalette]) {
        expect(
          appleContrastRatio(palette.label, palette.systemGroupedBackground),
          greaterThanOrEqualTo(7.0),
        );
        expect(
          appleContrastRatio(palette.systemBackground, palette.systemBlue),
          greaterThanOrEqualTo(3.0),
        );
      }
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
      expect(material.color, lightPalette.secondarySystemGroupedBackground);
    });
  });
}
