import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_manager_mobile/desktop_mode.dart';
import 'package:lab_manager_mobile/devices_page.dart';
import 'package:lab_manager_mobile/device.dart';
import 'package:lab_manager_mobile/health.dart';
import 'package:lab_manager_mobile/ads.dart';
import 'package:lab_manager_mobile/ui.dart';
import 'package:lab_manager_mobile/vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'native desktop capability is detected without changing phone defaults',
    () async {
      const channel = MethodChannel('lab_manager/platform');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => true);
      expect(await detectDesktopAndroid(), true);
      messenger.setMockMethodCallHandler(channel, (_) async => false);
      expect(await detectDesktopAndroid(), false);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await detectDesktopAndroid(), false);
    },
  );
  testWidgets(
    'desktop device table resizes, search works, and ad placement remains',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = Directory.systemTemp.createTempSync('lab-desktop-layout-');
      late LocalVault vault;
      await tester.runAsync(() async {
        vault = LocalVault(directory: () async => root);
        await vault.load();
        await vault.register(
          'desktop',
          'disposable desktop password',
          [0, 1],
          ['school', 'nickname'],
          false,
          0,
        );
        await vault.saveDevices([
          Device.create(
            '192.0.2.1',
          ).copy({'name': 'Test server', 'group': 'Home lab', 'tags': 'test'}),
        ]);
      });
      final health = HealthMonitor(() => vault.devices);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [1280.0, 800.0, 480.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          DesktopMode(
            enabled: true,
            child: MaterialApp(
              theme: appTheme(),
              home: Scaffold(
                body: Row(
                  children: [
                    DesktopSidebar(
                      selected: 0,
                      onSelected: (_) {},
                      destinationKeys: List.generate(4, (_) => GlobalKey()),
                    ),
                    Expanded(
                      child: DevicesPage(
                        vault: vault,
                        health: health,
                        edit: ([device]) async {},
                        action: (_, _) async {},
                        importQr: () async {},
                        notice: (_) {},
                        scanNetwork: () async {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppBanner), findsOneWidget);
        expect(find.text('Test server'), findsOneWidget);
        if (width >= 800) expect(find.text('Actions'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField).first, 'no match');
        await tester.pumpAndSettle();
        expect(find.text('Test server'), findsNothing);
        await tester.enterText(find.byType(TextField).first, '');
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
      health.dispose();
      vault.dispose();
      await tester.runAsync(() => root.delete(recursive: true));
    },
  );
  testWidgets(
    'desktop shared panel opens on the right and Escape dismisses it',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        DesktopMode(
          enabled: true,
          child: MaterialApp(
            theme: appTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showPanel<void>(
                    context,
                    const SingleChildScrollView(
                      child: Column(
                        children: [
                          Text('SSH settings'),
                          TextField(
                            decoration: InputDecoration(
                              labelText: 'SSH username',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Open settings'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(TextField));
      expect(field.left, greaterThan(600));
      expect(field.right, lessThanOrEqualTo(1200));
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'operator');
      expect(find.text('operator'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('SSH settings'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
