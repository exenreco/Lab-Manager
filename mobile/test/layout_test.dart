import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_manager_mobile/auth_page.dart';
import 'package:lab_manager_mobile/device.dart';
import 'package:lab_manager_mobile/devices_page.dart';
import 'package:lab_manager_mobile/health.dart';
import 'package:lab_manager_mobile/walkthrough.dart';
import 'package:lab_manager_mobile/profile_panel.dart';
import 'package:lab_manager_mobile/settings_page.dart';
import 'package:lab_manager_mobile/monitoring_page.dart';
import 'package:lab_manager_mobile/mobile_footer.dart';
import 'package:lab_manager_mobile/ui.dart';
import 'package:lab_manager_mobile/vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Sign-in and registration fit a narrow phone', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final root = Directory.systemTemp.createTempSync('lab-mobile-auth-layout-');
    final vault = LocalVault(directory: () async => root);
    await tester.runAsync(vault.load);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: appTheme(), home: AuthPage(vault)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Enable Biometric Sign-in'), findsOneWidget);
    await tester.ensureVisible(find.text('Create a local account'));
    await tester.tap(find.text('Create a local account'));
    await tester.pumpAndSettle();
    expect(find.text('Account recovery'), findsOneWidget);
    expect(find.text('Enable Biometric Sign-in'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    vault.dispose();
    await tester.runAsync(() => root.delete(recursive: true));
  });
  testWidgets(
    'Device actions and grouped list/grid stay usable on phone and tablet',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = Directory.systemTemp.createTempSync(
        'lab-mobile-device-layout-',
      );
      late LocalVault vault;
      await tester.runAsync(() async {
        vault = LocalVault(directory: () async => root);
        await vault.load();
        await vault.register(
          'mobile',
          'correct mobile password',
          [0, 1],
          ['school name', 'nickname'],
          false,
          0,
        );
        await vault.saveDevices([
          Device.create('192.0.2.1').copy({
            'name': 'Pi-hole DNS',
            'group': 'Home lab',
            'icon': 'PiHole',
          }),
          Device.create('192.0.2.2').copy({
            'name': 'Dell iDRAC',
            'group': 'Home lab',
            'icon': 'DellIdrac',
          }),
        ]);
      });
      await tester.pumpWidget(
        MaterialApp(theme: appTheme(), home: AuthPage(vault)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved local account'), findsOneWidget);
      expect(find.text('mobile'), findsWidgets);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: ProfilePanel(
                vault: vault,
                signOut: () async {},
                removeAccount: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Profile avatar'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(tester.takeException(), isNull);
      final health = HealthMonitor(() => vault.devices);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: SettingsPage(
              vault: vault,
              health: health,
              importQr: () async {},
              notice: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Enable Biometric Sign-in'),
        250,
      );
      expect(find.text('Enable Biometric Sign-in'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [
        const Size(320, 900),
        const Size(360, 900),
        const Size(1024, 900),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: Scaffold(
              body: DevicesPage(
                vault: vault,
                health: health,
                edit: ([device]) async {},
                action: (_, _) async {},
                importQr: () async {},
                notice: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Home lab'), findsOneWidget);
        expect(find.text('Scan QR'), findsNothing);
        expect(find.text('Scan network'), findsNothing);
        expect(find.byTooltip('Scan QR'), findsNothing);
        expect(find.byTooltip('Scan network'), findsNothing);
        expect(find.byTooltip('Add Device'), findsOneWidget);
        final searchRect = tester.getRect(find.byType(TextField).first);
        expect(searchRect.width, greaterThan(size.width - 150));
        expect(
          tester.getRect(find.byTooltip('Switch to grid view')).left,
          lessThan(tester.getRect(find.byTooltip('Add Device')).left),
        );
        for (final label in ['Add Device', 'Switch to grid view']) {
          final buttonRect = tester.getRect(find.byTooltip(label));
          expect(
            (buttonRect.center.dy - searchRect.center.dy).abs(),
            lessThan(1),
          );
        }

        await tester.tap(find.byTooltip('Switch to grid view'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Switch to list view'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Switch to list view'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(PopupMenuButton<String>).first);
        await tester.pumpAndSettle();
        expect(find.text('SSH shell'), findsOneWidget);
        expect(find.text('Remove device'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }
      tester.view.physicalSize = const Size(360, 900);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: MonitoringPage(
              vault: vault,
              health: health,
              edit: ([device]) async {},
              action: (_, _) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final onlineRect = tester.getRect(find.text('Online'));
      final offlineRect = tester.getRect(find.text('Offline'));
      final uncheckedRect = tester.getRect(find.text('Not checked').first);
      expect(onlineRect.top, offlineRect.top);
      expect(onlineRect.top, uncheckedRect.top);
      final dropdown = find.byType(DropdownButtonFormField<String>);
      final ip = find.text('192.0.2.1').first;
      expect(
        tester.getRect(dropdown).contains(tester.getRect(ip).bottomRight),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byTooltip('SSH settings'));
      await tester.tap(find.byTooltip('SSH settings'));
      await tester.pumpAndSettle();
      expect(find.text('SSH username'), findsOneWidget);
      expect(find.text('SSH port'), findsOneWidget);
      expect(find.text('Collect host metrics over SSH'), findsOneWidget);
      expect(find.text('Device name'), findsNothing);
      await tester.ensureVisible(find.text('SSH key'));
      await tester.tap(find.text('SSH key'));
      await tester.pumpAndSettle();
      expect(find.text('Private SSH key'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byTooltip('Close'));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      health.dispose();
      vault.dispose();
      await tester.runAsync(() => root.delete(recursive: true));
    },
  );
  testWidgets('Floating footer navigates and expands working quick actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var selected = 0;
    var added = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: MobileFooter(
              selected: selected,
              onSelected: (value) => setState(() => selected = value),
              labels: const ['Devices', 'Monitoring', 'Terminals', 'Settings'],
              glyphs: const ['server', 'activity', 'terminal', 'settings'],
              addDevice: () => added = true,
              scanNetwork: () {},
              scanQr: () {},
              addTerminal: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Monitoring'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    await tester.tap(find.byTooltip('Open quick actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Device'));
    await tester.pumpAndSettle();
    expect(added, isTrue);
    expect(find.byTooltip('Open quick actions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Shared popup fits a phone with the keyboard and dismisses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPanel<void>(
                context,
                SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Device settings'),
                      const TextField(
                        decoration: InputDecoration(labelText: 'SSH username'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'lab-user');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Device settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Interactive walkthrough advances only through real controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final tour = GuidedTour();
    var completed = false, viewChanges = 0;
    tour.onFinished = () => completed = true;
    tour.start();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: ListenableBuilder(
          listenable: tour,
          builder: (context, _) => Stack(
            children: [
              Scaffold(
                body: SafeArea(
                  child: Column(
                    children: [
                      TextField(
                        key: tour.search,
                        onChanged: (value) {
                          if (value.isNotEmpty) tour.accept('search');
                        },
                      ),
                      Wrap(
                        children: [
                          IconButton(
                            key: tour.view,
                            tooltip: 'Real view',
                            onPressed: () {
                              viewChanges++;
                              tour.accept('view');
                            },
                            icon: const Glyph('layout-grid'),
                          ),
                          IconButton(
                            key: tour.add,
                            tooltip: 'Real add',
                            onPressed: () => tour.accept('add'),
                            icon: const Glyph('plus'),
                          ),
                          IconButton(
                            key: tour.navigation[1],
                            tooltip: 'Real monitoring',
                            onPressed: () => tour.accept('monitoring'),
                            icon: const Glyph('activity'),
                          ),
                          IconButton(
                            key: tour.navigation[2],
                            tooltip: 'Real terminal',
                            onPressed: () => tour.accept('terminal'),
                            icon: const Glyph('terminal'),
                          ),
                          IconButton(
                            key: tour.navigation[3],
                            tooltip: 'Real settings',
                            onPressed: () => tour.accept('settings'),
                            icon: const Glyph('settings'),
                          ),
                          IconButton(
                            key: tour.profile,
                            tooltip: 'Real profile',
                            onPressed: () => tour.accept('profile'),
                            icon: const Glyph('user'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (tour.active) Positioned.fill(child: TourOverlay(tour: tour)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Next'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(tour.step, 1);
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(tour.step, 0);
    tour.accept('settings');
    expect(tour.step, 0);
    await tester.enterText(find.byType(TextField), 'server');
    await tester.pumpAndSettle();
    expect(tour.step, 1);
    for (final name in [
      'Real view',
      'Real add',
      'Real monitoring',
      'Real terminal',
      'Real settings',
      'Real profile',
    ]) {
      await tester.tap(find.byTooltip(name));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(viewChanges, 1);
    expect(completed, isTrue);
    await tester.pumpWidget(const SizedBox());
    tour.dispose();
  });
}
