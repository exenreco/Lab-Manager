import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'auth_page.dart';
import 'device.dart';
import 'desktop_mode.dart';
import 'device_editor.dart';
import 'devices_page.dart';
import 'health.dart';
import 'launch_screen.dart';
import 'host_metrics.dart';
import 'monitoring_page.dart';
import 'mobile_footer.dart';
import 'scan_page.dart';
import 'settings_page.dart';
import 'terminal_page.dart';
import 'transfer.dart';
import 'ui.dart';
import 'ads.dart';
import 'fold_posture_blur.dart';
import 'purchases.dart';
import 'vault.dart';
import 'profile_panel.dart';
import 'walkthrough.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Lab Manager',
    ], await rootBundle.loadString('assets/LICENSE.txt'));
    for (final name in [
      'LUCIDE-LICENSE',
      'SIMPLE-ICONS-LICENSE',
      'DASHBOARD-ICONS-LICENSE',
    ]) {
      yield LicenseEntryWithLineBreaks([
        'Lab Manager device icons · $name',
      ], await rootBundle.loadString('assets/icons/$name'));
    }
  });
  final desktop = await detectDesktopAndroid();
  runApp(LabManagerMobile(desktop: desktop));
}

class LabManagerMobile extends StatefulWidget {
  final LocalVault? vault;
  final bool desktop;
  const LabManagerMobile({super.key, this.vault, this.desktop = false});
  @override
  State<LabManagerMobile> createState() => _LabManagerMobileState();
}

class _LabManagerMobileState extends State<LabManagerMobile> {
  late final LocalVault vault = widget.vault ?? LocalVault();
  String? _error;
  @override
  void initState() {
    super.initState();
    vault.addListener(_changed);
    _load();
    if (supportsGoPro) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(PurchasesController.goPro.start());
      });
    }
    if (AdsController.supported) {
      PurchasesController.instance.addListener(_purchaseChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await PurchasesController.instance.start();
        if (!mounted) return;
        _purchaseChanged();
        await AdsController.instance.start();
      });
    }
  }

  void _purchaseChanged() => AdsController.instance.setRemoved(
    PurchasesController.instance.owned || vault.reviewerAccess,
  );

  void _changed() {
    if (AdsController.supported) _purchaseChanged();
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      await vault.load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    vault.removeListener(_changed);
    PurchasesController.instance.removeListener(_purchaseChanged);
    if (widget.vault == null) vault.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lab Manager',
    debugShowCheckedModeBanner: false,
    builder: (context, child) => DesktopMode(
      enabled: widget.desktop,
      child: FoldPostureBlur(child: child ?? const SizedBox.shrink()),
    ),
    theme: appTheme(),
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      overscroll: false,
      physics: const ClampingScrollPhysics(),
    ),
    home: _error != null
        ? Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Glyph('shield', size: 44),
                    const SizedBox(height: 20),
                    const Text('Your encrypted data was preserved.'),
                    const SizedBox(height: 10),
                    Text(_error!),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _load();
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          )
        : !vault.ready
        ? const MobileLaunchScreen()
        : vault.username == null
        ? AuthPage(vault)
        : Workspace(vault, key: ValueKey(vault.username)),
  );
}

class Notice {
  final String text;
  final DateTime time = DateTime.now();
  Notice(this.text);
}

