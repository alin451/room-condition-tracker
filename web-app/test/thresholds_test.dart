import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/config/units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cfg = ThresholdConfig.defaults;

  test('sound bands match FR6 (>70 dB is red)', () {
    expect(cfg.sound(59.9), Level.green);
    expect(cfg.sound(60), Level.yellow);
    expect(cfg.sound(70), Level.yellow);
    expect(cfg.sound(70.1), Level.red);
  });

  test('light bands match FR6 (<150 lux is red)', () {
    expect(cfg.light(149), Level.red);
    expect(cfg.light(150), Level.yellow);
    expect(cfg.light(300), Level.green);
    expect(cfg.light(750), Level.green);
    expect(cfg.light(750.1), Level.yellow);
    expect(cfg.light(1000.1), Level.red);
  });

  test('temperature bands match FR6 (<64 F or >78 F is red)', () {
    expect(cfg.temp(63.9), Level.red);
    expect(cfg.temp(64), Level.yellow);
    expect(cfg.temp(68), Level.green);
    expect(cfg.temp(74), Level.green);
    expect(cfg.temp(74.1), Level.yellow);
    expect(cfg.temp(78), Level.yellow);
    expect(cfg.temp(78.1), Level.red);
  });

  test('default thresholds are valid, bad ones are rejected', () {
    expect(cfg.validate(), isNull);
    const bad = ThresholdConfig(soundYellow: 70, soundRed: 60);
    expect(bad.validate(), isNotNull);
  });

  test('settings round-trip through a map', () {
    final loaded = ThresholdConfig.fromMap({'soundRed': 75});
    expect(loaded.soundRed, 75);
    expect(loaded.soundYellow, 60);
    expect(ThresholdConfig.fromMap(null).soundRed, 70);
    expect(ThresholdConfig.fromMap(cfg.toMap()).lightRedHigh, 1000);
  });

  test('temperature unit conversion', () {
    expect(fToC(212), closeTo(100, 0.001));
    expect(fToC(32), closeTo(0, 0.001));
    expect(cToF(100), closeTo(212, 0.001));
    expect(tempForDisplay(78, false), 78);
  });
}