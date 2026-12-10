import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/device.dart';
import 'package:lab_manager_mobile/vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Reviewer credentials never replace or unlock an ordinary account',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp(
        'lab-review-isolation-',
      );
      final vault = LocalVault(
        directory: () async => root,
        enableReviewAccount: true,
      );
      try {
        await vault.load();
        await expectLater(
          vault.signIn('play-review', 'wrong password', false),
          throwsFormatException,
        );
        expect(vault.hasAccounts, isFalse);
        await vault.register(
          'play-review',
          'ordinary local password',
          [0, 1],
          ['school answer', 'nickname answer'],
          false,
          0,
        );
        expect(vault.reviewerAccess, isFalse);
        await vault.saveDevices([Device.create('192.0.2.1')]);
        await vault.signOut();
        await expectLater(
          vault.signIn('play-review', 'wrong password', false),
          throwsFormatException,
        );
        expect(vault.username, isNull);
        await vault.signIn('play-review', 'ordinary local password', false);
        expect(vault.devices.single.ip, '192.0.2.1');
        expect(vault.reviewerAccess, isFalse);
      } finally {
        vault.dispose();
        await root.delete(recursive: true);
      }
    },
  );

  // Local release verification supplies the private reviewer password through
  // an ignored define file. CI still runs the isolation regression above.
  const credential = String.fromEnvironment('reviewTestPassword');
  test(
    'Reviewer sign-in persists and full access stays scoped to that account',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('lab-review-persist-');
      final opened = <LocalVault>[];
      Future<LocalVault> open(bool enabled) async {
        final v = LocalVault(
          directory: () async => root,
          enableReviewAccount: enabled,
        );
        opened.add(v);
        await v.load();
        return v;
      }

      try {
        var vault = await open(false);
        await expectLater(
          vault.signIn('play-review', credential, false),
          throwsFormatException,
        );
        expect(vault.hasAccounts, isFalse);
        vault = await open(true);
        await vault.signIn('play-review', credential, false);
        expect(vault.reviewerAccess, isTrue);
        expect(vault.devices, isEmpty);
        final devices = List.generate(
          6,
          (i) => Device.create('192.0.2.${i + 1}'),
        );
        await vault.saveDevices(devices);
        await vault.saveCredential(devices.first.key, {
          'password': 'private review server secret',
        });
        await vault.signOut();
        vault = await open(true);
        await vault.signIn('play-review', credential, false);
        expect(vault.devices.length, 6);
        await vault.signOut();
        await vault.register(
          'alice',
          'ordinary local password',
          [0, 1],
          ['school answer', 'nickname answer'],
          false,
          0,
        );
        expect(vault.reviewerAccess, isFalse);
        expect(vault.devices, isEmpty);
        expect(vault.credential(devices.first.key), isNull);
        await expectLater(vault.saveDevices(devices), throwsFormatException);
        await vault.signOut();
        await vault.signIn('play-review', credential, false);
        await vault.removeAccount();
        expect(vault.usernames, ['alice']);
        await vault.signIn('play-review', credential, false);
        expect(vault.devices, isEmpty);
        expect(vault.credential(devices.first.key), isNull);
        final encrypted = await File('${root.path}/mobile-vault.enc')
            .readAsBytes();
        expect(
          utf8.decode(encrypted, allowMalformed: true).contains(credential),
          isFalse,
        );
      } finally {
        for (final vault in opened) {
          vault.dispose();
        }
        debugDefaultTargetPlatformOverride = null;
        await root.delete(recursive: true);
      }
    },
    skip: credential.isEmpty
        ? 'Private release credential not supplied'
        : false,
  );
}
