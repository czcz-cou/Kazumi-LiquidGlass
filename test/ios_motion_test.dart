import 'dart:math' as math;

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
  group('IosSpring', () {
    test('maps damping and response onto a unit-mass SpringDescription', () {
      final description = IosSpring.sheet.description;
      final omega = 2 * math.pi / IosSpring.sheet.response;
      expect(description.mass, 1);
      expect(description.stiffness, closeTo(omega * omega, 1e-6));
      expect(
        description.damping,
        closeTo(
          2 * IosSpring.sheet.damping * math.sqrt(description.stiffness),
          1e-6,
        ),
      );
    });

    test('critically damped springs do not overshoot', () {
      final curve = IosSpring.move.curve;
      expect(curve.transform(0), 0);
      expect(curve.transform(1), 1);
      var maxValue = 0.0;
      for (var i = 0; i <= 1000; i++) {
        maxValue = math.max(maxValue, curve.transform(i / 1000));
      }
      expect(maxValue, lessThanOrEqualTo(1.0001));
    });

    test('the sheet spring overshoots slightly before settling', () {
      final curve = IosSpring.sheet.curve;
      var maxValue = 0.0;
      for (var i = 0; i <= 1000; i++) {
        maxValue = math.max(maxValue, curve.transform(i / 1000));
      }
      expect(maxValue, greaterThan(1.0));
      expect(maxValue, lessThan(1.3));
    });

    test('equal parameters compare equal', () {
      expect(const IosSpring(damping: 1.0, response: 0.4), IosSpring.move);
    });
  });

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
