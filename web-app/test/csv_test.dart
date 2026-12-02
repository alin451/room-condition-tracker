import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/models/csv_export.dart';
import 'package:classroom_monitor/models/reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV has a header and one line per reading', () {
    final csv = readingsToCsv([
      Reading(
        sound: 55,
        light: 500,
        temp: 71,
        humidity: 45,
        led: Level.green,
        time: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      ),
      const Reading(sound: 72.2),
    ]);
    final lines = csv.split('\n');
    expect(lines.length, 3);
    expect(lines[0], 'time_utc,sound_db,light_lux,temp_f,humidity_pct,led');
    expect(lines[1], '1970-01-01T00:00:00.000Z,55.0,500,71.0,45.0,green');
    expect(lines[2], ',72.2,,,,');
  });
}