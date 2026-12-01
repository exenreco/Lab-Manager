import 'dart:async';

import 'package:flutter/material.dart';

import 'device.dart';
import 'desktop_mode.dart';
import 'health.dart';
import 'ui.dart';
import 'ads.dart';
import 'vault.dart';
import 'walkthrough.dart';
import 'status_tabs.dart';

class DevicesPage extends StatefulWidget {
  final LocalVault vault;
  final Future<void> Function()? scanNetwork;
  final GuidedTour? tour;
  final ValueChanged<String>? onTourAction;
  final HealthMonitor health;
  final Future<void> Function([Device? device]) edit;
  final Future<void> Function(Device, String) action;
  final Future<void> Function() importQr;
  final void Function(String) notice;
  const DevicesPage({
    super.key,
    required this.vault,
    this.tour,
    this.scanNetwork,
    this.onTourAction,
    required this.health,
    required this.edit,
    required this.action,
    required this.importQr,
    required this.notice,
  });
  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  String _query = '';
  String? _group, _tag;
  bool _sortStatus = true;
  int _filter = 0, _page = 0;
  bool _grid = false;
  Widget actions(Device device) => PopupMenuButton<String>(
    tooltip: 'Device actions',
    icon: const Glyph('ellipsis-vertical'),
    onSelected: (value) => widget.action(device, value),
    itemBuilder: (_) => [
      for (final item in [
        ('browser', 'external-link', 'Open browser'),
        ('ssh', 'terminal', 'SSH shell'),
        ('command', 'refresh-cw', 'Update / command'),
        ('settings', 'settings', 'Settings'),
        ('remove', 'trash-2', 'Remove device'),
      ])
        PopupMenuItem(
          value: item.$1,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Glyph(item.$2, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(item.$3)),
            ],
          ),
        ),
    ],
  );
  Widget tile(Device device) {
    final sample = widget.health.latest[device.ip];
    return Container(
      decoration: BoxDecoration(
        color: navigation,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.edit(device),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  DeviceIcon(device, icons: widget.vault.icons, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusDot(sample?.online),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                device.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        InkWell(
                          onTap: () => widget.action(device, 'browser'),
                          child: Text(
                            device.ip,
                            style: const TextStyle(color: green),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions(device),
                ],
              ),
              if (_grid) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${device.data['https'] == true ? 'HTTPS' : 'HTTP'} ${device.webPort}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Text(
                      'SSH ${device.sshPort}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
                if (device.tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        device.tags,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.vault.devices;
    final desktop = DesktopMode.of(context);
    if (_group != null && !all.any((d) => d.group == _group)) _group = null;
    if (_tag != null &&
        !all.any(
          (d) => d.tags.split(',').map((t) => t.trim()).contains(_tag),
        )) {
      _tag = null;
    }
    final filtered =
        all
            .where(
              (d) =>
                  '${d.name} ${d.ip} ${d.group} ${d.tags}'
                      .toLowerCase()
                      .contains(_query.toLowerCase()) &&
                  (!desktop || _group == null || d.group == _group) &&
                  (!desktop ||
                      _tag == null ||
                      d.tags.split(',').map((t) => t.trim()).contains(_tag)) &&
                  (_filter == 0 ||
                      (_filter == 1
                          ? widget.health.latest[d.ip]?.online == true
                          : widget.health.latest[d.ip]?.online == false)),
            )
            .toList()
          ..sort((a, b) {
            if (desktop && _sortStatus) {
              final status =
                  (widget.health.latest[a.ip]?.online == true ? 0 : 1)
                      .compareTo(
                        widget.health.latest[b.ip]?.online == true ? 0 : 1,
                      );
              if (status != 0) return status;
            }
            return a.group.compareTo(b.group);
          });
    final pages = (filtered.length / 10).ceil().clamp(1, 1000);
    _page = _page.clamp(0, pages - 1);
    final groups = <String, List<Device>>{};
    for (final device in filtered.skip(_page * 10).take(10)) {
      groups
          .putIfAbsent(
            device.group.isEmpty ? 'Ungrouped' : device.group,
            () => [],
          )
          .add(device);
    }
    return RefreshIndicator(
      onRefresh: widget.health.refresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            desktop ? 'Devices' : 'Your workspace',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            desktop
                ? 'Connect, maintain, and manage your infrastructure.'
                : 'Devices, connections, and a little peace of mind.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  label: 'Search devices by name, IP, group, or tag',
                  child: TextField(
                    key: widget.tour?.search,
                    onChanged: (value) {
                      setState(() {
                        _query = value;
                        _page = 0;
                      });
                      if (value.isNotEmpty) widget.onTourAction?.call('search');
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 14,
                      ),
                      prefixIconConstraints: BoxConstraints(
                        minWidth: 32,
                        minHeight: 24,
                      ),
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(left: 8, right: 4),
                        child: Glyph('search', size: 18),
                      ),
                    ),
                  ),
                ),
              ),
              if (desktop && MediaQuery.sizeOf(context).width >= 1000) ...[
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: widget.scanNetwork,
                  icon: const Glyph('radar', size: 18),
                  label: const Text('Scan network'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: widget.tour?.add,
                  onPressed: () => widget.edit(),
                  icon: const Glyph('plus', size: 18),
                  label: const Text('Add Device'),
                ),
              ],
              if (desktop && MediaQuery.sizeOf(context).width < 1000) ...[
                IconButton.outlined(
                  tooltip: 'Scan network',
                  onPressed: widget.scanNetwork,
                  icon: const Glyph('radar'),
                ),
                IconButton.outlined(
                  key: widget.tour?.add,
                  tooltip: 'Add Device',
                  onPressed: () => widget.edit(),
                  icon: const Glyph('plus'),
                ),
              ],
              const SizedBox(width: 8),
              IconButton.outlined(
                key: widget.tour?.view,
                tooltip: _grid ? 'Switch to list view' : 'Switch to grid view',
                icon: Glyph(_grid ? 'list' : 'layout-grid'),
                onPressed: () {
                  setState(() => _grid = !_grid);
                  widget.onTourAction?.call('view');
                },
              ),
              if (!desktop)
                IconButton.filled(
                  key: widget.tour?.add,
                  tooltip: 'Add Device',
                  onPressed: () => widget.edit(),
                  icon: const Glyph('plus', color: navigation),
                ),
            ],
          ),
          const AppBanner(),
          const SizedBox(height: 20),
          if (desktop)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      icon: Glyph('server'),
                      label: MediaQuery.sizeOf(context).width >= 800
                          ? const Text('All devices')
                          : null,
                      tooltip: 'All devices',
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Glyph('network'),
                      label: MediaQuery.sizeOf(context).width >= 800
                          ? const Text('Online')
                          : null,
                      tooltip: 'Online',
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: Glyph('network'),
                      label: MediaQuery.sizeOf(context).width >= 800
                          ? const Text('Offline')
                          : null,
                      tooltip: 'Offline',
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (v) => setState(() {
                    _filter = v.first;
                    _page = 0;
                  }),
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    DropdownButton<String>(
                      hint: const Text('All groups'),
                      value: _group,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All groups'),
                        ),
                        ...all
                            .map((d) => d.group)
                            .where((v) => v.isNotEmpty)
                            .toSet()
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            ),
                      ],
                      onChanged: (v) => setState(() {
                        _group = v;
                        _page = 0;
                      }),
                    ),
                    DropdownButton<String>(
                      hint: const Text('All tags'),
                      value: _tag,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All tags'),
                        ),
                        ...all
                            .expand((d) => d.tags.split(','))
                            .map((v) => v.trim())
                            .where((v) => v.isNotEmpty)
                            .toSet()
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            ),
                      ],
                      onChanged: (v) => setState(() {
                        _tag = v;
                        _page = 0;
                      }),
                    ),
                    DropdownButton<bool>(
                      value: _sortStatus,
                      items: const [
                        DropdownMenuItem(value: true, child: Text('By status')),
                        DropdownMenuItem(value: false, child: Text('By group')),
                      ],
                      onChanged: (v) => setState(() => _sortStatus = v ?? true),
                    ),
                  ],
                ),
              ],
            ),
          if (!desktop)
            DeviceStatusTabs(
              selected: _filter,
              counts: [
                all.length,
                all
                    .where((d) => widget.health.latest[d.ip]?.online == true)
                    .length,
                all
                    .where((d) => widget.health.latest[d.ip]?.online == false)
                    .length,
              ],
              onSelected: (value) => setState(() {
                _filter = value;
                _page = 0;
              }),
            ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          const Glyph('server', size: 48, color: green),
                          const SizedBox(height: 16),
                          const Text('Start with your first device'),
                          const SizedBox(height: 8),
                          const Text(
                            'Add an IP address or scan your desktop transfer QR.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => widget.edit(),
                            child: const Text('Add Device'),
                          ),
                        ],
                      ),
                    )
                  else if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No devices match your search.'),
                    ),
                  for (final group in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 12),
                      child: Text(
                        group.key,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_grid)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = (constraints.maxWidth / 260)
                              .floor()
                              .clamp(1, 4);
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: group.value
                                .map(
                                  (device) => SizedBox(
                                    width:
                                        ((constraints.maxWidth -
                                                    (columns - 1) * 10) /
                                                columns)
                                            .clamp(0, 380),
                                    child: tile(device),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      )
                    else if (desktop)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 600) {
                            return Column(
                              children: [
                                for (final device in group.value) tile(device),
                              ],
                            );
                          }
                          final ports = constraints.maxWidth >= 950;
                          return SizedBox(
                            width: constraints.maxWidth,
                            child: DataTable(
                              columnSpacing: 18,
                              horizontalMargin: 10,
                              headingRowHeight: 40,
                              dataRowMinHeight: 54,
                              dataRowMaxHeight: 64,
                              columns: [
                                const DataColumn(label: Text('Icon')),
                                const DataColumn(label: Text('Status')),
                                const DataColumn(label: Text('Device')),
                                const DataColumn(label: Text('IP address')),
                                if (ports) ...[
                                  const DataColumn(label: Text('Web port')),
                                  const DataColumn(label: Text('SSH')),
                                  const DataColumn(label: Text('Protocol')),
                                ],
                                const DataColumn(label: Text('Actions')),
                              ],
                              rows: [
                                for (final device in group.value)
                                  DataRow(
                                    cells: [
                                      DataCell(
                                        DeviceIcon(
                                          device,
                                          icons: widget.vault.icons,
                                        ),
                                      ),
                                      DataCell(
                                        StatusDot(
                                          widget
                                              .health
                                              .latest[device.ip]
                                              ?.online,
                                        ),
                                      ),
                                      DataCell(
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth:
                                                constraints.maxWidth * .22,
                                          ),
                                          child: Text(
                                            device.name,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        onTap: () => widget.edit(device),
                                      ),
                                      DataCell(
                                        Tooltip(
                                          message: device.ip,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 180,
                                            ),
                                            child: Text(
                                              device.ip,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: green,
                                              ),
                                            ),
                                          ),
                                        ),
                                        onTap: () =>
                                            widget.action(device, 'browser'),
                                      ),
                                      if (ports) ...[
                                        DataCell(Text('${device.webPort}')),
                                        DataCell(Text('${device.sshPort}')),
                                        DataCell(
                                          Text(
                                            device.data['https'] == true
                                                ? 'HTTPS'
                                                : 'HTTP',
                                          ),
                                        ),
                                      ],
                                      DataCell(actions(device)),
                                    ],
                                  ),
                              ],
                            ),
                          );
                        },
                      )
                    else
                      for (final device in group.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: tile(device),
                        ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          filtered.isEmpty
                              ? '0 devices'
                              : '${_page * 10 + 1}–${(_page * 10 + 10).clamp(0, filtered.length)} of ${filtered.length}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Previous page',
                        onPressed: _page > 0
                            ? () => setState(() => _page--)
                            : null,
                        icon: const Glyph('chevron-left'),
                      ),
                      Text('${_page + 1} / $pages'),
                      IconButton(
                        tooltip: 'Next page',
                        onPressed: _page + 1 < pages
                            ? () => setState(() => _page++)
                            : null,
                        icon: const Glyph('chevron-right'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${all.length} saved devices',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
              if (widget.health.busy)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              const SizedBox(width: 8),
              const Text(
                'Foreground checks',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DiscoveryPanel extends StatefulWidget {
  final LocalVault vault;
  final void Function(int) onSaved;
  const DiscoveryPanel(this.vault, {super.key, required this.onSaved});
  @override
  State<DiscoveryPanel> createState() => _DiscoveryPanelState();
}

class _DiscoveryPanelState extends State<DiscoveryPanel> {
  final _prefix = TextEditingController(text: '192.168.1'),
      _selected = <String>{};
  List<Device> _found = [];
  bool _running = false, _cancelled = false;
  int _checked = 0;
  String? _error;
  @override
  void dispose() {
    _cancelled = true;
    _prefix.dispose();
    super.dispose();
  }

  Future<void> scan() async {
    setState(() {
      _running = true;
      _cancelled = false;
      _checked = 0;
      _error = null;
      _found = [];
      _selected.clear();
    });
    try {
      final devices = await discover(_prefix.text.trim(), () => _cancelled, (
        value,
      ) {
        if (mounted) setState(() => _checked = value);
      });
      if (mounted) setState(() => _found = devices);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> save() async {
    try {
      final all = widget.vault.devices, ips = all.map((d) => d.ip).toSet();
      final additions = _found
          .where((d) => _selected.contains(d.ip) && !ips.contains(d.ip))
          .toList();
      await widget.vault.saveDevices([...all, ...additions]);
      widget.onSaved(additions.length);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) message(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text('Scan network', style: TextStyle(fontSize: 20)),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: 'Close',
            icon: const Glyph('x'),
          ),
        ],
      ),
      const Text(
        'Only scan a private network you are authorized to administer. Checks TCP ports 22, 80, 443 and 8006. Nothing is configured automatically.',
        style: TextStyle(color: Colors.grey, fontSize: 12),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _prefix,
        enabled: !_running,
        decoration: const InputDecoration(
          labelText: 'Private IPv4 address or subnet',
          hintText: '10.10.10.1 or 192.168.1.0/24',
          helperText: 'Scans addresses 1–254 in the entered /24 subnet.',
          helperMaxLines: 2,
        ),
      ),
      const SizedBox(height: 12),
      if (_running) ...[
        LinearProgressIndicator(value: _checked / 254),
        const SizedBox(height: 8),
        Text('$_checked / 254 addresses checked'),
        TextButton(
          onPressed: () => setState(() => _cancelled = true),
          child: const Text('Stop scan'),
        ),
      ] else
        OutlinedButton(
          onPressed: scan,
          child: const Text('Start authorized scan'),
        ),
      if (_error != null) Text(_error!),
      if (!_running && _checked > 0 && _found.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'No devices responded on TCP ports 22, 80, 443 or 8006. '
            'Check Wi-Fi or VPN access to this subnet and allow Local Network '
            'access in iOS Settings. Devices with only other ports open will '
            'not appear.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          children: _found
              .map(
                (d) => CheckboxListTile(
                  value: _selected.contains(d.ip),
                  onChanged: (value) => setState(() {
                    if (value == true) {
                      _selected.add(d.ip);
                    } else {
                      _selected.remove(d.ip);
                    }
                  }),
                  title: Text(d.ip),
                  subtitle: Text(
                    'Web ${d.webPort} · ${d.data['https'] == true ? 'HTTPS' : 'HTTP'}',
                  ),
                  secondary: DeviceIcon(d),
                ),
              )
              .toList(),
        ),
      ),
      if (_found.isNotEmpty)
        FilledButton(
          onPressed: _selected.isEmpty ? null : save,
          child: Text('Add ${_selected.length} selected device(s)'),
        ),
    ],
  );
}
