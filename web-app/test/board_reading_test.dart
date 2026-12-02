import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/models/reading.dart';
import 'package:flutter_test/flutter_test.dart';

/// The board (ESP32-S3, final_code v13) writes these fields to live/current
/// and sensorHistory. See hardware/ESP_FIRESTORE_CONTRACT.md.
void main() {
  const noon = 1764547200000; // any epoch time in milliseconds

  test('temperature arrives in C and is shown in F', () {
    final r = Reading.fromMap({
      'temperature': 22.0,
      'humidity': 45.0,
      'light': 420.0,
      'sound': 55.5,
      'status_overall': 'YELLOW',
      'timestamp': noon,
    });
    expect(r.temp, closeTo(71.6, 0.001));
    expect(r.humidity, 45);
    expect(r.light, 420);
    expect(r.sound, 55.5);
    expect(r.led, Level.yellow);
    expect(r.time, DateTime.fromMillisecondsSinceEpoch(noon));
  });

  test('whole numbers from Firestore work too', () {
    expect(Reading.fromMap({'temperature': 20}).temp, closeTo(68, 0.001));
  });

  test('timestamp 0 means the board clock was not set yet', () {
    expect(Reading.fromMap({'timestamp': 0}).time, isNull);
  });

  test('a failed sensor shows as missing, not as 0', () {
    final r = Reading.fromMap({'humidity': 40.0, 'timestamp': noon});
    expect(r.temp, isNull);
    expect(r.sound, isNull);
    expect(r.humidity, 40);
  });
}
