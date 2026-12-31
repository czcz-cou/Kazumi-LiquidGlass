import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/utils/apple_design.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
    seedColor: Colors.green,
  );
  final appleDark = KazumiAppleTheme.build(
    brightness: Brightness.dark,
    seedColor: Colors.green,
  );

  group('C2 — no blur-backed surfaces above live video', () {
    test('player and screenshot surfaces never reference blur or blur sheets',
        () {
      const files = [
        'lib/pages/player/player_item_panel.dart',
        'lib/pages/player/player_screenshot_sheet.dart',
        'lib/pages/player/player_adjustment_hud.dart',
      ];
      for (final path in files) {
        final source = File(path)
            .readAsStringSync()
            // Strip comments: several files document *why* blur is avoided.
            .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
            .replaceAll(RegExp(r'//.*'), '');
        expect(source.contains('CupertinoActionSheet('), isFalse, reason: path);
        expect(source.contains('BackdropFilter'), isFalse, reason: path);
        expect(source.contains('LiquidGlassSurface('), isFalse, reason: path);
      }
      // The collect button drawn in the player overlay disables glass.
      final panel =
          File('lib/pages/player/player_item_panel.dart').readAsStringSync();
      expect(panel.contains('useGlass: false'), isTrue);
    });

    testWidgets('video action sheet is blur-free and honours disabled rows',
        (tester) async {
      String? picked;
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  picked = await showVideoActionSheet<String>(
                    context: context,
                    title: '播放速度',
                    actions: [
                      VideoActionSheetAction(
                        label: '1.0x',
                        onPressed: () => Navigator.of(context).pop('1.0x'),
                      ),
                      VideoActionSheetAction(
                        label: '2.0x',
                        enabled: false,
                        onPressed: () => Navigator.of(context).pop('2.0x'),
                      ),
                      VideoActionSheetAction(
                        label: '3.0x',
                        onPressed: () => Navigator.of(context).pop('3.0x'),
                      ),
                    ],
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byType(CupertinoActionSheet), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('播放速度'), findsOneWidget);

      // A disabled row looks dimmed and does not close the sheet.
      final disabled = tester.widget<Text>(find.text('2.0x'));
      final design = KazumiDesignTokens.of(
        tester.element(find.text('2.0x')),
      );
      expect(disabled.style?.color, design.tertiaryLabel);
      await tester.tap(find.text('2.0x'));
      await tester.pumpAndSettle();
      expect(find.text('播放速度'), findsOneWidget);

      await tester.tap(find.text('3.0x'));
      await tester.pumpAndSettle();
      expect(find.text('播放速度'), findsNothing);
      expect(picked, '3.0x');
    });
  });

  group('C3 — LiquidGlassCapsuleButton', () {
    Widget host(Widget child) => MaterialApp(
          theme: appleLight,
          home: Scaffold(body: Center(child: child)),
        );

    testWidgets('keeps a 44 pt hit target for a 40 pt visual circle',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(
        LiquidGlassCapsuleButton(
          icon: CupertinoIcons.back,
          tooltip: '返回',
          width: 40,
          height: 40,
          onPressed: () => taps++,
        ),
      ));

      final size = tester.getSize(find.byType(LiquidGlassCapsuleButton));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));

      // Tapping the outer 2 pt ring (outside the 40 pt circle) still counts.
      final topLeft = tester.getTopLeft(find.byType(LiquidGlassCapsuleButton));
      await tester.tapAt(topLeft + const Offset(1.5, 1.5));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('exposes one button semantics node with the tooltip label',
        (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      await tester.pumpWidget(host(
        LiquidGlassCapsuleButton(
          icon: CupertinoIcons.search,
          tooltip: '搜索',
          onPressed: () {},
        ),
      ));

      expect(find.bySemanticsLabel('搜索'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('搜索')),
        isSemantics(
          label: '搜索',
          isButton: true,
          hasTapAction: true,
          isEnabled: true,
        ),
      );
      // Only one button annotation is exposed (no duplicated inner semantics).
      final buttonNodes = tester
          .widgetList<Semantics>(find.descendant(
            of: find.byType(LiquidGlassCapsuleButton),
            matching: find.byType(Semantics),
          ))
          .where((s) => s.properties.button == true)
          .length;
      expect(buttonNodes, 1);
      semanticsHandle.dispose();
    });

    testWidgets('long labels ellipsize instead of overflowing', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 150,
                child: LiquidGlassCapsuleButton(
                  icon: CupertinoIcons.play_fill,
                  label: '开始观看非常长的番剧标题',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.textContaining('开始观看'));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });

  group('H1 — SplitListRow uses a single InkWell', () {
    testWidgets('one InkWell with pressed overlay on Apple rows',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SplitListRow(
                first: true,
                onTap: () => taps++,
                child: const SizedBox(
                  width: 80,
                  height: 44,
                  child: Center(child: Text('row-1')),
                ),
              ),
              const SplitListRow(
                last: true,
                child: SizedBox(
                  width: 80,
                  height: 44,
                  child: Center(child: Text('row-2')),
                ),
              ),
            ],
          ),
        ),
      ));

      expect(find.byType(InkWell), findsOneWidget);
      final ink = tester.widget<InkWell>(find.byType(InkWell));
      final pressed =
          ink.overlayColor?.resolve({WidgetState.pressed});
      expect(pressed, isNotNull);
      expect(pressed, isNot(const Color(0x00000000)));

      // The non-last row keeps full width even though its child is narrow.
      final firstRow = tester.getSize(find.byType(SplitListRow).first);
      expect(firstRow.width, tester.view.physicalSize.width /
          tester.view.devicePixelRatio);

      await tester.tap(find.text('row-1'));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('Material rows keep the Material ink', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(),
        home: Scaffold(
          body: SplitListRow(
            first: true,
            last: true,
            onTap: () => taps++,
            child: const ListTile(title: Text('material-row')),
          ),
        ),
      ));
      // Material keeps ListTile's own ink; the adaptive row must not wrap a
      // second broken state in front of it.
      expect(find.byType(ListTile), findsOneWidget);
      await tester.tap(find.text('material-row'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('H4 — Apple theme platform & contrast', () {
    testWidgets('macOS keeps the Apple design but not touch-first behaviour',
        (tester) async {
      late bool apple;
      late bool touch;
      await tester.pumpWidget(MaterialApp(
        theme: appleLight.copyWith(platform: TargetPlatform.macOS),
        home: Builder(builder: (context) {
          apple = usesAppleDesign(context);
          touch = usesAppleTouchUI(context);
          return const SizedBox.shrink();
        }),
      ));
      expect(apple, isTrue);
      expect(touch, isFalse);

      // Unmount to force a fresh Builder with the iOS platform theme.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(MaterialApp(
        theme: appleLight.copyWith(platform: TargetPlatform.iOS),
        home: Builder(builder: (context) {
          apple = usesAppleDesign(context);
          touch = usesAppleTouchUI(context);
          return const SizedBox.shrink();
        }),
      ));
      expect(apple, isTrue);
      expect(touch, isTrue);
    });

    test('accessible accent reaches WCAG AA on light and dark cards', () {
      const accents = [
        AppleSystemColors.systemGreen,
        AppleSystemColors.systemTeal,
        AppleSystemColors.systemYellow,
        AppleSystemColors.systemBlue,
        AppleSystemColors.systemIndigo,
        AppleSystemColors.systemPurple,
        AppleSystemColors.systemPink,
        AppleSystemColors.systemRed,
        AppleSystemColors.systemOrange,
      ];
      for (final accent in accents) {
        final onLight = appleAccessibleAccent(
          accent,
          AppleSystemColors.lightSecondaryGroupedBackground,
        );
        expect(
          appleContrastRatio(
            onLight,
            AppleSystemColors.lightSecondaryGroupedBackground,
          ),
          greaterThanOrEqualTo(4.5),
          reason: '$accent on light card',
        );
        final onDark = appleAccessibleAccent(
          accent,
          AppleSystemColors.darkSecondaryGroupedBackground,
        );
        expect(
          appleContrastRatio(
            onDark,
            AppleSystemColors.darkSecondaryGroupedBackground,
          ),
          greaterThanOrEqualTo(4.5),
          reason: '$accent on dark card',
        );
      }
    });

    test('theme foregrounds resolve to accessible colours for every seed', () {
      const seeds = [
        Colors.green,
        Colors.teal,
        Colors.blue,
        Colors.indigo,
        Colors.purple,
        Colors.pink,
        Colors.red,
        Colors.yellow,
        Colors.orange,
      ];
      for (final theme in [appleLight, appleDark]) {
        for (final seed in seeds) {
          final built =
              KazumiAppleTheme.build(brightness: theme.brightness, seedColor: seed);
          final tokens = built.extension<KazumiDesignTokens>()!;
          final scheme = built.colorScheme;
          // TextButton label on card surfaces.
          final textButton = built.textButtonTheme.style!
              .foregroundColor!
              .resolve({});
          expect(
            appleContrastRatio(textButton!, tokens.cardBackground),
            greaterThanOrEqualTo(4.5),
            reason: '$seed text button (${theme.brightness})',
          );
          // Toolbar glyphs on the grouped background.
          expect(
            appleContrastRatio(
              built.appBarTheme.iconTheme!.color!,
              tokens.groupedBackground,
            ),
            greaterThanOrEqualTo(3.0),
            reason: '$seed app bar icon (${theme.brightness})',
          );
          // Text on tinted containers.
          expect(
            appleContrastRatio(
              scheme.onPrimaryContainer,
              scheme.primaryContainer,
            ),
            greaterThanOrEqualTo(4.5),
            reason: '$seed onPrimaryContainer (${theme.brightness})',
          );
        }
      }
    });
  });

  group('M1 — spring curve and press feedback', () {
    test('spring curve maps normalised t onto the real settle time', () {
      final curve = IosSpring.move.curve;
      expect(curve.transform(0), 0);
      expect(curve.transform(1), 1);
      // No jump at the end: the value is already close to 1 just before t=1.
      expect(curve.transform(0.999), greaterThan(0.97));
      expect(curve.transform(0.5), inInclusiveRange(0.2, 1.0));
    });

    testWidgets('release from a cancelled press when disabled mid-press',
        (tester) async {
      VoidCallback? onTap = () {};
      late StateSetter setHostState;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return IosPressFeedback(
                  onTap: onTap,
                  child: const SizedBox(
                    width: 120,
                    height: 80,
                    child: Text('card'),
                  ),
                );
              },
            ),
          ),
        ),
      ));

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('card')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // Disable the button while the finger is still down.
      setHostState(() => onTap = null);
      await tester.pumpAndSettle();

      final transform = tester.widget<Transform>(
        find
            .ancestor(of: find.text('card'), matching: find.byType(Transform))
            .first,
      );
      expect(transform.transform.storage[0], closeTo(1.0, 0.001));

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
