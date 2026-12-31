import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/dialog.dart';
import 'package:kazumi/bean/widget/apple_materials.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/system_accessibility.dart';

void main() {
  final appleLight = KazumiAppleTheme.build(brightness: Brightness.light);
  final appleDark = KazumiAppleTheme.build(brightness: Brightness.dark);
  final appleHighContrast = KazumiAppleTheme.build(
    brightness: Brightness.light,
    highContrast: true,
  );

  Widget app({
    ThemeData? theme,
    bool reduceTransparency = false,
    bool highContrast = false,
    required Widget home,
  }) {
    Widget child = MaterialApp(
      theme: theme ?? appleLight,
      builder: highContrast
          ? (context, inner) => MediaQuery(
              data: MediaQuery.of(context).copyWith(highContrast: true),
              child: inner!,
            )
          : null,
      home: home,
    );
    if (reduceTransparency) {
      child = SystemAccessibilityScope(reduceTransparency: true, child: child);
    }
    return child;
  }

  group('AppleMaterialSurface', () {
    testWidgets('regular material blurs 24 pt with 82% grouped fill', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: const Scaffold(
            body: Center(
              child: AppleMaterialSurface(
                child: SizedBox(width: 100, height: 60),
              ),
            ),
          ),
        ),
      );
      final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
      expect((filter.filter as ImageFilter).toString(), contains('24.0'));
      final material = tester.widget<Material>(find.byType(Material).last);
      final design = KazumiDesignTokens.of(
        tester.element(find.byType(AppleMaterialSurface)),
      );
      expect(material.color!.a, closeTo(0.82, 0.01));
      expect(
        material.color!.withValues(alpha: 1.0),
        design.palette.secondarySystemGroupedBackground,
      );
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AppleMaterialSurface),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final shadow = (box.decoration as ShapeDecoration).shadows!.single;
      expect(shadow.blurRadius, AppleMaterialTokens.shadowBlurRadius);
      expect(shadow.offset, const Offset(0, AppleMaterialTokens.shadowOffsetY));
      expect(
        shadow.color.a,
        closeTo(AppleMaterialTokens.shadowAlphaLight, 0.01),
      );
    });

    testWidgets('dark mode uses stronger shadow alpha', (tester) async {
      await tester.pumpWidget(
        app(
          theme: appleDark,
          home: const Scaffold(
            body: Center(
              child: AppleMaterialSurface(child: SizedBox(height: 40)),
            ),
          ),
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(AppleMaterialSurface),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final shadow = (box.decoration as ShapeDecoration).shadows!.single;
      expect(
        shadow.color.a,
        closeTo(AppleMaterialTokens.shadowAlphaDark, 0.01),
      );
    });

    testWidgets('reduce transparency drops blur and shadow for opaque fill', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          reduceTransparency: true,
          home: const Scaffold(
            body: Center(
              child: AppleMaterialSurface(child: SizedBox(height: 40)),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final decorated = find.descendant(
        of: find.byType(AppleMaterialSurface),
        matching: find.byType(DecoratedBox),
      );
      expect(decorated, findsNothing);
      final material = tester.widget<Material>(find.byType(Material).last);
      expect(material.color!.a, 1.0);
    });

    testWidgets('allowBlur: false forces opaque blur-free output', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: const Scaffold(
            body: Center(
              child: AppleMaterialSurface(
                allowBlur: false,
                superellipse: true,
                borderRadius: BorderRadius.all(Radius.circular(28)),
                child: SizedBox(height: 40),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppleMaterialSurface),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
      final material = tester.widget<Material>(find.byType(Material).last);
      expect(material.color!.a, 1.0);
      final shape = material.shape! as RoundedSuperellipseBorder;
      expect(shape.side, BorderSide.none);
    });

    testWidgets(
      'increase contrast drops blur and adds 1.25 pt separator side',
      (tester) async {
        await tester.pumpWidget(
          app(
            theme: appleHighContrast,
            highContrast: true,
            home: const Scaffold(
              body: Center(
                child: AppleMaterialSurface(
                  superellipse: true,
                  borderRadius: BorderRadius.all(Radius.circular(28)),
                  child: SizedBox(height: 40),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(BackdropFilter), findsNothing);
        final material = tester.widget<Material>(find.byType(Material).last);
        expect(material.color!.a, 1.0);
        final shape = material.shape! as RoundedSuperellipseBorder;
        expect(shape.side.width, 1.25);
        expect(shape.side.style, BorderStyle.solid);
        expect(shape.side.color, isNot(Colors.transparent));
        expect(shape.borderRadius, const BorderRadius.all(Radius.circular(28)));
      },
    );
  });

  group('KazumiAlertDialog material', () {
    Future<void> openAlert(
      WidgetTester tester, {
      ThemeData? theme,
      bool reduceTransparency = false,
      bool highContrast = false,
    }) async {
      await tester.pumpWidget(
        app(
          theme: theme,
          reduceTransparency: reduceTransparency,
          highContrast: highContrast,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => KazumiDialog.show<void>(
                    context: context,
                    builder: (_) => const KazumiAlertDialog(
                      title: '提示',
                      message: '确认继续吗？',
                      actions: [KazumiAlertAction(label: '好')],
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('normal Apple alert uses regular blurred material', (
      tester,
    ) async {
      await openAlert(tester);
      expect(find.byKey(KazumiAlertDialog.cardKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(KazumiAlertDialog.cardKey),
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );
      expect(find.byType(AppleMaterialSurface), findsOneWidget);
    });

    testWidgets('reduce transparency falls back to opaque without blur', (
      tester,
    ) async {
      await openAlert(tester, reduceTransparency: true);
      expect(find.byType(BackdropFilter), findsNothing);
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(KazumiAlertDialog.cardKey),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color!.a, 1.0);
    });

    testWidgets('allowBlur: false alert is opaque and blur-free', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => KazumiDialog.show<void>(
                    context: context,
                    builder: (_) => const KazumiAlertDialog(
                      allowBlur: false,
                      title: '提示',
                      message: '播放器上方',
                      actions: [KazumiAlertAction(label: '好')],
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(KazumiAlertDialog.cardKey),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color!.a, 1.0);
    });

    test('player alerts opt out of blur above the video texture', () {
      for (final path in [
        'lib/pages/player/player_item.dart',
        'lib/pages/player/player_item_panel.dart',
        'lib/pages/player/super_resolution_dialog.dart',
      ]) {
        final source = File(path).readAsStringSync();
        expect(source.contains('allowBlur: false'), isTrue, reason: path);
      }
    });

    testWidgets('increase contrast is opaque with a separator outline', (
      tester,
    ) async {
      await openAlert(tester, theme: appleHighContrast, highContrast: true);
      expect(find.byType(BackdropFilter), findsNothing);
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(KazumiAlertDialog.cardKey),
              matching: find.byType(Material),
            )
            .first,
      );
      final shape = material.shape! as RoundedSuperellipseBorder;
      expect(shape.side.width, 1.25);
    });
  });

  group('AdaptiveBottomSheet Apple surface', () {
    Future<void> openSheet(
      WidgetTester tester, {
      ThemeData? theme,
      bool highContrast = false,
      bool withList = true,
      bool configureView = true,
    }) async {
      if (configureView) {
        // Phone viewport: the 32 pt top-only bottom-sheet shape applies to
        // iPhone; iPad uses the centered form-sheet skin tested separately.
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      }
      await tester.pumpWidget(
        app(
          theme: theme,
          highContrast: highContrast,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showAdaptiveBottomSheet<void>(
                    context: context,
                    builder: (_) => withList
                        ? ListView.builder(
                            key: const Key('sheet-list'),
                            itemCount: 40,
                            itemBuilder: (_, i) => SizedBox(
                              height: 56,
                              child: Text('sheet item $i'),
                            ),
                          )
                        : const Text('sheet body'),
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

    testWidgets('uses opaque grouped fill, 32 pt top radius, 36x5 grabber', (
      tester,
    ) async {
      await openSheet(tester);
      final sheetMaterial = tester
          .widgetList<Material>(find.byType(Material))
          .firstWhere((material) {
            final shape = material.shape;
            return shape is RoundedRectangleBorder &&
                shape.borderRadius ==
                    const BorderRadius.vertical(top: Radius.circular(32));
          });
      final design = KazumiDesignTokens.of(
        tester.element(find.byType(Scaffold)),
      );
      expect(
        sheetMaterial.color,
        design.palette.secondarySystemGroupedBackground,
      );
      expect(sheetMaterial.color!.a, 1.0);
      expect(sheetMaterial.clipBehavior, Clip.antiAlias);
      expect(sheetMaterial.elevation, 0);
      expect(
        find.descendant(
          of: find.byType(BottomSheet).hitTestable(),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      // Grabber container: 36 x 5, systemGray3.
      final grabbers = tester
          .widgetList<Container>(find.byType(Container))
          .where(
            (container) =>
                container.constraints?.maxWidth == 36 ||
                container.constraints?.maxHeight == 5,
          );
      expect(grabbers, isNotEmpty);
      final deco = grabbers.first.decoration! as BoxDecoration;
      expect(deco.color, design.palette.systemGray3);
    });

    testWidgets('list still scrolls inside the sheet', (tester) async {
      await openSheet(tester);
      expect(find.text('sheet item 0'), findsOneWidget);
      await tester.drag(
        find.byKey(const Key('sheet-list')),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(const Key('sheet-list')),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(position.pixels, greaterThan(0));
      expect(find.text('sheet item 0'), findsNothing);
    });

    testWidgets('moves above the software keyboard', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await openSheet(tester, withList: false, configureView: false);
      final sheetMaterialFinder = find.byWidgetPredicate((widget) {
        if (widget is! Material) return false;
        final shape = widget.shape;
        return shape is RoundedRectangleBorder &&
            shape.borderRadius ==
                const BorderRadius.vertical(top: Radius.circular(32));
      });
      final rect = tester.getRect(sheetMaterialFinder);
      expect(rect.bottom, lessThanOrEqualTo(844 - 300 + 0.5));
    });

    testWidgets('increase contrast adds a 1.25 pt separator border', (
      tester,
    ) async {
      await openSheet(tester, theme: appleHighContrast, highContrast: true);
      final sheetMaterial = tester
          .widgetList<Material>(find.byType(Material))
          .firstWhere((material) {
            final shape = material.shape;
            return shape is RoundedRectangleBorder &&
                shape.borderRadius ==
                    const BorderRadius.vertical(top: Radius.circular(32));
          });
      final shape = sheetMaterial.shape! as RoundedRectangleBorder;
      expect(shape.side.width, 1.25);
      expect(shape.side.style, BorderStyle.solid);
    });
  });

  group('VideoActionSheet stays opaque and blur-free', () {
    testWidgets('never builds a BackdropFilter above video', (tester) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showVideoActionSheet<void>(
                    context: context,
                    title: '标题',
                    actions: [
                      VideoActionSheetAction(label: '操作一', onPressed: () {}),
                    ],
                  ),
                  child: const Text('open actions'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open actions'));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      final design = KazumiDesignTokens.of(tester.element(find.text('操作一')));
      final surfaces = tester
          .widgetList<Material>(find.byType(Material))
          .where(
            (material) =>
                material.shape is RoundedSuperellipseBorder &&
                material.color ==
                    design.palette.secondarySystemGroupedBackground &&
                material.color!.a == 1.0,
          );
      expect(surfaces, isNotEmpty);
    });
  });

  group('Apple HUD toast', () {
    testWidgets('shows a non-blurred HUD instead of a Material SnackBar', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => KazumiDialog.showToast(
                    message: '已添加规则',
                    context: context,
                  ),
                  child: const Text('toast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toast'));
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('已添加规则'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);

      final design = KazumiDesignTokens.of(tester.element(find.text('已添加规则')));
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('已添加规则'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final shape = (box.decoration as ShapeDecoration).shape as StadiumBorder;
      // Light mode: near-black capsule with systemBackground text.
      expect((box.decoration as ShapeDecoration).color, design.palette.label);
      expect(shape.side, BorderSide.none);
      final text = tester.widget<Text>(find.text('已添加规则'));
      expect(text.style!.color, design.palette.systemBackground);

      // Auto-dismisses after its duration.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('已添加规则'), findsNothing);
    });

    testWidgets('dark mode uses tertiarySystemBackground with 0.5 separator', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          theme: appleDark,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () =>
                      KazumiDialog.showToast(message: '已复制', context: context),
                  child: const Text('toast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toast'));
      await tester.pump();
      final design = KazumiDesignTokens.of(tester.element(find.text('已复制')));
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(of: find.text('已复制'), matching: find.byType(DecoratedBox))
            .first,
      );
      final decoration = box.decoration as ShapeDecoration;
      expect(decoration.color, design.palette.tertiarySystemBackground);
      final stadium = decoration.shape as StadiumBorder;
      expect(stadium.side.width, 0.5);
      final text = tester.widget<Text>(find.text('已复制'));
      expect(text.style!.color, design.palette.label);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
    });

    testWidgets('action button still fires and can replace the toast', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => KazumiDialog.showToast(
                    message: '有可用更新',
                    context: context,
                    showActionButton: true,
                    actionLabel: '全部更新',
                    onActionPressed: () {
                      tapped = true;
                      KazumiDialog.showToast(message: '正在更新', context: context);
                    },
                  ),
                  child: const Text('toast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toast'));
      await tester.pump();
      expect(find.text('有可用更新'), findsOneWidget);
      expect(find.text('全部更新'), findsOneWidget);

      // An actionable toast without an explicit duration stays up 5 seconds,
      // not 2.
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('有可用更新'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('有可用更新'), findsOneWidget);

      await tester.tap(find.text('全部更新'));
      await tester.pump();
      expect(tapped, isTrue);
      expect(find.text('有可用更新'), findsNothing);
      expect(find.text('正在更新'), findsOneWidget);

      // The replacement plain toast still auto-dismisses after 2 seconds.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('正在更新'), findsNothing);
    });

    testWidgets('actionable toast respects an explicit duration', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => KazumiDialog.showToast(
                    message: '带操作',
                    context: context,
                    showActionButton: true,
                    actionLabel: '查看',
                    duration: const Duration(seconds: 1),
                    onActionPressed: () {},
                  ),
                  child: const Text('toast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toast'));
      await tester.pump();
      expect(find.text('带操作'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('带操作'), findsNothing);
    });

    testWidgets('a newer toast replaces the old one without stacking', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    KazumiDialog.showToast(message: '第一条', context: context);
                    KazumiDialog.showToast(message: '第二条', context: context);
                  },
                  child: const Text('toast'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toast'));
      await tester.pump();
      expect(find.text('第一条'), findsNothing);
      expect(find.text('第二条'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
    });

    testWidgets('route pop clears the HUD toast like the SnackBar path', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appleLight,
          navigatorObservers: [KazumiDialog.observer],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (pageContext) => Scaffold(
                        body: Center(
                          child: ElevatedButton(
                            onPressed: () => KazumiDialog.showToast(
                              message: '将随页面关闭',
                              context: pageContext,
                            ),
                            child: const Text('show toast'),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('push'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('show toast'));
      await tester.pump();
      expect(find.text('将随页面关闭'), findsOneWidget);
      Navigator.of(tester.element(find.text('show toast'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('将随页面关闭'), findsNothing);
    });
  });

  group('LiquidGlassTokens stage-two values', () {
    test('blur, fill, border, shadow and clear scrim are converged', () {
      expect(LiquidGlassTokens.regularBlurSigma, 26.0);
      expect(LiquidGlassTokens.clearBlurSigma, 16.0);
      expect(LiquidGlassTokens.hairlineBorderWidth, 0.5);
      expect(LiquidGlassTokens.highContrastBorderWidth, 1.25);
      expect(LiquidGlassTokens.regularFillAlphaLight, 0.72);
      expect(LiquidGlassTokens.regularFillAlphaDark, 0.60);
      expect(LiquidGlassTokens.clearFillAlphaLight, 0.30);
      expect(LiquidGlassTokens.clearFillAlphaDark, 0.26);
      expect(LiquidGlassTokens.clearDimAlpha, 0.35);
      expect(LiquidGlassTokens.shadowAlphaLight, 0.10);
      expect(LiquidGlassTokens.shadowAlphaDark, 0.18);
      expect(LiquidGlassTokens.shadowBlurRadius, 18.0);
      expect(LiquidGlassTokens.shadowOffsetY, 6.0);
      expect(LiquidGlassTokens.sheetTopRadius, 32.0);
      expect(LiquidGlassTokens.grabberWidth, 36.0);
      expect(LiquidGlassTokens.grabberHeight, 5.0);
    });
  });
}
