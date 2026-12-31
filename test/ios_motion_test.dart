import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';

double _currentScale(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find
        .ancestor(of: find.text('card'), matching: find.byType(Transform))
        .first,
  );
  // Matrices from Transform.scale are diagonal, so the x scale lives in
  // storage[0]. (Matrix4.getMaxScaleOnAxis is not reliable here on the
  // vector_math build bundled with this Flutter SDK.)
  return transform.transform.storage[0];
}

void main() {
  group('IosPressFeedback', () {
    testWidgets('scales down on press and springs back after release', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: IosPressFeedback(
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

      expect(_currentScale(tester), 1.0);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('card')),
      );
      // Raw pointer events start the press on touch-down, before the
      // TapGestureRecognizer 100 ms deadline.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(_currentScale(tester), lessThan(1.0));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_currentScale(tester), closeTo(0.97, 0.001));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(_currentScale(tester), closeTo(1.0, 0.001));
      expect(tapped, isTrue);
    });

    testWidgets('honors reduce motion', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: IosPressFeedback(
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
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('card')),
      );
      // The scale snaps to the pressed value on the very first frame (no
      // 100 ms tween), and stays there while the finger rests.
      await tester.pump();
      expect(_currentScale(tester), 0.97);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_currentScale(tester), 0.97);

      await gesture.up();
      await tester.pump();
      expect(_currentScale(tester), 1.0);
      expect(tapped, isTrue);
    });
  });
}
