import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';

import 'device.dart';
import 'ui.dart';
import 'vault.dart';

Future<bool> verifySshHost(
  BuildContext context,
  LocalVault vault,
  String endpoint,
  String type,
  String fingerprint,
  bool Function() current,
) async {
  if (!context.mounted || !current()) return false;
  final trusted = vault.trusted(endpoint);
  if (trusted != null) {
    if (trusted != fingerprint) {
      throw StateError(
        'HOST KEY CHANGED for $endpoint. Connection blocked. Verify the device identity before forgetting its saved key in Settings.',
      );
    }
    return true;
  }
  final accepted = await confirm(
    context,
    'Verify SSH host key',
    '$endpoint\n$type\n\n$fingerprint\n\nCompare this fingerprint with the device administrator before trusting it.',
    action: 'Trust this host',
  );
  if (!accepted || !context.mounted || !current()) return false;
  // A different connection may have saved a key while the prompt was open.
  final existing = vault.trusted(endpoint);
  if (existing != null) return existing == fingerprint;
  await vault.trust(endpoint, fingerprint);
  return current() && vault.trusted(endpoint) == fingerprint;
}

// Stop at key exchange. Never send credentials on this connection or keep a
// handshake alive while the user compares the fingerprint.
Future<(String, String)> readMonitoringHostKey(Device device) async {
  final socket = await SSHSocket.connect(
    device.ip,
    device.sshPort,
    timeout: const Duration(seconds: 5),
  );
  SSHClient? client;
  (String, String)? observed;
  try {
    client = SSHClient(
      socket,
      username: device.username,
      handshakeTimeout: const Duration(seconds: 8),
      onVerifyHostKey: (type, bytes) {
        observed = (type, utf8.decode(bytes));
        return false;
      },
    );
    try {
      await client.authenticated.timeout(const Duration(seconds: 10));
    } on SSHAuthAbortError catch (error) {
      if (error.reason is SSHHostkeyError && observed != null) return observed!;
      rethrow;
    }
    throw StateError('No SSH host fingerprint received.');
  } finally {
    if (client != null) unawaited(client.close().catchError((Object _) {}));
    socket.destroy();
  }
}
