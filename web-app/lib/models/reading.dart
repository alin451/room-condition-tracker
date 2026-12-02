import '../config/constants.dart';
import '../config/units.dart';
import 'parse_utils.dart';

/// One set of sensor values from the board: live/current or one
/// sensorHistory document. Inside the app, temperature is always in °F.
class Reading {
  final double? sound;
  final double? light;

  /// Degrees F. The board sends °C and [Reading.fromMap] converts it.
  final double? temp;
  final double? humidity;

  /// The board's own overall color (status_overall). Only used when a
  /// reading has no sensor values at all.
  final Level? led;

  /// When the board took the reading (null if its clock was not set yet).
  final DateTime? time;

  const Reading({
    this.sound,
    this.light,
    this.temp,
    this.humidity,
    this.led,
    this.time,
  });

  factory Reading.fromMap(Map<String, dynamic> m) {
    final celsius = toDouble(m[Fields.temperature]);
    return Reading(
      sound: toDouble(m[Fields.sound]),
      light: toDouble(m[Fields.light]),
      temp: celsius == null ? null : cToF(celsius),
      humidity: toDouble(m[Fields.humidity]),
      led: levelFromString(m[Fields.statusOverall]?.toString()),
      time: parseTime(m[Fields.timestamp]),
    );
  }

  /// Overall status color. It is worked out from the current thresholds so it
  /// always matches what staff configured; if the reading has no sensor values
  /// it falls back to the color the board reported.
  Level? overallFor(ThresholdConfig cfg) {
    final levels = <Level>[
      if (sound != null) cfg.sound(sound!),
      if (light != null) cfg.light(light!),
      if (temp != null) cfg.temp(temp!),
      if (humidity != null) cfg.humidity(humidity!),
    ];
    if (levels.isEmpty) return led;
    return worstLevel(levels);
  }
}
