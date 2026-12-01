import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/fold_posture_blur.dart';

void main() {
  testWidgets(
    'Half-open hinge blurs the lower/right pane without resizing content',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var taps = 0;
      Future<void> show(ui.DisplayFeatureState state, Rect bounds) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(800, 600),
                displayFeatures: [
                  ui.DisplayFeature(
                    bounds: bounds,
                    type: ui.DisplayFeatureType.fold,
                    state: state,
                  ),
                ],
              ),
              child: FoldPostureBlur(
                child: SizedBox.expand(
                  key: const ValueKey('content'),
                  child: Center(
                    child: TextButton(
                      onPressed: () => taps++,
                      child: const Text('Action'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      await show(
        ui.DisplayFeatureState.postureHalfOpened,
        const Rect.fromLTWH(0, 300, 800, 0),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('content'))),
        const Size(800, 600),
      );
      expect(
        tester.getRect(find.byType(BackdropFilter)),
        const Rect.fromLTWH(0, 300, 800, 300),
      );
      await tester.tap(find.text('Action'));
      expect(taps, 1);
      await show(
        ui.DisplayFeatureState.postureHalfOpened,
        const Rect.fromLTWH(400, 0, 0, 600),
      );
      expect(
        tester.getRect(find.byType(BackdropFilter)),
        const Rect.fromLTWH(400, 0, 400, 600),
      );
      await show(
        ui.DisplayFeatureState.postureFlat,
        const Rect.fromLTWH(400, 0, 0, 600),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('content'))),
        const Size(800, 600),
      );
    },
  );
}
