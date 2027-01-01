import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/appbar/kazumi_large_title_bar.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/modules/collect/collect_layout.dart';
import 'package:kazumi/pages/collect/collect_library_view.dart';
import 'package:kazumi/utils/apple_design.dart';

ThemeData get _appleLight =>
    KazumiAppleTheme.build(brightness: Brightness.light);

void main() {
  group('KazumiLargeTitleBar', () {
    testWidgets('expands 34 Bold left and collapses to 17 Semibold centered', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _appleLight,
          home: Scaffold(
            body: CustomScrollView(
              controller: controller,
              slivers: [
                const KazumiLargeTitleBar(title: '追番'),
                const SliverToBoxAdapter(child: SizedBox(height: 1200)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      List<Text> titleTexts() =>
          tester.widgetList<Text>(find.text('追番')).toList(growable: false);

      final initial = titleTexts();
      expect(initial.length, 2);
      final large = initial.firstWhere((t) => t.style?.fontSize == 34);
      expect(large.style?.fontWeight, FontWeight.w700);
      expect(large.textAlign, TextAlign.start);
      final collapsed = initial.firstWhere((t) => t.style?.fontSize == 17);
      expect(collapsed.style?.fontWeight, FontWeight.w600);
      expect(collapsed.maxLines, 1);
      expect(collapsed.overflow, TextOverflow.ellipsis);
      expect(collapsed.textAlign, TextAlign.center);
      // Expanded: large title fully visible, inline title transparent.
      expect(large.style!.color!.a, greaterThan(0.9));
      expect(collapsed.style!.color!.a, lessThan(0.01));

      controller.jumpTo(400);
      await tester.pumpAndSettle();
      final scrolled = titleTexts();
      // The large title is clipped out once the bar has fully collapsed.
      expect(scrolled.where((t) => t.style?.fontSize == 34), isEmpty);
      final collapsedAfter = scrolled.firstWhere(
        (t) => t.style?.fontSize == 17,
      );
      expect(collapsedAfter.style!.color!.a, greaterThan(0.9));
    });

    testWidgets('hides the invisible collapsed title from semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: _appleLight,
          home: const Scaffold(
            body: CustomScrollView(
              slivers: [
                KazumiLargeTitleBar(title: '追番'),
                SliverToBoxAdapter(child: SizedBox(height: 800)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      // Expanded: only the large title is exposed to VoiceOver, not the
      // transparent inline copy.
      expect(find.bySemanticsLabel('追番'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('collect library header stays visible below the large title', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: _appleLight,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(402, 874),
              padding: EdgeInsets.only(top: 59),
              viewPadding: EdgeInsets.only(top: 59),
            ),
            child: Scaffold(
              body: CollectLibraryView(
                leadingSliver: const KazumiLargeTitleBar(title: '追番'),
                entries: const [],
                ratingLabelOf: (_) => null,
                showRating: false,
                layout: CollectLayout.cards,
                onLayoutChanged: (_) {},
                canEdit: (_) => false,
                onOpen: (_) {},
                onChangeType: (_, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final largeTitle = tester
          .widgetList<Text>(find.text('追番'))
          .firstWhere((t) => t.style?.fontSize == 34);
      final titleRect = tester.getRect(find.byWidget(largeTitle));
      final categoryRect = tester.getRect(find.text('全部'));
      expect(categoryRect.top, greaterThan(titleRect.bottom));
      expect(find.byType(SliverOverlapAbsorber), findsNothing);
      expect(find.byType(SliverOverlapInjector), findsNothing);
    });

    testWidgets('follows Dynamic Type and grows the bar without clipping', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: _appleLight,
          home: const Scaffold(
            body: CustomScrollView(
              slivers: [
                KazumiLargeTitleBar(title: '我的追番收藏与观看记录'),
                SliverToBoxAdapter(child: SizedBox(height: 600)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final sliver = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(sliver.toolbarHeight, greaterThan(48));
      expect(sliver.expandedHeight, greaterThan(sliver.toolbarHeight + 64));
      final collapsed = tester
          .widgetList<Text>(find.text('我的追番收藏与观看记录'))
          .firstWhere((t) => t.maxLines == 1);
      expect(collapsed.overflow, TextOverflow.ellipsis);
    });

    testWidgets('expandedContent keeps the info card slot below the title', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _appleLight,
          home: Scaffold(
            body: CustomScrollView(
              controller: controller,
              slivers: [
                KazumiLargeTitleBar(
                  title: '详情页标题',
                  expandedContentHeight: 308,
                  expandedContent: const SizedBox(key: Key('hero')),
                  bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(52),
                    child: SizedBox(key: Key('tabs')),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 800)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final sliver = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(sliver.expandedHeight, greaterThan(48 + 308 + 52));
      expect(find.byKey(const Key('hero')), findsOneWidget);
      // Collapsing must clip the hero slot instead of overflowing the
      // flexible-space column (pinned info-page header).
      controller.jumpTo(350);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('IosPressFeedback touch-down and drag-out', () {
    double scaleOf(WidgetTester tester) {
      final transform = tester.widget<Transform>(
        find
            .ancestor(of: find.text('card'), matching: find.byType(Transform))
            .first,
      );
      return transform.transform.storage[0];
    }

    Color? fillOf(WidgetTester tester) {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('card'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color;
    }

    testWidgets(
      'cancels pressed look when dragged out and restores on return',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: IosPressFeedback(
                  pressedScale: 0.96,
                  pressedFillColor: const Color(0x33000000),
                  pressedBorderRadius: BorderRadius.circular(12),
                  onTap: () => tapped = true,
                  child: const SizedBox(
                    width: 120,
                    height: 80,
                    child: Text('card'),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(scaleOf(tester), 1.0);
        expect(fillOf(tester)!.a, 0);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('card')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 140));
        expect(scaleOf(tester), closeTo(0.96, 0.005));
        expect(fillOf(tester)!.a, greaterThan(0.1));

        // Drag well outside: the pressed highlight disappears and the spring
        // returns to rest.
        await gesture.moveBy(const Offset(220, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(fillOf(tester)!.a, 0);
        expect(scaleOf(tester), closeTo(1.0, 0.01));

        // Drag back inside: the pressed look is restored before lifting.
        await gesture.moveBy(const Offset(-220, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 140));
        expect(fillOf(tester)!.a, greaterThan(0.1));
        expect(scaleOf(tester), closeTo(0.96, 0.005));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(scaleOf(tester), closeTo(1.0, 0.001));
        expect(fillOf(tester)!.a, 0);
        // Moving past the touch slop already cancels the tap.
        expect(tapped, isFalse);
      },
    );

    testWidgets('reduce motion switches fill and scale without animating', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: IosPressFeedback(
                  pressedScale: 0.96,
                  pressedFillColor: const Color(0x33000000),
                  onTap: () {},
                  child: const SizedBox(
                    width: 120,
                    height: 80,
                    child: Text('card'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('card')),
      );
      await tester.pump();
      expect(scaleOf(tester), 0.96);
      expect(fillOf(tester)!.a, greaterThan(0.1));
      await gesture.up();
      await tester.pump();
      expect(scaleOf(tester), 1.0);
      expect(fillOf(tester)!.a, 0);
    });
  });

  group('iPad form sheet vs phone bottom sheet', () {
    ThemeData apple() => _appleLight;

    Future<void> openSheet(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: apple(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showAdaptiveBottomSheet<void>(
                    context: context,
                    builder: (_) => const SizedBox(
                      height: 200,
                      child: Center(child: Text('sheet body')),
                    ),
                  ),
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();
    }

    testWidgets('phone keeps bottom sheet with 32 pt top corners', (
      tester,
    ) async {
      await openSheet(tester, const Size(390, 844));
      final surface = tester.widget<Material>(
        find.byKey(const ValueKey('kazumi-adaptive-sheet-surface')),
      );
      final shape = surface.shape! as RoundedRectangleBorder;
      expect(
        shape.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(32)),
      );
    });

    testWidgets(
      'iPad uses centered form sheet capped at 540 pt with 32 pt corners',
      (tester) async {
        await openSheet(tester, const Size(1024, 1366));
        final surfaceFinder = find.byKey(
          const ValueKey('kazumi-adaptive-sheet-surface'),
        );
        final surface = tester.widget<Material>(surfaceFinder);
        final shape = surface.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(32));
        final rect = tester.getRect(surfaceFinder);
        expect(rect.width, lessThanOrEqualTo(540.5));
        expect(rect.width, greaterThan(400));
        expect(rect.left, greaterThan(0));
        expect(rect.right, lessThan(1024));
        expect(find.text('sheet body'), findsOneWidget);
      },
    );
  });

  group('Stage 4 adaptive breakpoints and motion', () {
    test(
      'Apple landscape sidebar uses inset grouped skin, not NavigationRail',
      () {
        final menu = File('lib/pages/menu/menu.dart').readAsStringSync();
        final sideStart = menu.indexOf('Widget _sideMenu(');
        final sideEnd = menu.indexOf('class _AppleSideMenu');
        final side = menu.substring(sideStart, sideEnd);
        expect(side.contains('_AppleSideMenu'), isTrue);
        expect(
          side.indexOf('_AppleSideMenu'),
          lessThan(side.indexOf('NavigationRail')),
        );
        final appleSide = menu.substring(
          menu.indexOf('class _AppleSideMenu'),
          menu.indexOf('class _AppleSideDestination'),
        );
        expect(appleSide.contains('width: 88'), isTrue);
        expect(appleSide.contains('BorderRadius.circular(20)'), isTrue);
        expect(appleSide.contains('design.cardBackground'), isTrue);
      },
    );

    test(
      'segmented control switches on usesAppleTouchUI and honors reduce motion',
      () {
        final segmented = File(
          'lib/bean/widget/connected_button_group.dart',
        ).readAsStringSync();
        expect(segmented.contains('usesAppleTouchUI(context)'), isTrue);
        expect(segmented.contains('disableAnimationsOf(context)'), isTrue);
        final constants = File('lib/utils/constants.dart').readAsStringSync();
        expect(
          constants.contains('ReduceMotionPageTransitionsBuilder'),
          isTrue,
        );
        final popular = File(
          'lib/pages/popular/popular_page.dart',
        ).readAsStringSync();
        expect(popular.contains('scrollController.jumpTo(0)'), isTrue);
      },
    );
  });

  group('Stage 4 haptic call table', () {
    test('only tab/segmented selection and collect success/light remain', () {
      final allowed = <String>{
        'lib/bean/widget/connected_button_group.dart',
        'lib/bean/widget/liquid_glass.dart',
        'lib/pages/download/download_episode_sheet.dart',
        'lib/pages/history/history_list_view.dart',
        'lib/pages/menu/menu.dart',
        'lib/bean/widget/collect_button.dart',
      };
      final found = <String>{};
      final hapticFiles = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        if (source.contains('KazumiHaptics.play(') ||
            source.contains('KazumiHaptic.')) {
          final path = entity.path.replaceAll('\\', '/');
          if (path == 'lib/utils/haptics.dart') continue;
          hapticFiles.add(path);
          if (source.contains('KazumiHaptics.play(')) found.add(path);
        }
      }
      expect(
        found.difference(allowed),
        isEmpty,
        reason: 'Unexpected haptic call sites: $found',
      );
      // Regular buttons, alerts, action sheets and toasts never play haptics.
      for (final path in [
        'lib/bean/widget/ios_controls.dart',
        'lib/bean/widget/video_action_sheet.dart',
        'lib/bean/widget/fab_menu.dart',
        'lib/bean/widget/liquid_glass.dart',
        'lib/bean/dialog/dialog_helper.dart',
      ]) {
        final source = File(path).readAsStringSync();
        if (path == 'lib/bean/widget/liquid_glass.dart') {
          expect(source.contains('KazumiHaptic.success'), isFalse);
          expect(source.contains('KazumiHaptic.light'), isFalse);
        } else {
          expect(source.contains('KazumiHaptics.play'), isFalse, reason: path);
        }
      }
      expect(hapticFiles.toSet().difference(allowed), isEmpty);
    });
  });
}
