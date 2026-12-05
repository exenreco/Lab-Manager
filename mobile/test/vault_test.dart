import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_manager_mobile/device.dart';
import 'package:lab_manager_mobile/biometrics.dart';
import 'package:lab_manager_mobile/vault.dart';
import 'package:lab_manager_mobile/host_metrics.dart';
import 'package:lab_manager_mobile/transfer.dart';

class FakeBiometrics implements BiometricGate {
  bool supported = true, accepted = true;
  Completer<bool>? pending;
  Completer<void>? requested;
  @override
  Future<bool> available() async => supported;
  @override
  Future<bool> authenticate(String reason) async {
    requested?.complete();
    return pending == null ? accepted : await pending!.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    test(
      '$platform vault enforces free limits on saves and backup imports',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        FlutterSecureStorage.setMockInitialValues({});
        final root = await Directory.systemTemp.createTemp('lab-mobile-pro-');
        var hasPro = false;
        final vault = LocalVault(
          directory: () async => root,
          hasGoPro: () => hasPro,
        );
        addTearDown(() async {
          vault.dispose();
          await root.delete(recursive: true);
        });
        await vault.load();
        await vault.register(
          'alice',
          'alice correct password',
          [0, 1],
          ['school name', 'first nickname'],
          false,
          0,
        );
        final devices = List.generate(
          7,
          (i) => Device.create('192.0.2.${i + 1}'),
        );
        await vault.saveDevices(devices.take(5).toList());
        await expectLater(vault.saveDevices(devices), throwsFormatException);
        final backup = BackupData(devices, {}, {});
        await expectLater(vault.importBackup(backup), throwsFormatException);
        expect(vault.devices.length, 5);
        hasPro = true;
        await vault.importBackup(backup);
        expect(vault.devices.length, 7);
        hasPro = false;
        await vault.saveDevices(devices);
        await expectLater(
          vault.saveDevices([...devices, Device.create('192.0.2.8')]),
          throwsFormatException,
        );
        expect(vault.devices.length, 7);
      },
    );
  }
  test(
    'Registration and password sign-in can enroll biometrics securely',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('lab-mobile-enroll-');
      final gate = FakeBiometrics();
      final vault = LocalVault(directory: () async => root, biometrics: gate);
      try {
        await vault.load();
        await vault.register(
          'alice',
          'alice correct password',
          [0, 1],
          ['school name', 'first nickname'],
          true,
          0,
          enableBiometrics: true,
        );
        expect(vault.biometricEnabled, isTrue);
        expect(
          await vault.secure.read(key: 'lab-manager-mobile-session-v1'),
          isNull,
        );
        await vault.setBiometrics(false);
        await vault.signOut();
        gate.accepted = false;
        await expectLater(
          vault.signIn(
            'alice',
            'alice correct password',
            true,
            enableBiometrics: true,
          ),
          throwsFormatException,
        );
        expect(vault.username, isNull);
        expect(vault.biometricEnabledFor('alice'), isFalse);
        gate.accepted = true;
        await expectLater(
          vault.signIn(
            'alice',
            'incorrect password',
            false,
            enableBiometrics: true,
          ),
          throwsFormatException,
        );
        expect(vault.biometricEnabledFor('alice'), isFalse);
        await vault.signIn(
          'alice',
          'alice correct password',
          true,
          enableBiometrics: true,
        );
        expect(vault.biometricEnabled, isTrue);
        expect(
          await vault.secure.read(key: 'lab-manager-mobile-session-v1'),
          isNull,
        );
      } finally {
        vault.dispose();
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'Encrypted accounts isolate devices and serialize concurrent saves',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('lab-mobile-vault-');
      final vault = LocalVault(directory: () async => root);
      try {
        await vault.load();
        await vault.register(
          'alice',
          'alice correct password',
          [0, 1],
          ['school name', 'first nickname'],
          true,
          2,
        );
        final device = Device.create('192.0.2.9');
        await Future.wait([
          vault.saveDevices([device]),
          vault.saveCredential(device.key, {
            'password': 'disposable ssh password',
          }),
          vault.trust('192.0.2.9:22', 'SHA256:test'),
        ]);
        expect(vault.devices.single.ip, '192.0.2.9');
        expect(
          vault.credential(device.key)!['password'],
          'disposable ssh password',
        );
        expect(vault.trusted('192.0.2.9:22'), 'SHA256:test');
        final bytes = await File('${root.path}/mobile-vault.enc').readAsBytes();
        expect(
          String.fromCharCodes(bytes).contains('disposable ssh password'),
          false,
        );
        expect(String.fromCharCodes(bytes).contains('192.0.2.9'), false);
        final replacement = device.copy({
          'username': 'operator',
          'ssh_port': 2222,
          'collect_host_metrics': true,
        });
        await vault.saveSshSettings(replacement, {
          'password': 'new disposable monitoring password',
        });
        expect(vault.credential(device.key), isNull);
        expect(
          vault.credential(replacement.key)!['password'],
          'new disposable monitoring password',
        );
        expect(vault.devices.single.username, 'operator');
        expect(vault.devices.single.data['collect_host_metrics'], true);
        final collector = HostMetricsCollector(vault);
        await expectLater(collector.collect(replacement), throwsStateError);
        await expectLater(
          vault.saveSshSettings(Device.create('192.0.2.10'), {
            'password': 'should not be saved',
          }),
          throwsStateError,
        );
        expect(
          vault.credential(replacement.key)!['password'],
          'new disposable monitoring password',
        );
        final saved = await File('${root.path}/mobile-vault.enc').readAsBytes();
        expect(
          String.fromCharCodes(saved)
              .contains('new disposable monitoring password'),
          false,
        );
        await vault.signOut();
        await vault.register(
          'bob',
          'bob correct password',
          [2, 3],
          ['teacher name', 'pet name'],
          false,
          0,
        );
        expect(vault.devices, isEmpty);
        expect(vault.credential(replacement.key), isNull);
        expect(vault.trusted('192.0.2.9:22'), isNull);
        await vault.signOut();
        await vault.signIn('alice', 'alice correct password', false);
        expect(vault.devices.single.ip, '192.0.2.9');
        final reopened = LocalVault(directory: () async => root);
        await reopened.load();
        expect(reopened.username, isNull);
        await reopened.signIn('alice', 'alice correct password', false);
        expect(reopened.devices.single.ip, '192.0.2.9');
        await reopened.removeAccount();
        expect(reopened.usernames, ['bob']);
        reopened.dispose();
      } finally {
        vault.dispose();
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'Missing device key never overwrites an existing encrypted vault',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp(
        'lab-mobile-missing-key-',
      );
      final file = File('${root.path}/mobile-vault.enc');
      await file.writeAsBytes([1, 2, 3, 4]);
      final vault = LocalVault(directory: () async => root);
      try {
        await expectLater(vault.load(), throwsStateError);
        expect(await file.readAsBytes(), [1, 2, 3, 4]);
      } finally {
        vault.dispose();
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'Cold restarts preserve accounts and biometrics cannot bypass verification',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp(
        'lab-mobile-biometric-',
      );
      final gate = FakeBiometrics();
      final opened = <LocalVault>[];
      Future<LocalVault> reopen() async {
        final vault = LocalVault(directory: () async => root, biometrics: gate);
        opened.add(vault);
        await vault.load();
        return vault;
      }

      try {
        var vault = await reopen();
        await vault.register(
          'alice',
          'alice correct password',
          [0, 1],
          ['school name', 'first nickname'],
          true,
          2,
        );
        await vault.saveDevices([Device.create('192.0.2.25')]);
        vault = await reopen();
        expect(vault.username, 'alice');
        expect(vault.lastUsername, 'alice');
        expect(vault.needsWalkthrough, isTrue);
        await vault.completeWalkthrough();
        await vault.setAvatar(4);
        vault = await reopen();
        expect(vault.avatar, 4);
        expect(vault.needsWalkthrough, isFalse);
        expect(vault.devices.single.ip, '192.0.2.25');
        gate.accepted = false;
        await expectLater(vault.setBiometrics(true), throwsFormatException);
        expect(vault.biometricEnabled, isFalse);
        gate.accepted = true;
        await vault.setBiometrics(true);
        await vault.signOut();
        // A stale auto-login marker must not bypass an enabled biometric gate.
        await vault.secure.write(
          key: 'lab-manager-mobile-session-v1',
          value: 'alice',
        );
        vault = await reopen();
        expect(vault.username, isNull);
        expect(vault.usernames, ['alice']);
        expect(vault.lastUsername, 'alice');
        gate.supported = false;
        await expectLater(
          vault.biometricSignIn('alice'),
          throwsFormatException,
        );
        gate.supported = true;
        gate.accepted = false;
        await expectLater(
          vault.biometricSignIn('alice'),
          throwsFormatException,
        );
        expect(vault.username, isNull);
        gate.accepted = true;
        await expectLater(
          vault.biometricSignIn('another-account'),
          throwsFormatException,
        );
        await vault.biometricSignIn('alice');
        expect(vault.devices.single.ip, '192.0.2.25');
        await vault.signOut();
        gate.pending = Completer<bool>();
        gate.requested = Completer<void>();
        final pendingLogin = vault.biometricSignIn('alice');
        await gate.requested!.future;
        await vault.signOut();
        gate.pending!.complete(true);
        await expectLater(pendingLogin, throwsStateError);
        expect(vault.username, isNull);
        expect(vault.hasAccounts, isTrue);
      } finally {
        for (final vault in opened) {
          vault.dispose();
        }
        await root.delete(recursive: true);
      }
    },
  );
}
