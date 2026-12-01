import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'device.dart';
import 'host_metrics.dart';

Future<bool> reachable(String ip, int port) async {
  try {
    final socket = await Socket.connect(
      ip,
      port,
      timeout: const Duration(seconds: 3),
    );
    socket.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

class HealthSample {
  final bool web, ssh;
  final int latency;
  final DateTime checked;
  final HostMetrics? metrics;
  final String? metricError;
  bool get online => web || ssh;
  HealthSample(
    this.web,
    this.ssh,
    this.latency, {
    this.metrics,
    this.metricError,
    DateTime? checked,
  }) : checked = checked ?? DateTime.now();
}

class HealthMonitor extends ChangeNotifier {
  final List<Device> Function() devices;
  final Future<HostMetrics?> Function(Device)? collect;
  final VoidCallback? cancelCollectors;
  final Future<bool> Function(String, int) probe;
  final latest = <String, HealthSample>{},
      history = <String, List<HealthSample>>{};
  Timer? _timer;
  bool paused = false, busy = false, _disposed = false;
  int _generation = 0;
  bool _refreshAgain = false;
  HealthMonitor(
    this.devices, {
    this.collect,
    this.cancelCollectors,
    this.probe = reachable,
  });
  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    unawaited(refresh());
  }

  void setPaused(bool value) {
    paused = value;
    _generation++;
    if (value) cancelCollectors?.call();
    if (!value) unawaited(refresh());
    if (!_disposed) notifyListeners();
  }

  void resetDevice(String ip) {
    _generation++;
    cancelCollectors?.call();
    latest.remove(ip);
    history.remove(ip);
  }

  Future<void> refresh() async {
    if (paused || _disposed) return;
    if (busy) {
      _refreshAgain = true;
      return;
    }
    busy = true;
    notifyListeners();
    final generation = _generation;
    try {
      final snapshot = devices();
      for (var start = 0; start < snapshot.length; start += 4) {
        if (paused || _disposed || generation != _generation) break;
        await Future.wait(
          snapshot.skip(start).take(4).map((device) async {
            final watch = Stopwatch()..start();
            final status = await Future.wait([
              probe(device.ip, device.webPort),
              probe(device.ip, device.sshPort),
            ]);
            if (paused || _disposed || generation != _generation) return;
            final latency = watch.elapsedMilliseconds;
            HostMetrics? metrics;
            String? metricError;
            if (status[1] && collect != null) {
              try {
                metrics = await collect!(device);
              } catch (error) {
                metricError = error.toString();
              }
            }
            if (paused || _disposed || generation != _generation) return;
            if (!devices().any(
              (current) => current.ip == device.ip && current.key == device.key,
            )) {
              return;
            }
            final sample = HealthSample(
              status[0],
              status[1],
              latency,
              metrics: metrics,
              metricError: metricError,
            );
            latest[device.ip] = sample;
            final samples = history.putIfAbsent(device.ip, () => [])
              ..add(sample);
            if (samples.length > 120) {
              samples.removeRange(0, samples.length - 120);
            }
          }),
        );
      }
      final addresses = devices().map((d) => d.ip).toSet();
      latest.removeWhere((key, _) => !addresses.contains(key));
      history.removeWhere((key, _) => !addresses.contains(key));
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
      if (_refreshAgain) {
        _refreshAgain = false;
        unawaited(refresh());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    cancelCollectors?.call();
    _timer?.cancel();
    super.dispose();
  }
}

/// Accept a private address, three-octet prefix, or explicit /24 subnet.
/// Discovery stays bounded to the corresponding 254-host IPv4 subnet.
String? discoverySubnet(String input) {
  var value = input.trim();
  if (value.endsWith('/24')) value = value.substring(0, value.length - 3);
  if (value.endsWith('.')) value = value.substring(0, value.length - 1);
  final octets = value.split('.');
  if (octets.length != 3 && octets.length != 4) return null;
  if (octets.any((part) => !RegExp(r'^\d{1,3}$').hasMatch(part))) {
    return null;
  }
  final parts = octets.map(int.parse).toList();
  if (parts.any((v) => v > 255)) return null;
  final private =
      parts[0] == 10 ||
      (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) ||
      (parts[0] == 192 && parts[1] == 168);
  return private ? parts.take(3).join('.') : null;
}

bool privateSubnet(String prefix) => discoverySubnet(prefix) != null;

Future<List<Device>> discover(
  String prefix,
  bool Function() cancelled,
  void Function(int) progress,
) async {
  final subnet = discoverySubnet(prefix);
  if (subnet == null) {
    throw const FormatException(
      'Enter a private IPv4 address or /24 subnet, such as 10.10.10.1 or 10.10.10.0/24.',
    );
  }
  final found = <Device>[];
  var checked = 0;
  for (var start = 1; start <= 254 && !cancelled(); start += 12) {
    await Future.wait(
      List.generate((255 - start).clamp(0, 12), (offset) async {
        final ip = '$subnet.${start + offset}';
        final results = await Future.wait(
          [80, 443, 22, 8006].map((port) => reachable(ip, port)),
        );
        if (cancelled()) return;
        if (results.any((value) => value)) {
          final port = results[0]
              ? 80
              : results[1]
              ? 443
              : results[3]
              ? 8006
              : 80;
          found.add(
            Device.create(ip).copy({
              'web_port': port,
              'https': port == 443 || port == 8006,
              'icon': port == 8006 ? 'Proxmox' : 'Server',
            }),
          );
        }
        progress(++checked);
      }),
    );
  }
  return found..sort((a, b) => a.ip.compareTo(b.ip));
}
