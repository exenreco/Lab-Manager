import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'device.dart';
import 'desktop_mode.dart';

const green = Color(0xff49b980),
    surface = Color(0xff232323),
    navigation = Color(0xff121212),
    line = Color(0xff383838);
ThemeData appTheme() => ThemeData(
  brightness: Brightness.dark,
  useMaterial3: true,
  scaffoldBackgroundColor: const Color(0xff1d1d1d),
  colorScheme: const ColorScheme.dark(
    primary: green,
    surface: surface,
    secondary: green,
  ),
  appBarTheme: const AppBarTheme(
    shape: RoundedRectangleBorder(),
    elevation: 0,
    shadowColor: Colors.transparent,
    systemOverlayStyle: SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
    backgroundColor: navigation,
    surfaceTintColor: Colors.transparent,
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: navigation,
    hintStyle: const TextStyle(color: Color(0xff777777)),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  ),
  cardTheme: CardThemeData(
    color: surface,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: line),
    ),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: navigation,
    indicatorColor: Color(0xff264234),
  ),
  dividerTheme: const DividerThemeData(color: line),
);

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 26});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/app-logo.svg',
    width: size,
    height: size,
    semanticsLabel: 'Lab Manager',
  );
}

class Glyph extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const Glyph(
    this.name, {
    super.key,
    this.size = 20,
    this.color = const Color(0xffc5c5c5),
  });
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: size,
    height: size,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
  );
}

class DeviceIcon extends StatelessWidget {
  final Device device;
  final Map<String, dynamic> icons;
  final double size;
  const DeviceIcon(
    this.device, {
    super.key,
    this.icons = const {},
    this.size = 36,
  });
  @override
  Widget build(BuildContext context) {
    final imported = icons[device.data['custom_icon']];
    if (imported is List) {
      return Image.memory(
        Uint8List.fromList(List<int>.from(imported)),
        width: size,
        height: size,
        errorBuilder: (_, _, _) => Glyph('server', size: size),
      );
    }
    return Glyph(
      deviceIcons[device.icon] ?? 'server',
      size: size,
      color: device.icon == 'Server' ? green : null,
    );
  }
}

class StatusDot extends StatelessWidget {
  final bool? online;
  const StatusDot(this.online, {super.key});
  @override
  Widget build(BuildContext context) => Tooltip(
    message: online == null
        ? 'Not checked'
        : online!
        ? 'Online'
        : 'Offline',
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: online == null
            ? Colors.grey
            : online!
            ? green
            : const Color(0xffe66e6e),
      ),
    ),
  );
}

class GlassPanel extends StatelessWidget {
  final Widget child;
  const GlassPanel({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        decoration: BoxDecoration(
          color: navigation.withValues(alpha: .92),
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    ),
  );
}

Future<T?> showPanel<T>(
  BuildContext context,
  Widget child, {
  bool compact = false,
}) {
  if (DesktopMode.of(context)) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close panel',
      barrierColor: Colors.black.withValues(alpha: .4),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, _, _) => compact
          ? Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 52, right: 12, bottom: 12),
                child: Material(
                  color: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (MediaQuery.sizeOf(context).height - 64).clamp(
                        0,
                        560,
                      ),
                      maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 400),
                    ),
                    child: GlassPanel(child: FocusTraversalGroup(child: child)),
                  ),
                ),
              ),
            )
          : Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: surface,
                child: SafeArea(
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width.clamp(0, 520),
                    height: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: FocusTraversalGroup(child: child),
                    ),
                  ),
                ),
              ),
            ),
      transitionBuilder: (context, animation, _, panel) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: panel,
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: surface,
    barrierColor: Colors.black.withValues(alpha: .6),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 360),
            reverseDuration: Duration(milliseconds: 240),
          ),
    builder: (context) => SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .82,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void message(BuildContext context, Object text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text.toString()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String action = 'Continue',
}) async =>
    await showPanel<bool>(
      context,
      SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ) ??
    false;
const avatarNames = ['Alex', 'Sam', 'Jordan', 'Morgan', 'Casey'];

class Avatar extends StatelessWidget {
  final int index;
  const Avatar(this.index, {super.key});
  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: [
      const Color(0xff405c52),
      const Color(0xff4c5069),
      const Color(0xff6b5249),
      const Color(0xff5a4c68),
      const Color(0xff4a606b),
    ][index.clamp(0, 4)],
    child: ClipOval(
      child: SvgPicture.asset(
        'assets/icons/avatar-${index.clamp(0, 4) + 1}.svg',
        width: 40,
        height: 40,
        semanticsLabel: 'Avatar ${index.clamp(0, 4) + 1}',
      ),
    ),
  );
}
