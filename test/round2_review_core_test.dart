import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/bean/widget/video_action_sheet.dart';
import 'package:kazumi/utils/apple_design.dart';

String _readSource(String path) => File(path)
    .readAsStringSync()
    // Strip comments so documentation mentions never satisfy a scan.
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'//.*'), '');

void main() {
  final appleLight = KazumiAppleTheme.build(
    brightness: Brightness.light,
  );

  group('R1 — iOS 26+ native Liquid Glass gate', () {
    test('parses the major version from iOS version strings', () {
      expect(parseIosMajorVersion('Version 26.1 (Build 23B77)'), 26);
      expect(parseIosMajorVersion('iPhone OS 18.5'), 18);
      expect(parseIosMajorVersion('26.0'), 26);
      expect(parseIosMajorVersion('Version 17.4.1'), 17);
      expect(parseIosMajorVersion('unknown'), 0);
    });

    test('native Liquid Glass is unavailable on this non-iOS test host', () {
      expect(isNativeLiquidGlassSupported, isFalse);
      expect(minNativeLiquidGlassIosMajorVersion, 26);
    });

    testWidgets('scope gates native views on enabled/useNativeViews/native',
        (tester) async {
      Future<({bool enabled, bool native})> resolve(
        LiquidGlassScope scope,
      ) async {
        bool? enabled;
        bool? native;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: LiquidGlassScope(
              enabled: scope.enabled,
              useNativeViews: scope.useNativeViews,
              nativeAvailable: scope.nativeAvailable,
              child: Builder(
                builder: (context) {
                  enabled = isLiquidGlassEnabled(context);
                  native = useNativeLiquidGlassViews(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        return (enabled: enabled!, native: native!);
      }

      expect(
        await resolve(const LiquidGlassScope(
          enabled: true,
          useNativeViews: true,
          nativeAvailable: true,
          child: SizedBox(),
        )),
        (enabled: true, native: true),
      );
      // iOS < 26: Liquid Glass styling stays on, native views stay off.
      expect(
        await resolve(const LiquidGlassScope(
          enabled: true,
          useNativeViews: true,
          nativeAvailable: false,
          child: SizedBox(),
        )),
        (enabled: true, native: false),
      );
      // User switched Liquid Glass off.
      expect(
        await resolve(const LiquidGlassScope(
          enabled: false,
          useNativeViews: true,
          nativeAvailable: true,
          child: SizedBox(),
        )),
        (enabled: false, native: false),
      );
      // Scope permits styling but forbids native bridges.
      expect(
        await resolve(const LiquidGlassScope(
          enabled: true,
          useNativeViews: false,
          nativeAvailable: true,
          child: SizedBox(),
        )),
        (enabled: true, native: false),
      );
    });

    testWidgets('defaults stay off on non-iOS hosts without a scope',
        (tester) async {
      bool? enabled;
      bool? native;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              enabled = isLiquidGlassEnabled(context);
              native = useNativeLiquidGlassViews(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(enabled, isFalse);
      expect(native, isFalse);
      expect(isLiquidGlassHostPlatform, isFalse);
    });
  });

  group('R1 — native LiquidGlassSurface clips its body', () {
    Widget nativeScope(Widget child) => LiquidGlassScope(
          enabled: true,
          useNativeViews: true,
          nativeAvailable: true,
          child: MaterialApp(home: Scaffold(body: Center(child: child))),
        );

    testWidgets('clips rectangular glass with ClipRRect of every corner',
        (tester) async {
      const radius = BorderRadius.only(
        topLeft: Radius.circular(32),
        topRight: Radius.circular(32),
      );
      await tester.pumpWidget(nativeScope(
        const LiquidGlassSurface(
          borderRadius: radius,
          child: ColoredBox(color: Colors.red, child: SizedBox(width: 200, height: 120)),
        ),
      ));
      expect(tester.takeException(), isNull);
      final clip = tester.widget<ClipRRect>(
        find.ancestor(
          of: find.byType(ColoredBox),
          matching: find.byType(ClipRRect),
        ).first,
      );
      expect(clip.borderRadius, radius);
    });

    testWidgets('clips circular glass with ClipOval', (tester) async {
      await tester.pumpWidget(nativeScope(
        const LiquidGlassSurface(
          shape: BoxShape.circle,
          child: ColoredBox(color: Colors.blue, child: SizedBox(width: 80, height: 80)),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(
        find.ancestor(
          of: find.byType(ColoredBox),
          matching: find.byType(ClipOval),
        ),
        findsOneWidget,
      );
    });
  });

  group('R1 — LiquidGlassScope is wired into production', () {
    test('AppWidget wraps MaterialApp.router with a scope from ThemeProvider',
        () {
      final app = _readSource('lib/app_widget.dart');
      expect(app.contains('LiquidGlassScope('), isTrue);
      expect(app.contains('isLiquidGlassHostPlatform'), isTrue);
      expect(app.contains('isNativeLiquidGlassSupported'), isTrue);
      expect(app.contains('themeProvider.liquidGlassEnabled'), isTrue);

      final keys = _readSource('lib/services/storage/settings_keys.dart');
      expect(keys.contains('liquidGlassEnabled'), isTrue);
      expect(
        RegExp(r'liquidGlassEnabled\s*=\s*SettingKey<bool>\([^)]*true')
            .hasMatch(keys),
        isTrue,
        reason: 'Liquid Glass defaults to enabled',
      );

      final provider = _readSource('lib/bean/settings/theme_provider.dart');
      expect(provider.contains('liquidGlassEnabled'), isTrue);

      final page = _readSource('lib/pages/settings/theme_settings_page.dart');
      expect(page.contains('Liquid Glass 效果'), isTrue);
    });
  });

  group('new 6 — LiquidGlassCapsuleButton content-driven width', () {
    Widget host(Widget child, {TextScaler? scaler}) => MaterialApp(
          theme: appleLight,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              textScaler: scaler ?? TextScaler.noScaling,
            ),
            child: Scaffold(body: Center(child: child)),
          ),
        );

    testWidgets('Latin labels are measured, not padded by character count',
        (tester) async {
      await tester.pumpWidget(host(
        LiquidGlassCapsuleButton(
          icon: CupertinoIcons.play_fill,
          label: 'Watch now',
          onPressed: () {},
        ),
      ));
      final size = tester.getSize(find.byType(LiquidGlassCapsuleButton));
      // The old length-based heuristic produced 10 * 18 + 72 = 252 pt.
      expect(size.width, lessThan(200));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, 50);
      // The visual pill fills the measured width (no slack).
      expect(
        tester.getSize(find.byType(LiquidGlassSurface)).width,
        size.width,
      );
    });

    testWidgets('long CJK labels wrap inside the available width',
        (tester) async {
      await tester.pumpWidget(host(
        LiquidGlassCapsuleButton(
          icon: CupertinoIcons.play_fill,
          label: '开始观看这部非常非常长的番剧名称',
          onPressed: () {},
        ),
      ));
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(LiquidGlassCapsuleButton));
      expect(size.width, lessThanOrEqualTo(390 - 16));
      final text = tester.widget<Text>(find.textContaining('开始观看'));
      expect(text.maxLines, isNull);
      expect(text.overflow, isNull);

      // At accessibility text sizes the label keeps full scaling: the pill
      // grows taller and wraps rather than clamping the text scale.
      await tester.pumpWidget(host(
        LiquidGlassCapsuleButton(
          icon: CupertinoIcons.play_fill,
          label: '开始观看这部非常非常长的番剧名称',
          onPressed: () {},
        ),
        scaler: const TextScaler.linear(3.0),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final largeSize = tester.getSize(find.byType(LiquidGlassCapsuleButton));
      expect(largeSize.width, lessThanOrEqualTo(390 - 16));
      expect(largeSize.height, greaterThan(50));
      final largeText = tester.widget<Text>(find.textContaining('开始观看'));
      expect(
        MediaQuery.textScalerOf(tester.element(find.textContaining('开始观看')))
            .scale(16),
        closeTo(48, 0.01),
      );
      expect(largeText.maxLines, isNull);
    });

    testWidgets('sfSymbol parameter is gone and call sites cleaned up',
        (tester) async {
      final source = _readSource('lib/bean/widget/liquid_glass.dart');
      final capsule = source.substring(source.indexOf('class LiquidGlassCapsuleButton'));
      expect(capsule.contains('sfSymbol'), isFalse);
      // Tab bar items keep their SF Symbol names for the native UITabBar.
      expect(source.contains('sfSymbols'), isTrue);
    });
  });

  group('R3 — ConnectedButtonGroup', () {
    testWidgets('expanded:false does not stretch inside a bounded height',
        (tester) async {
      var selected = 0;
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: SizedBox(
            height: 600,
            width: 300,
            // A loose bounded height, like a Row cross axis or an Align.
            child: Align(
              alignment: Alignment.topCenter,
              child: ConnectedButtonGroup<int>(
                expanded: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('全部')),
                  ButtonSegment(value: 1, label: Text('在看')),
                ],
                selected: selected,
                onSelected: (value) => selected = value,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final size = tester.getSize(find.byType(ConnectedButtonGroup<int>));
      expect(size.height, 44);
      expect(size.width, lessThan(300));

      // The whole 44 pt target is tappable, including the ring outside the
      // 36 pt visual track.
      final topLeft = tester.getTopLeft(find.byType(ConnectedButtonGroup<int>));
      await tester.tapAt(topLeft + const Offset(20, 1));
      await tester.pumpAndSettle();
      expect(selected, 0, reason: 'tapping the selected first segment is a no-op');

      final second = tester.getTopLeft(find.text('在看'));
      await tester.tapAt(Offset(second.dx + 1, topLeft.dy + 1));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('expanded:true keeps the measured track height inside bounds',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConnectedButtonGroup<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('全部')),
                  ButtonSegment(value: 1, label: Text('在看')),
                ],
                selected: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ));
      final size = tester.getSize(find.byType(ConnectedButtonGroup<int>));
      expect(size.height, 44);
      expect(find.byType(AnimatedPositioned), findsOneWidget);

      // Each segment's tap target is at least 44 pt tall.
      final slot = tester.getSize(find.ancestor(
        of: find.text('在看'),
        matching: find.byType(ConstrainedBox),
      ).first);
      expect(slot.height, greaterThanOrEqualTo(44));
    });

    test('uses KazumiHaptics instead of raw HapticFeedback', () {
      final source = _readSource('lib/bean/widget/connected_button_group.dart');
      expect(source.contains('KazumiHaptics.play(KazumiHaptic.selection)'),
          isTrue);
      expect(source.contains('HapticFeedback.selectionClick'), isFalse);
    });
  });

  group('new 4 — VideoActionSheet', () {
    test('has no dead popWith parameter and keys separators by index', () {
      final source = _readSource('lib/bean/widget/video_action_sheet.dart');
      expect(source.contains('popWith'), isFalse);
      expect(source.contains('i > 0'), isTrue);
      expect(source.contains('action != actions.first'), isFalse);
    });

    testWidgets('separates identical action instances', (tester) async {
      final action = VideoActionSheetAction(
        label: '重复',
        onPressed: () {},
      );
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showVideoActionSheet<void>(
                  context: context,
                  actions: [action, action],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final separators = find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 0.5,
      );
      // One hairline between the two actions (and none before the first).
      expect(separators, findsOneWidget);
    });

    testWidgets('action sheet uses Dynamic Type bodyLarge without clamping',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        // Apply the text scaler above the Navigator so the modal popup route
        // inherits it, like the app-wide MediaQuery on a real device.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(3.0),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showVideoActionSheet<void>(
                  context: context,
                  title: '标题文字',
                  actions: [
                    VideoActionSheetAction(label: '一个相当长的操作选项', onPressed: () {}),
                  ],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('一个相当长的操作选项'));
      // Apple bodyLarge is 17 pt; no hard-coded point size override.
      expect(text.style?.fontSize, 17);
      // Labels wrap instead of being ellipsized, and the 3x text scaler is
      // preserved (no MediaQuery.withClampedTextScaling around the sheet).
      expect(text.maxLines, isNull);
      expect(text.overflow, isNull);
      final scalar = MediaQuery.textScalerOf(
          tester.element(find.text('一个相当长的操作选项')));
      expect(scalar.scale(17), closeTo(51, 0.01));
      // The sheet scrolls vertically so tall content never overflows.
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });

  group('R6/R7 — KazumiAlertDialog platform defaults', () {
    testWidgets('Material branches default to non-scrollable AlertDialog',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const Scaffold(
          body: KazumiAlertDialog(
            title: '标题',
            message: '说明',
            actions: [
              KazumiAlertAction(label: '取消'),
              KazumiAlertAction(
                label: '返回添加',
                isDefault: true,
                autofocus: true,
              ),
            ],
          ),
        ),
      ));
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.scrollable, isFalse);
      final filled = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(filled.autofocus, isTrue);
      final textButton = tester.widget<TextButton>(find.byType(TextButton));
      expect(textButton.autofocus, isFalse);
    });

    testWidgets('Material callers can opt into scrollable and custom width',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const Scaffold(
          body: KazumiAlertDialog(
            title: '标题',
            scrollable: true,
            constraints: BoxConstraints(maxWidth: 560),
            actions: [KazumiAlertAction(label: '好')],
          ),
        ),
      ));
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.scrollable, isTrue);
      expect(dialog.constraints?.maxWidth, 560);
    });

    testWidgets('Apple card still scrolls by default and keeps full scaling',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(3.0),
          ),
          child: Scaffold(
            body: KazumiAlertDialog(
              title: '删除追番记录',
              message: '此操作无法撤销。',
              actions: [KazumiAlertAction(label: '取消')],
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.byKey(KazumiAlertDialog.cardKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(KazumiAlertDialog.cardKey),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      final title = tester.widget<Text>(find.text('删除追番记录'));
      // Apple titleMedium at default size; the accessibility text scaler is
      // passed through unclamped.
      expect(title.style?.fontSize, 17);
      final scalar = MediaQuery.textScalerOf(tester.element(find.text('删除追番记录')));
      expect(scalar.scale(17), closeTo(17 * 3.0, 0.01));
    });

    testWidgets('Apple two-button alert stacks vertically at large text sizes',
        (tester) async {
      Widget alert() => MaterialApp(
            theme: appleLight,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(3.0),
              ),
              child: Scaffold(
                body: KazumiAlertDialog(
                  title: '删除追番记录',
                  message: '此操作无法撤销。',
                  actions: [
                    KazumiAlertAction(label: '取消'),
                    KazumiAlertAction(label: '删除', isDestructive: true),
                  ],
                ),
              ),
            ),
          );
      await tester.pumpWidget(alert());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final cancelTop = tester.getTopLeft(find.text('取消')).dy;
      final deleteTop = tester.getTopLeft(find.text('删除')).dy;
      // Stacked rows: the second action sits below the first instead of
      // sharing a row where narrow columns would truncate the labels.
      expect(deleteTop, greaterThan(cancelTop));
      final cancel = tester.widget<Text>(find.text('取消'));
      expect(cancel.maxLines, isNull);
      expect(cancel.overflow, isNull);
    });

    testWidgets('Apple autofocus activates the focused action with Enter',
        (tester) async {
      var invoked = false;
      await tester.pumpWidget(MaterialApp(
        theme: appleLight,
        home: Scaffold(
          body: KazumiAlertDialog(
            title: '暂不添加规则？',
            actions: [
              KazumiAlertAction(label: '仍然继续', onPressed: () {}),
              KazumiAlertAction(
                label: '返回添加',
                isDefault: true,
                autofocus: true,
                onPressed: () => invoked = true,
              ),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<FocusableActionDetector>(
                find.byType(FocusableActionDetector))
            .where((d) => d.autofocus)
            .length,
        1,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(invoked, isTrue);
    });

    test('Material actions helper matches the dialog buttons', () {
      final source = _readSource('lib/bean/widget/ios_controls.dart');
      expect(source.contains('kazumiMaterialAlertActions'), isTrue);
      expect(source.contains('scrollable ?? false'), isTrue);
      expect(source.contains('(scrollable ?? true)'), isTrue);
    });

    testWidgets('Material alert actions preserve autofocus, destructive and disable',
        (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ));
      final actions = kazumiMaterialAlertActions(captured, const [
        KazumiAlertAction(label: '删除', isDestructive: true, autofocus: true),
        KazumiAlertAction(label: '确定', isDefault: true, enabled: false),
      ]);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: actions),
        ),
      ));
      final textButton = tester.widget<TextButton>(find.byType(TextButton));
      expect(textButton.autofocus, isTrue);
      expect(
        textButton.style?.foregroundColor?.resolve({}),
        Theme.of(tester.element(find.byType(TextButton))).colorScheme.error,
      );
      final filled = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(filled.onPressed, isNull);
      expect(filled.autofocus, isFalse);
    });
  });

  group('new 1 — dead IosSpring API removed', () {
    test('ios_motion.dart no longer exposes IosSpring/_IosSpringCurve', () {
      final source = _readSource('lib/bean/widget/ios_motion.dart');
      expect(source.contains('class IosSpring'), isFalse);
      expect(source.contains('_IosSpringCurve'), isFalse);
      expect(source.contains('IosSpring.'), isFalse);
    });
  });

  group('new 3 — KazumiHaptics.prepare wiring', () {
    test('Dart bridge sends prepare and warm-ups on launch and before play',
        () {
      final haptics = _readSource('lib/utils/haptics.dart');
      expect(haptics.contains("invokeMethod<void>('prepare')"), isTrue);
      expect(haptics.contains('static Future<void> prepare()'), isTrue);
      expect(
        RegExp(r'Future<void> play\([^)]*\) async \{[^}]*prepare\(\)',
                dotAll: true)
            .hasMatch(haptics),
        isTrue,
      );
      final app = _readSource('lib/app_widget.dart');
      expect(app.contains('KazumiHaptics.prepare()'), isTrue);
      final swift = _readSource('ios/Runner/AppDelegate.swift');
      expect(swift.contains('case "prepare":'), isTrue);
      expect(swift.contains('KazumiHaptics.prepare()'), isTrue);
    });
  });

  group('R1 — AppDelegate native fallbacks', () {
    test('no legacy UITabBarAppearance and per-corner mask in fallback', () {
      final swift = _readSource('ios/Runner/AppDelegate.swift');
      expect(swift.contains('configureWithDefaultBackground'), isFalse);
      expect(swift.contains('kazumiRoundedRectPath'), isTrue);
      expect(swift.contains('CAShapeLayer'), isTrue);
      expect(
        swift.contains('effectView.layer.cornerRadius = isCapsule ? bounds.height / 2 : topLeftRadius'),
        isFalse,
      );
    });
  });

  group('new 8 — platform helpers', () {
    test('adaptive bottom sheet uses usesAppleTouchUI for its motion', () {
      final source = _readSource('lib/bean/dialog/adaptive_bottom_sheet.dart');
      expect(source.contains('usesAppleTouchUI(context)'), isTrue);
      expect(source.contains('defaultTargetPlatform == TargetPlatform.iOS'),
          isFalse);
      // Stage 2: sheets no longer use LiquidGlassSurface at all; they are an
      // opaque secondarySystemGroupedBackground surface with 32 pt top radius.
      expect(source.contains('LiquidGlassSurface('), isFalse);
      expect(
          source.contains('palette.secondarySystemGroupedBackground'), isTrue);
    });

    test('floating toolbar keeps its glass in the Flutter scene', () {
      final source = _readSource('lib/bean/widget/floating_toolbar.dart');
      final glass = source.substring(source.indexOf('if (liquidGlass)'));
      expect(glass.contains('useNative: false'), isTrue);
    });

    test('sys_app_bar derives centerTitle from usesAppleDesign', () {
      final source = _readSource('lib/bean/appbar/sys_app_bar.dart');
      expect(source.contains('centerTitle: usesAppleDesign(context)'), isTrue);
      expect(source.contains('centerTitle: Platform.isIOS'), isFalse);
      expect(source.contains('sfSymbol'), isFalse);
    });
  });

  group('R2 — CI and release safety', () {
    test('workflow keeps secrets out of workflow scope and never publishes', () {
      final yaml = File('.github/workflows/ios-liquid-glass.yml')
          .readAsStringSync();
      final lines = yaml.split('\n');
      final jobsIndex = lines.indexWhere((l) => l.trimRight() == 'jobs:');
      expect(jobsIndex, greaterThan(0));
      final header = lines
          .sublist(0, jobsIndex)
          .where((l) => !l.trimLeft().startsWith('#'))
          .join('\n');
      expect(header.contains('secrets.'), isFalse,
          reason: 'no workflow-level secrets env');
      expect(header.contains('env:'), isFalse);
      expect(yaml.contains('softprops/action-gh-release'), isFalse);
      expect(yaml.contains('Publish Private Release'), isFalse);
      expect(yaml.contains('actions/upload-artifact@v4'), isTrue);
      expect(yaml.contains('retention-days: 3'), isTrue);
      expect(yaml.contains("github.repository_owner == 'czcz-cou'"), isTrue);
      expect(yaml.contains('lg-2.5.2'), isFalse);
      expect(yaml.contains('pubspec.yaml'), isTrue);
      expect(yaml.contains('workflow_dispatch:'), isTrue);

      // Secrets only appear inside step-level env blocks of the two steps that
      // need them (credential verification and the release build).
      final secretLines = lines
          .where((l) =>
              l.contains('secrets.') && !l.trimLeft().startsWith('#'))
          .toList();
      expect(secretLines.length, 8);
      final verifyIndex =
          lines.indexWhere((l) => l.contains('- name: Verify API credentials'));
      final buildIndex = lines
          .indexWhere((l) => l.contains('- name: Build iOS release (no codesign)'));
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('secrets.') ||
            lines[i].trimLeft().startsWith('#')) {
          continue;
        }
        expect(
          i > verifyIndex && i < buildIndex || i > buildIndex,
          isTrue,
          reason: 'secrets must not appear before the verify step',
        );
        if (i > verifyIndex && i < buildIndex) {
          expect(i - verifyIndex, lessThan(12));
        }
        if (i > buildIndex) {
          expect(i - buildIndex, lessThan(12));
        }
      }
    });

    test('third-party qoder review workflow is deleted', () {
      expect(File('.github/workflows/qoder-review.yaml').existsSync(), isFalse);
    });

    test('PR workflow still only runs analyze and tests on pull_request', () {
      final yaml = File('.github/workflows/pr.yaml').readAsStringSync();
      expect(yaml.contains('flutter-test:'), isTrue);
      expect(yaml.contains('flutter-analyze:'), isTrue);
      for (final job in [
        'flutter-build-android:',
        'flutter-build-windows:',
        'flutter-build-ios:',
        'flutter-build-macos:',
        'flutter-build-linux-amd64:',
        'flutter-build-linux-arm64:',
      ]) {
        final start = yaml.indexOf(job);
        expect(start, greaterThan(0), reason: job);
        final condition = yaml.substring(start, start + 500);
        expect(condition.contains('github.event_name == \'workflow_dispatch\''),
            isTrue,
            reason: '$job must stay dispatch-only');
      }
    });
  });
}
