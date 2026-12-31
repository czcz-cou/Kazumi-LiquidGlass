import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/system_accessibility.dart';

void main() {
  group('LiquidGlassScope', () {
    testWidgets('exposes enabled and native platform view flags',
        (tester) async {
      bool? enabled;
      bool? useNative;

      await tester.pumpWidget(
        LiquidGlassScope(
          enabled: true,
          useNativeViews: true,
          child: Builder(
            builder: (context) {
              enabled = isLiquidGlassEnabled(context);
              useNative = useNativeLiquidGlassViews(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(enabled, isTrue);
      expect(useNative, isTrue);
    });
  });

  group('LiquidGlassSurface', () {
    testWidgets('uses BackdropFilter in fallback standard contrast mode',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiquidGlassSurface(
              child: Text('Glass'),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('Glass'), findsOneWidget);
    });

    testWidgets(
        'falls back to opaque surface without BackdropFilter in high contrast',
        (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: MaterialApp(
            home: Scaffold(
              body: LiquidGlassSurface(
                child: Text('Opaque Fallback'),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Opaque Fallback'), findsOneWidget);
    });

    testWidgets('applies 35% dimming layer for clear glass over bright media',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiquidGlassSurface(
              variant: LiquidGlassVariant.clear,
              dimBrightBackground: true,
              child: Text('Overlay'),
            ),
          ),
        ),
      );

      final coloredBox = tester.widget<ColoredBox>(
        find.ancestor(
          of: find.text('Overlay'),
          matching: find.byType(ColoredBox),
        ).first,
      );
      expect(coloredBox.color.a, closeTo(0.35, 0.01));
    });
  });

  group('LiquidGlassTabBar', () {
    const items = <LiquidGlassTabItem>[
      LiquidGlassTabItem(
        icon: CupertinoIcons.house,
        selectedIcon: CupertinoIcons.house_fill,
        sfSymbol: 'house.fill',
        label: '推荐',
      ),
      LiquidGlassTabItem(
        icon: CupertinoIcons.calendar,
        selectedIcon: CupertinoIcons.calendar,
        sfSymbol: 'calendar',
        label: '时间表',
      ),
      LiquidGlassTabItem(
        icon: CupertinoIcons.heart,
        selectedIcon: CupertinoIcons.heart_fill,
        sfSymbol: 'heart.fill',
        label: '追番',
      ),
      LiquidGlassTabItem(
        icon: CupertinoIcons.person,
        selectedIcon: CupertinoIcons.person_fill,
        sfSymbol: 'person.fill',
        label: '我的',
      ),
    ];

    testWidgets('renders labels, reports taps, and honors 44pt target minimum',
        (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              bottomNavigationBar: LiquidGlassTabBar(
                items: items,
                selectedIndex: selected,
                onDestinationSelected: (index) =>
                    setState(() => selected = index),
              ),
            ),
          ),
        ),
      );

      for (final item in items) {
        expect(find.text(item.label), findsOneWidget);
      }

      final tabTarget = tester.getSize(
        find.ancestor(
          of: find.text('时间表'),
          matching: find.byType(GestureDetector),
        ),
      );
      expect(tabTarget.width, greaterThanOrEqualTo(44));
      expect(tabTarget.height, greaterThanOrEqualTo(44));
      expect(find.bySemanticsLabel('推荐'), findsOneWidget);

      await tester.tap(find.text('追番'));
      await tester.pumpAndSettle();
      expect(selected, 2);
    });

    testWidgets('switches immediately when animations are disabled',
        (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                bottomNavigationBar: LiquidGlassTabBar(
                  items: items,
                  selectedIndex: selected,
                  onDestinationSelected: (index) =>
                      setState(() => selected = index),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('我的'));
      await tester.pump();
      expect(selected, 3);
    });
  });

  group('LiquidGlassCapsuleButton', () {
    testWidgets('invokes callback and exposes tooltip label', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiquidGlassCapsuleButton(
              tooltip: '开始观看',
              prominent: true,
              icon: Icons.play_arrow_rounded,
              label: '开始观看',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('开始观看'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets(
        'stays in the Flutter scene instead of spawning a UIKit button view',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LiquidGlassScope(
            enabled: true,
            useNativeViews: true,
            child: Scaffold(
              body: LiquidGlassCapsuleButton(
                tooltip: '更多操作',
                icon: CupertinoIcons.ellipsis,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsWidgets);
    });
  });

  group('KazumiNavBarBackground', () {
    Widget buildBar({Brightness brightness = Brightness.light}) {
      return MaterialApp(
        theme: KazumiAppleTheme.build(brightness: brightness),
        home: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            flexibleSpace: const KazumiNavBarBackground(),
          ),
          body: ListView.builder(
            itemCount: 60,
            itemBuilder: (_, index) => SizedBox(height: 60, child: Text('row $index')),
          ),
        ),
      );
    }

    Finder barDescendant(Finder matching) => find.descendant(
          of: find.byType(KazumiNavBarBackground),
          matching: matching,
        );

    testWidgets('is fully transparent at rest', (tester) async {
      await tester.pumpWidget(buildBar());
      expect(barDescendant(find.byType(BackdropFilter)), findsNothing);
      expect(barDescendant(find.byType(DecoratedBox)), findsNothing);
    });

    testWidgets('shows blurred glass with hairline separator after scrolling',
        (tester) async {
      await tester.pumpWidget(buildBar());
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();

      final filter = tester.widget<BackdropFilter>(
        barDescendant(find.byType(BackdropFilter)),
      );
      final blur = filter.filter as ImageFilter;
      expect(blur.toString(), contains('26.0'));

      final colored = tester.widgetList<ColoredBox>(
        barDescendant(find.byType(ColoredBox)),
      ).toList();
      // Fill uses secondarySystemGroupedBackground at 72% alpha in light mode.
      final fill = colored.first.color;
      expect(fill.a, closeTo(0.72, 0.01));
      // Bottom hairline separator at 50% alpha.
      expect(colored.last.color.a, closeTo(0.5, 0.01));
    });

    testWidgets('reverts to transparent when scrolled back to the top',
        (tester) async {
      await tester.pumpWidget(buildBar());
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
      expect(barDescendant(find.byType(BackdropFilter)), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 800));
      await tester.pump();
      expect(barDescendant(find.byType(BackdropFilter)), findsNothing);
    });

    testWidgets('reduce transparency uses opaque systemBackground without blur',
        (tester) async {
      await tester.pumpWidget(
        SystemAccessibilityScope(
          reduceTransparency: true,
          child: buildBar(),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
      expect(barDescendant(find.byType(BackdropFilter)), findsNothing);
      final colors = tester
          .widgetList<ColoredBox>(barDescendant(find.byType(ColoredBox)))
          .toList();
      final design = KazumiDesignTokens.of(
        tester.element(find.byType(KazumiNavBarBackground)),
      );
      expect(colors.first.color, design.palette.systemBackground);
    });

    testWidgets('high contrast uses opaque background and 1.25 separator',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KazumiAppleTheme.build(
            brightness: Brightness.light,
            highContrast: true,
          ),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(highContrast: true),
              child: Scaffold(
                extendBodyBehindAppBar: true,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  flexibleSpace: const KazumiNavBarBackground(),
                ),
                body: ListView.builder(
                  itemCount: 60,
                  itemBuilder: (_, index) =>
                      SizedBox(height: 60, child: Text('row $index')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
      expect(barDescendant(find.byType(BackdropFilter)), findsNothing);
      final sizes = tester
          .widgetList<SizedBox>(barDescendant(find.byType(SizedBox)))
          .where((box) => box.height == 1.25);
      expect(sizes, hasLength(1));
    });
  });
}
