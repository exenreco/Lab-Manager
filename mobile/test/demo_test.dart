import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_manager_mobile/vault.dart';
import 'package:lab_manager_mobile/main.dart';
import 'package:lab_manager_mobile/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'demo changes remain in memory and do not alter the real session',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'lab-manager-mobile-session-v1': 'real-user',
      });
      final demo = LocalVault.demo();
      expect(demo.ready, isTrue);
      expect(demo.devices.length, 4);
      expect(demo.devices.every((d) => d.ip.startsWith('192.0.2.')), isTrue);
      await demo.saveDevices(demo.devices.take(2).toList());
      expect(demo.devices.length, 2);
      expect(
        await demo.secure.read(key: 'lab-manager-mobile-session-v1'),
        'real-user',
      );
      final fresh = LocalVault.demo();
      expect(fresh.devices.length, 4);
      demo.dispose();
      fresh.dispose();
    },
  );
  testWidgets(
    'demo workspace labels synthetic data and offers exit without registration',
    (tester) async {
      final demo = LocalVault.demo();
      var exited = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Workspace(demo, onExitDemo: () => exited = true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Offline demo · Sample data'), findsOneWidget);
      expect(find.text('Ubuntu server'), findsOneWidget);
      await tester.tap(find.text('Exit demo'));
      expect(exited, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      demo.dispose();
    },
  );
}
