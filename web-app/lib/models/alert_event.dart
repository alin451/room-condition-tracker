import '../config/constants.dart';
import '../config/units.dart';
import 'reading.dart';

enum Metric { sound, light, temp, humidity }

/// One moment when a sensor went into the red (past its alert threshold).
class AlertEvent {
  final Metric metric;

  /// Value in app units (dB, lux, °F, or % humidity).
  final double value;
  final DateTime? time;
  final bool tooHigh;

  const AlertEvent({
    required this.metric,
    required this.value,
    required this.tooHigh,
    this.time,
  });

  String get problem {
    switch (metric) {
      case Metric.sound:
        return 'Too loud';
      case Metric.light:
        return tooHigh ? 'Too bright' : 'Too dark';
      case Metric.temp:
        return tooHigh ? 'Too hot' : 'Too cold';
      case Metric.humidity:
        return tooHigh ? 'Too humid' : 'Too dry';
    }
  }

  String valueText(bool celsius) {
    switch (metric) {
      case Metric.sound:
        return '${value.toStringAsFixed(1)} dB';
      case Metric.light:
        return '${value.toStringAsFixed(0)} lux';
      case Metric.temp:
        return '${tempForDisplay(value, celsius).toStringAsFixed(1)} '
            '${tempUnit(celsius)}';
      case Metric.humidity:
        return '${value.toStringAsFixed(1)} %';
    }
  }

  String limitText(ThresholdConfig cfg, bool celsius) {
    switch (metric) {
      case Metric.sound:
        return '${compactNumber(cfg.soundRed)} dB';
      case Metric.light:
        final limit = tooHigh ? cfg.lightRedHigh : cfg.lightRedLow;
        return '${compactNumber(limit)} lux';
      case Metric.temp:
        final limit = tooHigh ? cfg.tempRedHigh : cfg.tempRedLow;
        return '${compactNumber(tempForDisplay(limit, celsius))} '
            '${tempUnit(celsius)}';
      case Metric.humidity:
        final limit = tooHigh ? cfg.humidityRedHigh : cfg.humidityRedLow;
        return '${compactNumber(limit)} %';
    }
  }

  /// e.g. "Too loud: 78.4 dB (limit 70 dB)"
  String summary(ThresholdConfig cfg, bool celsius) =>
      '$problem: ${valueText(celsius)} (limit ${limitText(cfg, celsius)})';
}

AlertEvent? _check(Metric metric, Reading r, ThresholdConfig cfg) {
  switch (metric) {
    case Metric.sound:
      {
        final v = r.sound;
        if (v == null || cfg.sound(v) != Level.red) return null;
        return AlertEvent(metric: metric, value: v, tooHigh: true, time: r.time);
      }
    case Metric.light:
      {
        final v = r.light;
        if (v == null || cfg.light(v) != Level.red) return null;
        return AlertEvent(
            metric: metric, value: v, tooHigh: v > cfg.lightRedHigh, time: r.time);
      }
    case Metric.temp:
      {
        final v = r.temp;
        if (v == null || cfg.temp(v) != Level.red) return null;
        return AlertEvent(
            metric: metric, value: v, tooHigh: v > cfg.tempRedHigh, time: r.time);
      }
    case Metric.humidity:
      {
        final v = r.humidity;
        if (v == null || cfg.humidity(v) != Level.red) return null;
        return AlertEvent(
            metric: metric,
            value: v,
            tooHigh: v > cfg.humidityRedHigh,
            time: r.time);
      }
  }
}

/// Every sensor that is in the red in this single reading.
List<AlertEvent> currentAlerts(Reading r, ThresholdConfig cfg) {
  final out = <AlertEvent>[];
  for (final m in Metric.values) {
    final e = _check(m, r, cfg);
    if (e != null) out.add(e);
  }
  return out;
}

/// Alert log for a set of readings (oldest first). A new alert is logged when a sensor
/// crosses into the red; it is not repeated while the sensor stays red.
List<AlertEvent> alertsFromReadings(List<Reading> readings, ThresholdConfig cfg) {
  final wasRed = <Metric, bool>{for (final m in Metric.values) m: false};
  final out = <AlertEvent>[];
  for (final r in readings) {
    for (final m in Metric.values) {
      final e = _check(m, r, cfg);
      if (e != null && wasRed[m] != true) out.add(e);
      wasRed[m] = e != null;
    }
  }
  return out;
}