import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui.dart';

Future<bool> detectDesktopAndroid() async {
  try {
    return await const MethodChannel('lab_manager/platform')
            .invokeMethod<bool>('isDesktop') ??
        false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

class DesktopMode extends InheritedWidget {
  final bool enabled;
  const DesktopMode({super.key, required this.enabled, required super.child});
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopMode>()?.enabled ??
      false;
  @override
  bool updateShouldNotify(DesktopMode oldWidget) =>
      enabled != oldWidget.enabled;
}

class DesktopSidebar extends StatefulWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  final List<GlobalKey> destinationKeys;
  const DesktopSidebar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.destinationKeys,
  });
  @override
  State<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<DesktopSidebar> {
  bool _hover = false, _pinned = false;
  @override
  Widget build(BuildContext context) {
    final expanded =
        (_hover || _pinned) && MediaQuery.sizeOf(context).width >= 760;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        width: expanded ? 220 : 64,
        color: navigation,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: 220,
            maxWidth: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        child: IconButton(
                          tooltip: 'Pin Sidebar',
                          onPressed: () => setState(() => _pinned = !_pinned),
                          icon: Glyph(_pinned ? 'pin' : 'pin-off'),
                        ),
                      ),
                      if (expanded)
                        const Text(
                          'Pin Sidebar',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const SizedBox(
                      width: 64,
                      child: Center(child: AppLogo(size: 34)),
                    ),
                    if (expanded)
                      const Text('Lab Manager', style: TextStyle(fontSize: 18, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 34),
                for (var i = 0; i < 4; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 3 ? 36 : 4),
                    child: InkWell(
                      key: widget.destinationKeys[i],
                      onTap: () => widget.onSelected(i),
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Center(
                                child: Glyph(
                                  [
                                    'server',
                                    'activity',
                                    'terminal',
                                    'settings',
                                  ][i],
                                  color: widget.selected == i
                                      ? green
                                      : Colors.grey,
                                ),
                              ),
                            ),
                            if (expanded)
                              Text(
                                [
                                  'Devices',
                                  'Monitoring',
                                  'Terminals',
                                  'Settings',
                                ][i],
                                style: TextStyle(
                                  fontSize: 14,
                                  color: widget.selected == i
                                      ? green
                                      : Colors.grey,
                                ),
                              ),
                          ],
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
}
