import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/device.dart';
import 'package:lab_manager_mobile/health.dart';
import 'package:lab_manager_mobile/host_metrics.dart';
import 'package:lab_manager_mobile/metric_charts.dart';
import 'package:lab_manager_mobile/ui.dart';

void main() {
  test('Linux/UniFi and macOS counters reject invalid data and derive real utilization', () {
    final linux = parseHostMetrics(
      '1000 800\n1200 900\nmemory=42.5\ndisk=60\nreceived=8192\nsent=4096\nuptime=900\n',
    );
    expect(linux['cpu'], 50);
    expect(linux['memory'], 42.5);
    expect(linux['received'], 8192);
    final mac = parseHostMetrics('cpu=10\navailable=250\ntotal=1000\ndisk=30');
    expect(mac['memory'], 75);
    expect(
      () => parseHostMetrics('cpu=NaN\nmemory=101\ndisk=-1'),
      throwsFormatException,
    );
    expect(
      () => parseHostMetrics('1200 900\n1000 800\n'),
      throwsFormatException,
    );
  });
  test(
    'iDRAC uses real sensor units and system power instead of PSU duplication',
    () {
      final hardware = parseIdracMetrics(
        'Sensor Type : TEMPERATURE\nInlet Temp Ok 24 C\nCPU Temp Ok 58 C\nSensor Type : FAN\nFan1 Ok 7200 RPM\nFan2 Ok 6800 RPM\nSensor Type : POWER\nPSU1 Ok 150 Watts\nPwr Consumption Ok 220 Watts\nPSU2 Ok 150 Watts',
      );
      expect(hardware['temperature'], 58);
      expect(hardware['fan'], 6800);
      expect(hardware['power'], 220);
      expect(
        () => parseIdracMetrics('Permission denied'),
        throwsFormatException,
      );
    },
  );
  test('network rates use elapsed time and leave gaps for resets and missing readings', () {
    final start = DateTime(2026);
    final samples = [
      HealthSample(
        true,
        true,
        2,
        checked: start,
        metrics: const HostMetrics({'received': 1024}),
      ),
      HealthSample(
        true,
        true,
        3,
        checked: start.add(const Duration(seconds: 2)),
        metrics: const HostMetrics({'received': 5120}),
      ),
      HealthSample(
        true,
        true,
        4,
        checked: start.add(const Duration(seconds: 4)),
        metrics: const HostMetrics({'received': 2}),
      ),
      HealthSample(
        false,
        false,
        3000,
        checked: start.add(const Duration(seconds: 6)),
      ),
    ];
    expect(chartValue(samples, 0, 'received'), isNull);
    expect(chartValue(samples, 1, 'received'), 2);
    expect(chartValue(samples, 2, 'received'), isNull);
    expect(chartValue(samples, 3, 'received'), isNull);
    expect(chartValue(samples, 3, 'latency'), isNull);
  });
  test('offline hosts skip SSH; pause cancels collection and discards stale results', () async {
    final device = Device.create('192.0.2.1');
    var collections = 0, cancellations = 0;
    final offline = HealthMonitor(
      () => [device],
      probe: (_, _) async => false,
      collect: (_) async {
        collections++;
        return const HostMetrics({'cpu': 1});
      },
    );
    await offline.refresh();
    expect(collections, 0);
    expect(offline.latest[device.ip]!.metrics, isNull);
    offline.dispose();
    final pending = Completer<HostMetrics?>();
    final monitor = HealthMonitor(
      () => [device],
      probe: (_, _) async => true,
      collect: (_) {
        collections++;
        return pending.future;
      },
      cancelCollectors: () => cancellations++,
    );
    final check = monitor.refresh();
    await Future<void>.delayed(Duration.zero);
    monitor.setPaused(true);
    pending.complete(const HostMetrics({'cpu': 99}));
    await check;
    expect(cancellations, 1);
    expect(monitor.latest, isEmpty);
    expect(monitor.busy, false);
    monitor.dispose();
  });
  testWidgets('all charts fit phone and foldable widths, including iDRAC', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [320.0, 840.0]) {
      tester.view.physicalSize = Size(width, 900);
      for (final idrac in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MetricCharts(samples: const [], idrac: idrac),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final name
            in idrac
                ? [
                    'Peak temperature',
                    'Power consumption',
                    'Minimum fan speed',
                    'Check duration',
                  ]
                : [
                    'CPU',
                    'Memory',
                    'Root / system disk',
                    'Check duration',
                    'Network received',
                    'Network sent',
                  ]) {
          expect(find.text(name), findsOneWidget);
          expect(
            tester.getRect(find.text(name)).right,
            lessThanOrEqualTo(width),
          );
        }
        expect(tester.takeException(), isNull);
      }
    }
  });
}
