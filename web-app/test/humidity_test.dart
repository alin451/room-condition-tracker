import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/models/alert_event.dart';
import 'package:classroom_monitor/models/reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cfg = ThresholdConfig.defaults;

  test('humidity bands', () {
    expect(cfg.humidity(45), Level.green);
    expect(cfg.humidity(25), Level.yellow);
    expect(cfg.humidity(65), Level.yellow);
    expect(cfg.humidity(15), Level.red);
    expect(cfg.humidity(75), Level.red);
  });

  test('humidity thresholds must be in order and within 0-100', () {
    expect(cfg.validate(), isNull);
    expect(const ThresholdConfig(humidityYellowLow: 10).validate(), isNotNull);
    expect(const ThresholdConfig(humidityRedHigh: 120).validate(), isNotNull);
  });

  test('too-dry reading raises a humidity alert and turns status red', () {
    const dry = Reading(humidity: 12);
    final alerts = currentAlerts(dry, cfg);
    expect(alerts.length, 1);
    expect(alerts.first.metric, Metric.humidity);
    expect(alerts.first.tooHigh, false);
    expect(alerts.first.problem, 'Too dry');
    expect(dry.overallFor(cfg), Level.red);
    });
}