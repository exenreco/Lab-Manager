import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/ssh_host_trust.dart';
import 'package:lab_manager_mobile/vault.dart';

class TestVault extends LocalVault {
  final keys = <String, String>{};
  @override
  String? trusted(String endpoint) => keys[endpoint];
  @override
  Future<void> trust(String endpoint, String fingerprint) async {
    keys[endpoint] = fingerprint;
  }
}

void main() {
  testWidgets(
    'Only explicit approval pins a host, and changed keys stay blocked',
    (tester) async {
      final vault = TestVault();
      const endpoint = '192.0.2.5:2222';
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('Monitor'))),
      );
      final context = tester.element(find.text('Monitor'));
      var active = true;
      Future<bool> verify(String fingerprint) => verifySshHost(
        context,
        vault,
        endpoint,
        'ssh-ed25519',
        fingerprint,
        () => active,
      );
      for (final scenario in ['decline', 'stale', 'accept']) {
        final pending = verify('SHA256:example');
        await tester.pumpAndSettle();
        expect(find.textContaining(endpoint), findsOneWidget);
        active = scenario != 'stale';
        await tester.tap(
          find.text(scenario == 'decline' ? 'Cancel' : 'Trust this host'),
        );
        await tester.pumpAndSettle();
        expect(await pending, scenario == 'accept');
        expect(vault.keys.isEmpty, scenario != 'accept');
        active = true;
      }
      expect(await verify('SHA256:example'), isTrue);
      await expectLater(verify('SHA256:different'), throwsStateError);
      expect(vault.trusted(endpoint), 'SHA256:example');
    },
  );
}
