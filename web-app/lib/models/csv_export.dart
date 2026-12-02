import 'reading.dart';

/// Turns readings into CSV text (temperature in °F).
String readingsToCsv(List<Reading> readings) {
  final lines = <String>['time_utc,sound_db,light_lux,temp_f,humidity_pct,led'];
  for (final r in readings) {
    lines.add([
      r.time?.toUtc().toIso8601String() ?? '',
      r.sound?.toStringAsFixed(1) ?? '',
      r.light?.toStringAsFixed(0) ?? '',
      r.temp?.toStringAsFixed(1) ?? '',
      r.humidity?.toStringAsFixed(1) ?? '',
      r.led?.name ?? '',
    ].join(','));
  }
  return lines.join('\n');
}