class Workspace extends StatefulWidget {
  final LocalVault vault;
  const Workspace(this.vault, {super.key});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  late final HostMetricsCollector hostMetrics = HostMetricsCollector(
    widget.vault,
  );
  late final HealthMonitor health = HealthMonitor(
    () => widget.vault.devices,
    collect: hostMetrics.collect,
    cancelCollectors: hostMetrics.cancel,
  );
  late final TerminalHub terminals = TerminalHub(widget.vault);
  final notices = ValueNotifier<List<Notice>>([]);
  int _page = 0;
  bool _foreground = true;
  final _tour = GuidedTour();
  static const titles = ['Devices', 'Monitoring', 'Terminals', 'Settings'];
  static const glyphs = ['server', 'activity', 'terminal', 'settings'];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tour.onStepChanged = (step) {
      if (mounted && step <= 2 && _page != 0) {
        setState(() => _page = 0);
      }
    };
    _tour.onFinished = () {
      if (mounted) {
        unawaited(
          widget.vault.completeWalkthrough().catchError((Object error) {
            if (mounted) message(context, error);
          }),
        );
      }
    };
    health.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted && widget.vault.needsWalkthrough) unawaited(walkthrough());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tour.dispose();
    health.dispose();
    terminals.dispose();
    notices.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_foreground) {
        _foreground = true;
        health.setPaused(false);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      health.setPaused(true);
      for (final tab in terminals.tabs) {
        unawaited(tab.disconnect());
      }
    }
  }

  void notice(String value) {
    if (mounted) {
      notices.value = [Notice(value), ...notices.value].take(100).toList();
    }
  }

  Future<void> scanNetwork() async {
    await showPanel<void>(
      context,
      DiscoveryPanel(
        widget.vault,
        onSaved: (count) {
          notice('Added $count discovered device(s).');
          unawaited(health.refresh());
        },
      ),
    );
  }

  Future<void> edit([Device? device]) async {
    final guided = device == null && _tour.expects('add');
    if (guided) _tour.pause();
    final saved = await showPanel<bool>(
      context,
      DeviceEditor(vault: widget.vault, device: device),
    );
    if (guided && mounted) {
      _tour.resume();
      _tour.accept('add');
    }
    if (saved == true) {
      notice(
        device == null ? 'Device/s saved.' : '${device.name} settings saved.',
      );
      unawaited(health.refresh());
    }
  }

  Future<void> importQr() async {
    final imported = await Navigator.push<MobileImport>(
      context,
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (imported == null) return;
    try {
      await widget.vault.importBackup(imported.backup, avatar: imported.avatar);
      notice('Imported ${imported.backup.devices.length} device(s).');
      unawaited(health.refresh());
    } catch (error) {
      if (mounted) message(context, error);
    }
  }

  Future<void> action(Device device, String action) async {
    try {
      if (action == 'browser' &&
          !await launchUrl(device.url, mode: LaunchMode.externalApplication)) {
        throw StateError('Cannot open browser.');
      }
      if (action == 'settings') await edit(device);
      if (action == 'remove' &&
          mounted &&
          await confirm(
            context,
            'Remove ${device.name}?',
            'This removes the device from this mobile account. It does not change the server.',
            action: 'Remove device',
          )) {
        await widget.vault.saveDevices(
          widget.vault.devices.where((value) => value.ip != device.ip).toList(),
        );
        notice('Removed ${device.name}.');
      }
      if (action == 'ssh' && mounted) {
        setState(() => _page = 2);
        await terminals.open(context, device);
      }
      if (action == 'command' && mounted) {
        final command = await showPanel<String>(context, CommandPanel(device));
        if (command != null && mounted) {
          setState(() => _page = 2);
          await terminals.open(context, device, command: command);
        }
      }
    } catch (error) {
      if (mounted) message(context, error);
      notice(error.toString());
    }
  }

  Future<void> addTerminal() async {
    final device = await showPanel<Device>(
      context,
      DeviceSearch(widget.vault.devices, health),
    );
    if (device != null && mounted) await terminals.open(context, device);
  }

  Future<void> walkthrough() async {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _page = 0);
    _tour.start();
  }

  void tourAction(String action) {
    if (!_tour.expects(action)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _tour.accept(action);
  }

  void selectPage(int page) {
    setState(() => _page = page);
    tourAction(['devices', 'monitoring', 'terminal', 'settings'][page]);
  }

  Future<void> profile() async {
    final guided = _tour.expects('profile');
    if (guided) _tour.pause();
    await showPanel<void>(
      context,
      ProfilePanel(
        vault: widget.vault,
        signOut: () async {
          Navigator.pop(context);
          await widget.vault.signOut();
        },
        removeAccount: () async {
          Navigator.pop(context);
          if (await confirm(
            context,
            'Remove this mobile account?',
            'This account’s devices, credentials and trusted host keys will be removed from this device. Remote devices are unchanged.',
            action: 'Remove account',
          )) {
            await widget.vault.removeAccount();
          }
        },
      ),
      compact: true,
    );
    if (guided && mounted) {
      _tour.resume();
      _tour.accept('profile');
    }
  }

  void notifications() {
    showPanel<void>(
      context,
      ValueListenableBuilder(
        valueListenable: notices,
        builder: (context, values, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Notifications', style: TextStyle(fontSize: 20)),
                ),
                TextButton(
                  onPressed: () => notices.value = [],
                  child: const Text('Clear all'),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                  icon: const Glyph('x'),
                ),
              ],
            ),
            Flexible(
              child: values.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No notifications yet.'),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: values.length,
                      itemBuilder: (context, index) => ListTile(
                        leading: const StatusDot(true),
                        title: Text(values[index].text),
                        subtitle: Text(
                          TimeOfDay.fromDateTime(values[index].time)
                              .format(context),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      compact: true,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([widget.vault, health, _tour]),
    builder: (context, _) {
      final wide = MediaQuery.sizeOf(context).width >= 760;
      final desktop = DesktopMode.of(context);
      return Stack(
        children: [
          Row(
            children: [
              if (desktop)
                Material(
                  color: navigation,
                  child: Padding(
                    // Android desktop's native back control overlays this corner.
                    padding: const EdgeInsets.only(top: 48),
                    child: DesktopSidebar(
                      selected: _page,
                      onSelected: selectPage,
                      destinationKeys: _tour.navigation,
                    ),
                  ),
                ),
              Expanded(
                child: Scaffold(
                  extendBody: !desktop,
                  appBar: AppBar(
                    toolbarHeight: desktop ? 44 : null,
                    centerTitle: desktop,
                    title: desktop
                        ? Text(
                            'Workspace / ${titles[_page]}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          )
                        : Row(
                            children: [
                              const AppLogo(size: 34),
                              const SizedBox(width: 10),
                              Text(titles[_page]),
                            ],
                          ),
                    actions: [
                      IconButton(
                        tooltip: 'Notifications',
                        onPressed: notifications,
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 48),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Glyph('bell', size: 22),
                      ),
                      IconButton(
                        tooltip: 'Help',
                        onPressed: () => showPanel<void>(
                          context,
                          HelpPanel(
                            onWalkthrough: () {
                              Navigator.pop(context);
                              unawaited(walkthrough());
                            },
                          ),
                          compact: true,
                        ),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 48),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Glyph('circle-help', size: 22),
                      ),
                      IconButton(
                        key: _tour.profile,
                        tooltip: 'Profile',
                        onPressed: profile,
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 48),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: SizedBox.square(
                          dimension: 22,
                          child: Avatar(widget.vault.avatar),
                        ),
                      ),
                    ],
                  ),
                  body: Row(
                    children: [
                      if (wide && !desktop)
                        NavigationRail(
                          useIndicator: false,
                          backgroundColor: navigation,
                          selectedIndex: _page,
                          onDestinationSelected: selectPage,
                          labelType: NavigationRailLabelType.all,
                          destinations: List.generate(
                            titles.length,
                            (i) => NavigationRailDestination(
                              icon: Glyph(glyphs[i], key: _tour.navigation[i]),
                              selectedIcon: Glyph(glyphs[i], color: green),
                              label: Text(titles[i]),
                            ),
                          ),
                        ),
                      Expanded(
                        child: switch (_page) {
                          0 => DevicesPage(
                            vault: widget.vault,
                            tour: _tour,
                            scanNetwork: scanNetwork,
                            onTourAction: tourAction,
                            health: health,
                            edit: edit,
                            action: action,
                            importQr: importQr,
                            notice: notice,
                          ),
                          1 => MonitoringPage(
                            vault: widget.vault,
                            health: health,
                            edit: edit,
                            action: action,
                          ),
                          2 => TerminalPage(hub: terminals, add: addTerminal),
                          _ => SettingsPage(
                            vault: widget.vault,
                            health: health,
                            importQr: importQr,
                            notice: notice,
                          ),
                        },
                      ),
                    ],
                  ),
                  bottomNavigationBar: desktop
                      ? Container(
                          height: 36,
                          color: const Color(0xff171717),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${widget.vault.devices.length} saved devices',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                              Text(
                                health.busy
                                    ? 'Checking devices…'
                                    : 'Foreground checks',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : wide
                      ? null
                      : MobileFooter(
                          selected: _page,
                          onSelected: selectPage,
                          destinationKeys: _tour.navigation,
                          labels: titles,
                          glyphs: glyphs,
                          addDevice: () => edit(),
                          scanQr: importQr,
                          addTerminal: () {
                            setState(() => _page = 2);
                            unawaited(addTerminal());
                          },
                          scanNetwork: () => showPanel<void>(
                            context,
                            DiscoveryPanel(
                              widget.vault,
                              onSaved: (count) {
                                notice('Added $count discovered device(s).');
                                unawaited(health.refresh());
                              },
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (_tour.active && !_tour.suspended)
            Positioned.fill(child: TourOverlay(tour: _tour)),
        ],
      );
    },
  );
}
