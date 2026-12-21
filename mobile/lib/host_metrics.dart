import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'device.dart';
import 'host_commands.dart';
import 'vault.dart';

class HostMetrics {
  final Map<String, double> values;
  const HostMetrics(this.values);
  double? operator [](String name) => values[name];
}

HostMetrics parseHostMetrics(String output) {
  final values = <String, double>{}, counters = <List<double>>[];
  for (final raw in const LineSplitter().convert(output)) {
    final line = raw.trim(), parts = line.split('=');
    if (parts.length == 2) {
      final value = double.tryParse(parts[1].trim());
      if (value == null || !value.isFinite || value < 0) continue;
      final name = parts[0].trim();
      if (['cpu', 'memory', 'disk'].contains(name) && value > 100) continue;
      if ([
        'cpu',
        'memory',
        'disk',
        'uptime',
        'received',
        'sent',
        'available',
        'total',
      ].contains(name)) {
        values[name] = value;
      }
    } else {
      final pair = line.split(RegExp(r'\s+')).map(double.tryParse).toList();
      if (pair.length == 2 &&
          pair.every((v) => v != null && v.isFinite && v >= 0)) {
        counters.add(pair.cast<double>());
      }
    }
  }
  if (counters.length == 2) {
    final total = counters[1][0] - counters[0][0],
        idle = counters[1][1] - counters[0][1];
    if (total > 0 && idle >= 0 && idle <= total) {
      values['cpu'] = 100 * (total - idle) / total;
    }
  }
  final available = values['available'], total = values['total'];
  if (available != null && total != null && total > 0 && available <= total) {
    values['memory'] = 100 * (total - available) / total;
  }
  if (!['cpu', 'memory', 'disk'].any(values.containsKey)) {
    throw const FormatException(
      'This device returned no supported host metrics. Check its OS and SSH permissions.',
    );
  }
  return HostMetrics(values);
}

HostMetrics parseIdracMetrics(String output) {
  final values = <String, double>{};
  var category = '';
  for (final line in const LineSplitter().convert(output)) {
    final header = RegExp(
      r'^\s*Sensor Type\s*:\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(line);
    if (header != null) {
      category = header[1]!.trim().toUpperCase();
      continue;
    }
    final reading = RegExp(
      r'\b(?:Ok|Warning|Critical|Unknown|Normal|NonCritical)\s+([0-9]+(?:\.[0-9]+)?)\s*(C|RPM|Watts|W)\b',
      caseSensitive: false,
    ).firstMatch(line);
    if (reading == null) continue;
    final value = double.parse(reading[1]!), unit = reading[2]!.toLowerCase();
    if (!value.isFinite) continue;
    if (unit == 'c' || category == 'TEMPERATURE') {
      values['temperature'] = value > (values['temperature'] ?? -1)
          ? value
          : values['temperature']!;
    }
    if (unit == 'rpm') {
      values['fan'] = value < (values['fan'] ?? double.infinity)
          ? value
          : values['fan']!;
    }
    if (unit == 'watts' || unit == 'w') {
      if (line.toLowerCase().contains('pwr consumption')) {
        values['power'] = value;
        values['systemPower'] = 1;
      } else if (!values.containsKey('systemPower')) {
        values['power'] = (values['power'] ?? 0) + value;
      }
    }
  }
  if (values.isEmpty) {
    throw const FormatException(
      'No readable iDRAC sensors. Check RACADM permissions and firmware support.',
    );
  }
  return HostMetrics(values);
}

class HostMetricsCollector {
  final LocalVault vault;
  final _clients = <SSHClient>{}, _sockets = <SSHSocket>{};
  int _generation = 0;
  HostMetricsCollector(this.vault);

  void cancel() {
    _generation++;
    for (final client in _clients.toList()) {
      unawaited(client.close().catchError((Object _) {}));
    }
    for (final socket in _sockets.toList()) {
      socket.destroy();
    }
    _clients.clear();
    _sockets.clear();
  }

  Future<HostMetrics?> collect(Device device) async {
    if (device.data['collect_host_metrics'] != true) return null;
    final credentials = vault.credential(device.key),
        endpoint = '${device.ip}:${device.sshPort}';
    final trusted = vault.trusted(endpoint),
        owner = vault.username,
        generation = _generation;
    if (credentials == null) {
      throw StateError(
        'Save SSH access in SSH settings to collect host metrics.',
      );
    }
    if (trusted == null) {
      throw StateError(
        'Tap Refresh checks in Monitoring to verify the SSH fingerprint.',
      );
    }
    final socket = await SSHSocket.connect(
      device.ip,
      device.sshPort,
      timeout: const Duration(seconds: 5),
    );
    if (generation != _generation || owner != vault.username) {
      socket.destroy();
      return null;
    }
    _sockets.add(socket);
    SSHClient? client;
    try {
      final identity = credentials['key'] as String? ?? '',
          password = credentials['password'] as String? ?? '';
      client = SSHClient(
        socket,
        username: device.username,
        handshakeTimeout: const Duration(seconds: 8),
        authTimeout: const Duration(seconds: 8),
        identities: identity.isEmpty
            ? null
            : SSHKeyPair.fromPem(
                identity,
                credentials['passphrase'] as String?,
              ),
        onPasswordRequest: () => password.isEmpty ? null : password,
        onUserInfoRequest: (request) =>
            List.generate(request.prompts.length, (_) => password),
        onVerifyHostKey: (_, fingerprint) {
          if (generation != _generation ||
              owner != vault.username ||
              vault.trusted(endpoint) != trusted ||
              utf8.decode(fingerprint) != trusted) {
            throw StateError(
              'SSH host key changed or collection cancelled. Check the device identity before resetting trust in Settings.',
            );
          }
          return true;
        },
      );
      _clients.add(client);
      final command = switch (device.os) {
        'Windows' =>
          'powershell.exe -NoLogo -NoProfile -NonInteractive -EncodedCommand ${base64Encode(windowsCollector.codeUnits.expand((unit) => [unit & 255, unit >> 8]).toList())}',
        'MacOs' => macCollector,
        'Idrac' => 'racadm getsensorinfo',
        _ => unifiCollector,
      };
      final output = await _run(
        client,
        command,
      ).timeout(const Duration(seconds: 12));
      if (generation != _generation || owner != vault.username) return null;
      return device.os == 'Idrac'
          ? parseIdracMetrics(output)
          : parseHostMetrics(output);
    } finally {
      if (client != null) unawaited(client.close().catchError((Object _) {}));
      socket.destroy();
      _clients.remove(client);
      _sockets.remove(socket);
    }
  }

  Future<String> _run(SSHClient client, String command) async {
    final session = await client.execute(command);
    final result = await Future.wait([
      _read(session.stdout, 65536),
      _read(session.stderr, 8192),
    ]);
    await session.done;
    if (session.exitCode != null && session.exitCode != 0) {
      throw StateError(
        'SSH collector exited with code ${session.exitCode}. Check the device OS and permissions.',
      );
    }
    return result[0];
  }

  Future<String> _read(Stream<Uint8List> stream, int limit) async {
    final bytes = BytesBuilder(copy: false);
    await for (final part in stream) {
      if (bytes.length + part.length > limit) {
        throw const FormatException('SSH collector output exceeded its limit.');
      }
      bytes.add(part);
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }
}
