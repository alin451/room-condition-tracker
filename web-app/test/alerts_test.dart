import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/models/alert_event.dart';
import 'package:classroom_monitor/models/reading.dart';
import 'package:flutter_test/flutter_test.dart';

Reading r({double? sound, double? light, double? temp}) =>
    Reading(sound: sound, light: light, temp: temp);

void main() {
  const cfg = ThresholdConfig.defaults;

  test('an alert is logged only when a sensor crosses into red', () {
    final readings = [
      r(sound: 65),
      r(sound: 72),
      r(sound: 75),
      r(sound: 65),
      r(sound: 71),
    ];
    final events = alertsFromReadings(readings, cfg);
    expect(events.length, 2);
    expect(events[0].value, 72);
    expect(events[1].value, 71);
  });

  test('problem text says what is wrong', () {
    final e = currentAlerts(r(sound: 80, light: 100, temp: 85), cfg);
    expect(e.map((a) => a.problem).toList(), ['Too loud', 'Too dark', 'Too hot']);
    expect(currentAlerts(r(light: 1200), cfg).single.problem, 'Too bright');
  });

  test('nothing in the red means no alerts', () {
    expect(currentAlerts(r(sound: 55, light: 500, temp: 70), cfg), isEmpty);
  });

  test('summary text shows the value and the limit', () {
    final loud = currentAlerts(r(sound: 78.4), cfg).single;
    expect(loud.summary(cfg, false), 'Too loud: 78.4 dB (limit 70 dB)');
    final hot = currentAlerts(r(temp: 80), cfg).single;
    expect(hot.summary(cfg, false), 'Too hot: 80.0 °F (limit 78 °F)');
    expect(hot.summary(cfg, true), 'Too hot: 26.7 °C (limit 25.6 °C)');
  });

  test('overall status is the worst sensor', () {
    expect(r(sound: 55, light: 500, temp: 70).overallFor(cfg), Level.green);
    expect(r(sound: 65, light: 500, temp: 70).overallFor(cfg), Level.yellow);
    expect(r(sound: 65, light: 500, temp: 80).overallFor(cfg), Level.red);
    expect(const Reading(led: Level.red).overallFor(cfg), Level.red);
  });
}