import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Uses the reported hinge, without changing the app's layout or viewport size.
class FoldPostureBlur extends StatelessWidget {
  final Widget child;
  const FoldPostureBlur({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final features = MediaQuery.displayFeaturesOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        Rect? region;
        final width = constraints.maxWidth, height = constraints.maxHeight;
        for (final feature in features) {
          if (feature.state != ui.DisplayFeatureState.postureHalfOpened ||
              (feature.type != ui.DisplayFeatureType.fold &&
                  feature.type != ui.DisplayFeatureType.hinge)) {
            continue;
          }
          final hinge = feature.bounds;
          if (hinge.width >= width * .8 && hinge.height < height * .5) {
            final top = hinge.bottom.clamp(0.0, height);
            region = Rect.fromLTRB(0, top, width, height);
          } else if (hinge.height >= height * .8 && hinge.width < width * .5) {
            final left = hinge.right.clamp(0.0, width);
            region = Rect.fromLTRB(left, 0, width, height);
          }
          if (region != null) break;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (region != null && !region.isEmpty)
              Positioned.fromRect(
                rect: region,
                child: IgnorePointer(
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: .12),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
