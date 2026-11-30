import 'package:flutter/material.dart';

import 'ui.dart';

/// Floating glass tabs join the collection surface with an animated soft neck.
class DeviceStatusTabs extends StatelessWidget {
  final int selected;
  final List<int> counts;
  final ValueChanged<int> onSelected;
  const DeviceStatusTabs({
    super.key,
    required this.selected,
    required this.counts,
    required this.onSelected,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 70,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: selected.toDouble()),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
      builder: (context, position, _) => CustomPaint(
        painter: _TabBridge(position),
        child: Align(
          alignment: Alignment.topLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Semantics(
                    selected: i == selected,
                    child: Tooltip(
                      message:
                          '${['All devices', 'Online', 'Offline'][i]} (${counts[i]})',
                      child: InkWell(
                        onTap: () => onSelected(i),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: i == selected
                                ? Colors.transparent
                                : Colors.white.withValues(alpha: .04),
                            border: Border.all(
                              color: i == selected ? green : line,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Glyph(
                                ['server', 'wifi', 'wifi-off'][i],
                                size: 22,
                                color: i == selected ? green : Colors.grey,
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${counts[i]}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: i == selected
                                          ? green
                                          : Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TabBridge extends CustomPainter {
  final double position;
  _TabBridge(this.position);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final center = 32 + position * 64;
    final rect = Rect.fromCenter(
      center: Offset(center, 26),
      width: 48,
      height: 48,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()..color = surface,
    );
    canvas.drawPath(
      statusTabBridgePath(size, position),
      Paint()..color = surface,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TabBridge old) => position != old.position;
}

/// Shape joins the flat part of the collection card, clear of its round corners.
Path statusTabBridgePath(Size size, double position) {
  final center = 32 + position * 64;
  final inset = (size.width / 2).clamp(0.0, 26.0);
  double boundedX(double x) => x.clamp(inset, size.width - inset);
  return Path()
    ..moveTo(center - 16, 44)
    ..cubicTo(
      boundedX(center - 14),
      66,
      boundedX(center - 32),
      70,
      boundedX(center - 42),
      70,
    )
    ..lineTo(boundedX(center + 42), 70)
    ..cubicTo(
      boundedX(center + 32),
      70,
      boundedX(center + 14),
      66,
      boundedX(center + 16),
      44,
    )
    ..close();
}
