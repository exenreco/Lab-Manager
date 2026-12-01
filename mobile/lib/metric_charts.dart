import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'health.dart';
import 'ui.dart';

double? chartValue(List<HealthSample> samples, int index, String metric) {
  final sample = samples[index];
  if (metric == 'latency') {
    return sample.online ? sample.latency.toDouble() : null;
  }
  if (metric == 'received' || metric == 'sent') {
    if (index == 0) return null;
    final previous = samples[index - 1],
        current = sample.metrics?[metric],
        before = previous.metrics?[metric];
    final seconds =
        sample.checked.difference(previous.checked).inMilliseconds / 1000;
    if (current == null || before == null || current < before || seconds <= 0) {
      return null;
    }
    final rate = (current - before) / seconds / 1024;
    return rate.isFinite ? rate : null;
  }
  return sample.metrics?[metric];
}

class MetricCharts extends StatelessWidget {
  final List<HealthSample> samples;
  final bool idrac;
  const MetricCharts({super.key, required this.samples, required this.idrac});
  @override
  Widget build(BuildContext context) {
    final metrics = idrac
        ? [
            ('temperature', 'Peak temperature', '°C'),
            ('power', 'Power consumption', 'W'),
            ('fan', 'Minimum fan speed', 'RPM'),
            ('latency', 'Check duration', 'ms'),
          ]
        : [
            ('cpu', 'CPU', '%'),
            ('memory', 'Memory', '%'),
            ('disk', 'Root / system disk', '%'),
            ('latency', 'Check duration', 'ms'),
            ('received', 'Network received', 'KiB/s'),
            ('sent', 'Network sent', 'KiB/s'),
          ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 300).floor().clamp(1, 3);
        final width = math.min(
          360.0,
          (constraints.maxWidth - (columns - 1) * 12) / columns,
        );
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: Container(
                  decoration: BoxDecoration(
                    color: navigation,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: line),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        metric.$2,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        samples.isEmpty ||
                                chartValue(
                                      samples,
                                      samples.length - 1,
                                      metric.$1,
                                    ) ==
                                    null
                            ? '— ${metric.$3}'
                            : '${chartValue(samples, samples.length - 1, metric.$1)!.toStringAsFixed(1)} ${metric.$3}',
                        style: const TextStyle(fontSize: 20, color: green),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 112,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: MetricPainter([
                                  for (var i = 0; i < samples.length; i++)
                                    chartValue(samples, i, metric.$1),
                                ], percentage: metric.$3 == '%'),
                              ),
                            ),
                            if (!List.generate(
                              samples.length,
                              (i) => chartValue(samples, i, metric.$1),
                            ).any((v) => v != null))
                              const Center(
                                child: Text(
                                  'No recorded data',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class MetricPainter extends CustomPainter {
  final List<double?> values;
  final bool percentage;
  MetricPainter(this.values, {required this.percentage});
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final maximum = percentage
        ? 100.0
        : values.whereType<double>().fold(1.0, math.max);
    final path = Path();
    var connected = false;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        connected = false;
        continue;
      }
      final x = values.length == 1
          ? size.width / 2
          : i * size.width / (values.length - 1);
      final y = size.height - 4 - value / maximum * (size.height - 8);
      if (connected) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        canvas.drawCircle(Offset(x, y), 2, Paint()..color = green);
      }
      connected = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(MetricPainter old) =>
      old.percentage != percentage || !listEquals(old.values, values);
}
