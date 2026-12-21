import 'package:flutter/material.dart';

import 'device.dart';
import 'health.dart';
import 'ui.dart';
import 'ads.dart';
import 'vault.dart';
import 'ssh_host_trust.dart';
import 'terminal_page.dart';
import 'metric_charts.dart';

class MonitoringPage extends StatefulWidget {
  final LocalVault vault;
  final HealthMonitor health;
  final Future<void> Function([Device? device]) edit;
  final Future<void> Function(Device, String) action;
  const MonitoringPage({
    super.key,
    required this.vault,
    required this.health,
    required this.edit,
    required this.action,
  });
  @override
  State<MonitoringPage> createState() => _MonitoringPageState();
}

class _MonitoringPageState extends State<MonitoringPage> {
  String? _selected;
  bool _verifying = false;

  Future<void> _refresh(Device device) async {
    if (_verifying) return;
    final vault = widget.vault, health = widget.health, owner = vault.username;
    final endpoint = '${device.ip}:${device.sshPort}';
    bool current() =>
        mounted &&
        widget.vault == vault &&
        owner == vault.username &&
        vault.devices.any(
          (d) => d.key == device.key && d.data['collect_host_metrics'] == true,
        ) &&
        vault.credential(device.key) != null;
    if (current() && vault.trusted(endpoint) == null) {
      setState(() => _verifying = true);
      try {
        final (type, fingerprint) = await readMonitoringHostKey(device);
        if (!mounted || !current()) return;
        await verifySshHost(
          context,
          vault,
          endpoint,
          type,
          fingerprint,
          current,
        );
      } catch (error) {
        if (mounted && current()) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('SSH verification failed: $error')),
          );
        }
      } finally {
        if (mounted) setState(() => _verifying = false);
      }
      if (!current()) return;
    }
    await health.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final devices = widget.vault.devices, health = widget.health;
    if (devices.isEmpty) {
      return const Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: AppBanner(),
          ),
          Expanded(
            child: Center(child: Text('Add a device to start monitoring.')),
          ),
        ],
      );
    }
    final device =
        devices.where((d) => d.ip == _selected).firstOrNull ?? devices.first;
    final sample = health.latest[device.ip],
        history = health.history[device.ip] ?? [];
    final online = devices
            .where((d) => health.latest[d.ip]?.online == true)
            .length,
        offline = devices
            .where((d) => health.latest[d.ip]?.online == false)
            .length;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Monitoring',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            Switch(
              value: !health.paused,
              onChanged: (value) => health.setPaused(!value),
              activeTrackColor: green,
            ),
          ],
        ),
        const Text(
          'Device health and service availability while the app is open.',
          style: TextStyle(color: Colors.grey),
        ),
        const AppBanner(),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final value in [
                  ('Online', online, green),
                  ('Offline', offline, const Color(0xffe66e6e)),
                  (
                    'Not checked',
                    devices.length - online - offline,
                    Colors.grey,
                  ),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${value.$2}',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: value.$3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                value.$1,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Opacity(
          opacity: health.paused ? 0.45 : 1.0,
          child: IgnorePointer(
            ignoring: health.paused,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(device.ip),
                      initialValue: device.ip,
                      isExpanded: true,
                      itemHeight: null,
                      isDense: false,
                      decoration: const InputDecoration(labelText: 'Device'),
                      items: devices
                          .map(
                            (d) => DropdownMenuItem(
                              value: d.ip,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    StatusDot(health.latest[d.ip]?.online),
                                    const SizedBox(width: 10),
                                    DeviceIcon(
                                      d,
                                      size: 22,
                                      icons: widget.vault.icons,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            d.ip,
                                            softWrap: true,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (ip) => setState(() => _selected = ip),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Refresh checks',
                          onPressed: health.busy || _verifying
                              ? null
                              : () => _refresh(device),
                          icon: const Glyph('refresh-cw'),
                        ),
                        IconButton(
                          tooltip: 'SSH shell',
                          onPressed: () => widget.action(device, 'ssh'),
                          icon: const Glyph('terminal'),
                        ),
                        IconButton(
                          tooltip: 'SSH settings',
                          onPressed: _verifying
                              ? null
                              : () async {
                                  final saved =
                                      await showPanel<Map<String, dynamic>>(
                                        context,
                                        CredentialsPanel(
                                          vault: widget.vault,
                                          device: device,
                                          monitoringSettings: true,
                                        ),
                                      );
                                  if (saved != null && mounted) {
                                    health.resetDevice(device.ip);
                                    final updated = widget.vault.devices
                                        .where((d) => d.ip == device.ip)
                                        .firstOrNull;
                                    if (updated != null) {
                                      await _refresh(updated);
                                    }
                                  }
                                },
                          icon: const Glyph('settings'),
                        ),
                      ],
                    ),
                    Text(
                      sample == null
                          ? 'Not checked yet'
                          : 'Device is ${sample.online ? 'online' : 'offline'} — last checked ${TimeOfDay.fromDateTime(sample.checked).format(context)}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          label: Text(
                            'Web ${device.webPort}: ${sample == null
                                ? '—'
                                : sample.web
                                ? 'Available'
                                : 'Unavailable'}',
                          ),
                        ),
                        Chip(
                          label: Text(
                            'SSH ${device.sshPort}: ${sample == null
                                ? '—'
                                : sample.ssh
                                ? 'Available'
                                : 'Unavailable'}',
                          ),
                        ),
                        Chip(
                          label: Text(
                            'Availability ${history.isEmpty ? '—' : '${(100 * history.where((v) => v.online).length / history.length).toStringAsFixed(1)}%'}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    MetricCharts(
                      samples: List.of(history),
                      idrac: device.os == 'Idrac',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${history.length} foreground samples',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    if (sample?.metricError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        sample!.metricError!,
                        style: const TextStyle(
                          color: Color(0xffe5a754),
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (device.data['collect_host_metrics'] != true) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Use SSH settings to enable host metrics and save SSH access. Confirm the SSH fingerprint when prompted.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Checks pause when this app is backgrounded. Recorded sample availability is not continuous uptime.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ],
    );
  }
}
