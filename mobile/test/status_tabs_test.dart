import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/status_tabs.dart';

void main() {
  test('Moving bridge stays clear of the collection card round corners', () {
    for (final width in [264.0, 288.0, 600.0]) {
      for (final position in [0.0, .25, .5, 1.0, 1.5, 2.0]) {
        final path = statusTabBridgePath(Size(width, 70), position);
        // Preserve the original symmetric 84px flare at every tab position.
        expect(path.getBounds().width, closeTo(84, .001));
        for (final x in [0.0, 4.0, 12.0, 20.0]) {
          expect(
            path.contains(Offset(x, 69.9)),
            isFalse,
            reason:
                'Bridge overlaps left corner at width $width, tab $position',
          );
          expect(
            path.contains(Offset(width - x, 69.9)),
            isFalse,
            reason:
                'Bridge overlaps right corner at width $width, tab $position',
          );
        }
      }
    }
  });
}
