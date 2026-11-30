import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ui.dart';

class GuidedTour extends ChangeNotifier {
  final search = GlobalKey(),
      view = GlobalKey(),
      add = GlobalKey(),
      profile = GlobalKey();
  final navigation = List.generate(4, (_) => GlobalKey());
  int step = 0;
  bool active = false, suspended = false;
  VoidCallback? onFinished;
  ValueChanged<int>? onStepChanged;
  static const actions = [
    'search',
    'view',
    'add',
    'monitoring',
    'terminal',
    'settings',
    'profile',
  ];
  static const titles = [
    'Find a device',
    'Switch your view',
    'Add a device',
    'Check device health',
    'Open terminals',
    'Open Settings',
    'Your account',
  ];
  static const instructions = [
    'Type a name, IP, group or tag in the actual search field to try it.',
    'Tap the view button to switch between the list and grid layouts.',
    'Tap Add Device to explore the form. You can save your own device or cancel to continue; the guide never adds sample devices.',
    'Tap Monitoring. Select a saved device there to see web and SSH availability while the app is open.',
    'Tap Terminals. Open SSH from a device’s actions when you are ready to connect; credentials and host-key confirmation are required.',
    'Tap Settings for backups, desktop QR transfer, and Enable Biometric Sign-in under Security.',
    'Tap your avatar to see Sign out and Remove account. Choose your portrait during registration. Replay this guide from the route icon in Help.',
  ];
  GlobalKey get target => switch (step) {
    0 => search,
    1 => view,
    2 => add,
    3 => navigation[1],
    4 => navigation[2],
    5 => navigation[3],
    _ => profile,
  };
  String get action => actions[step];
  void start() {
    step = 0;
    active = true;
    suspended = false;
    notifyListeners();
  }

  bool expects(String action) => active && !suspended && this.action == action;
  void pause() {
    suspended = true;
    notifyListeners();
  }

  void resume() {
    suspended = false;
    notifyListeners();
  }

  void accept(String action) {
    if (!expects(action)) return;
    next();
  }

  void previous() {
    if (!active || suspended || step == 0) return;
    step--;
    onStepChanged?.call(step);
    notifyListeners();
  }

  void next() {
    if (!active || suspended) return;
    if (step == actions.length - 1) {
      finish();
      return;
    }
    step++;
    onStepChanged?.call(step);
    notifyListeners();
  }

  void finish() {
    active = false;
    suspended = false;
    notifyListeners();
    onFinished?.call();
  }
}

/// Highlights real controls, leaving the highlighted region interactive.
class TourOverlay extends StatefulWidget {
  final GuidedTour tour;
  const TourOverlay({super.key, required this.tour});
  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> {
  final _root = GlobalKey();
  Rect? _target;
  bool _scheduled = false;
  void _measure() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final target = widget.tour.target.currentContext?.findRenderObject();
      final root = _root.currentContext?.findRenderObject();
      Rect? next;
      if (target is RenderBox &&
          root is RenderBox &&
          target.attached &&
          target.hasSize) {
        next =
            root.globalToLocal(target.localToGlobal(Offset.zero)) & target.size;
      }
      if (next != _target) setState(() => _target = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    return LayoutBuilder(
      key: _root,
      builder: (context, constraints) {
        final size = constraints.biggest;
        final hole = _target?.inflate(5).intersect(Offset.zero & size);
        final below = hole == null || hole.center.dy < size.height * .48;
        final bubbleTop = below
            ? math.min((hole?.bottom ?? 64) + 16, size.height - 325)
            : math.max(24.0, hole.top - 310);
        Widget block(Rect rect) => Positioned.fromRect(
          rect: rect,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
          ),
        );
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _Spotlight(hole)),
              ),
            ),
            if (hole != null) ...[
              block(
                Rect.fromLTRB(0, 0, size.width, hole.top.clamp(0, size.height)),
              ),
              block(
                Rect.fromLTRB(
                  0,
                  hole.bottom.clamp(0, size.height),
                  size.width,
                  size.height,
                ),
              ),
              block(
                Rect.fromLTRB(
                  0,
                  hole.top,
                  hole.left.clamp(0, size.width),
                  hole.bottom,
                ),
              ),
              block(
                Rect.fromLTRB(
                  hole.right.clamp(0, size.width),
                  hole.top,
                  size.width,
                  hole.bottom,
                ),
              ),
            ],
            Positioned(
              left: 16,
              right: 16,
              top: math.max(16, bubbleTop),
              child: Align(
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 400,
                    maxHeight: math.min(300, size.height * .55),
                  ),
                  child: Material(
                    color: surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: green),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                        child: Semantics(
                          liveRegion: true,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Step ${widget.tour.step + 1} of ${GuidedTour.actions.length}',
                                style: const TextStyle(
                                  color: green,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                GuidedTour.titles[widget.tour.step],
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                GuidedTour.instructions[widget.tour.step],
                                style: const TextStyle(
                                  color: Colors.grey,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton(
                                    onPressed: widget.tour.step == 0
                                        ? null
                                        : widget.tour.previous,
                                    child: const Text('Previous'),
                                  ),
                                  FilledButton(
                                    onPressed: widget.tour.next,
                                    child: Text(
                                      widget.tour.step ==
                                              GuidedTour.actions.length - 1
                                          ? 'Finish'
                                          : 'Next',
                                    ),
                                  ),
                                ],
                              ),
                              TextButton(
                                onPressed: widget.tour.finish,
                                child: const Text('Skip walkthrough'),
                              ),
                            ],
                          ),
                        ),
                      ),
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

class _Spotlight extends CustomPainter {
  final Rect? target;
  _Spotlight(this.target);
  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (target != null) {
      mask.addRRect(
        RRect.fromRectAndRadius(target!, const Radius.circular(14)),
      );
    }
    canvas.drawPath(mask, Paint()..color = Colors.black.withValues(alpha: .68));
    if (target != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(target!, const Radius.circular(14)),
        Paint()
          ..color = green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Spotlight old) => target != old.target;
}
