import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/pages/error/storage_error_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('StorageErrorPage mounts as MaterialApp home with Navigator',
      (tester) async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationSupportDirectory') {
        return '/tmp/kazumi-support';
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(const MaterialApp(home: StorageErrorPage()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('无法初始化本地存储'), findsOneWidget);
    final context = tester.element(find.text('无法初始化本地存储'));
    expect(Navigator.maybeOf(context), isNotNull);
    expect(Overlay.of(context, rootOverlay: true), isNotNull);
  });
}
