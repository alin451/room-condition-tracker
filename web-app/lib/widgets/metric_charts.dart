import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../config/units.dart';
import '../models/reading.dart';
import 'trend_chart.dart';

/// The four trendline charts (sound, light, temperature, humidity) for a list
/// of readings, oldest first. Used on the dashboard and in History.
class MetricCharts extends StatelessWidget {
  final List<Reading> readings;
  final ThresholdConfig config;
  final bool celsius;

  const MetricCharts({
    super.key,
    required this.readings,
    required this.config,
    required this.celsius,
  });

  /// Long ranges are thinned out to about this many points per chart so the
  /// page stays fast. Averages and alerts still use every reading.
  static const _maxPoints = 600;

  DateTime? get _start {
    for (final r in readings) {
      if (r.time != null) return r.time;
    }
    return null;
  }

  /// x = minutes since [start], y = the picked value.
  List<FlSpot> _spots(DateTime? start, double? Function(Reading) pick) {
    if (start == null) return const [];
    final spots = <FlSpot>[];
    for (final r in readings) {
      final v = pick(r);
      final t = r.time;
      if (v == null || t == null) continue;
      spots.add(FlSpot(t.difference(start).inMilliseconds / 60000.0, v));
    }
    if (spots.length <= _maxPoints) return spots;
    final step = (spots.length / _maxPoints).ceil();
    return [
      for (var i = 0; i < spots.length; i += step) spots[i],
      if ((spots.length - 1) % step != 0) spots.last,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cfg = config;
    final start = _start;

    final soundSpots = _spots(start, (r) => r.sound);
    final soundRange = chartRange(soundSpots, [cfg.soundYellow, cfg.soundRed]);

    final lightSpots = _spots(start, (r) => r.light);
    final lightRange = chartRange(lightSpots, [
      cfg.lightRedLow,
      cfg.lightYellowLow,
      cfg.lightYellowHigh,
      cfg.lightRedHigh,
    ]);

    final tempSpots = _spots(start,
        (r) => r.temp == null ? null : tempForDisplay(r.temp!, celsius));
    final tempRefs = [
      tempForDisplay(cfg.tempRedLow, celsius),
      tempForDisplay(cfg.tempYellowLow, celsius),
      tempForDisplay(cfg.tempYellowHigh, celsius),
      tempForDisplay(cfg.tempRedHigh, celsius),
    ];
    final tempRange = chartRange(tempSpots, tempRefs);

    final humiditySpots = _spots(start, (r) => r.humidity);
    final humidityRefs = [
      cfg.humidityRedLow,
      cfg.humidityYellowLow,
      cfg.humidityYellowHigh,
      cfg.humidityRedHigh,
    ];
    final humidityRange = chartRange(humiditySpots, humidityRefs);
    return Column(
      children: [
        TrendChart(
          title: 'Sound',
          unit: 'dB',
          spots: soundSpots,
          start: start,
          color: Colors.indigo,
          minY: soundRange.min,
          maxY: soundRange.max,
          lines: [
            thresholdLine(cfg.soundYellow, Level.yellow),
            thresholdLine(cfg.soundRed, Level.red),
          ],
        ),
        const SizedBox(height: 16),
        TrendChart(
          title: 'Light',
          unit: 'lux',
          spots: lightSpots,
          start: start,
          color: Colors.orange,
          minY: lightRange.min,
          maxY: lightRange.max,
          lines: [
            thresholdLine(cfg.lightRedLow, Level.red),
            thresholdLine(cfg.lightYellowLow, Level.yellow),
            thresholdLine(cfg.lightYellowHigh, Level.yellow),
            thresholdLine(cfg.lightRedHigh, Level.red),
          ],
        ),
        const SizedBox(height: 16),
        TrendChart(
          title: 'Temperature',
          unit: tempUnit(celsius),
          spots: tempSpots,
          start: start,
          color: Colors.teal,
          minY: tempRange.min,
          maxY: tempRange.max,
          lines: [
            thresholdLine(tempRefs[0], Level.red),
            thresholdLine(tempRefs[1], Level.yellow),
            thresholdLine(tempRefs[2], Level.yellow),
            thresholdLine(tempRefs[3], Level.red),
          ],
        ),
        const SizedBox(height: 16),
        TrendChart(
          title: 'Humidity',
          unit: '%',
          spots: humiditySpots,
          start: start,
          color: Colors.blue,
          minY: humidityRange.min,
          maxY: humidityRange.max,
          lines: [
            thresholdLine(cfg.humidityRedLow, Level.red),
            thresholdLine(cfg.humidityYellowLow, Level.yellow),
            thresholdLine(cfg.humidityYellowHigh, Level.yellow),
            thresholdLine(cfg.humidityRedHigh, Level.red),
          ],
        ),
      ],
    );
  }
}
