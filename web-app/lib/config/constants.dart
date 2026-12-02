import 'package:flutter/material.dart';

class FirestorePaths {
  /// live/current: the newest reading. The board overwrites it every report.
  static const live = 'live';
  static const liveDoc = 'current';

  /// sensorHistory/{record_id}: every reading the board has saved.
  static const history = 'sensorHistory';
  static const settings = 'settings';
  static const thresholdsDoc = 'thresholds';
  static const users = 'users';
  static const messages = 'messages';
}

class Fields {
  // Written by the board (hardware/ESP_FIRESTORE_CONTRACT.md).
  static const sound = 'sound'; // dB
  static const light = 'light'; // lux
  static const temperature = 'temperature'; // degrees C (the app shows F)
  static const humidity = 'humidity'; // %
  static const statusOverall = 'status_overall'; // GREEN / YELLOW / RED
  static const timestamp = 'timestamp'; // epoch ms, 0 = board clock not set

  // Users
  static const displayName = 'displayName';
  static const email = 'email';
  static const role = 'role';
  static const createdAt = 'createdAt';
  static const lastSeenMessages = 'lastSeenMessages';

  // Team messages
  static const fromUid = 'fromUid';
  static const fromName = 'fromName';
  static const to = 'to';
  static const toName = 'toName';
  static const text = 'text';
  static const isAlert = 'isAlert';

  // Settings docs
  static const updatedBy = 'updatedBy';
  static const updatedAt = 'updatedAt';
}

enum Level { green, yellow, red }

Level? levelFromString(String? s) {
  switch (s?.toLowerCase()) {
    case 'green':
      return Level.green;
    case 'yellow':
      return Level.yellow;
    case 'red':
      return Level.red;
    default:
      return null;
  }
}

extension LevelStyle on Level {
  Color get color {
    switch (this) {
      case Level.green:
        return Colors.green.shade600;
      case Level.yellow:
        return Colors.amber.shade600;
      case Level.red:
        return Colors.red.shade600;
    }
  }

  String get label {
    switch (this) {
      case Level.green:
        return 'Safe';
      case Level.yellow:
        return 'Could improve';
      case Level.red:
        return 'Unacceptable';
    }
  }
}

/// Green / yellow / red bands (sound dB, light lux, temperature °F,
/// relative humidity %). Staff can change these in Settings; they are stored
/// in Firestore at settings/thresholds.
class ThresholdConfig {
  final double soundYellow;
  final double soundRed;
  final double lightRedLow;
  final double lightYellowLow;
  final double lightYellowHigh;
  final double lightRedHigh;
  final double tempRedLow;
  final double tempYellowLow;
  final double tempYellowHigh;
  final double tempRedHigh;
  final double humidityRedLow;
  final double humidityYellowLow;
  final double humidityYellowHigh;
  final double humidityRedHigh;

  const ThresholdConfig({
    this.soundYellow = 60,
    this.soundRed = 70,
    this.lightRedLow = 150,
    this.lightYellowLow = 300,
    this.lightYellowHigh = 750,
    this.lightRedHigh = 1000,
    this.tempRedLow = 64,
    this.tempYellowLow = 68,
    this.tempYellowHigh = 74,
    this.tempRedHigh = 78,
    this.humidityRedLow = 20,
    this.humidityYellowLow = 30,
    this.humidityYellowHigh = 60,
    this.humidityRedHigh = 70,
  });

  static const ThresholdConfig defaults = ThresholdConfig();

  factory ThresholdConfig.fromMap(Map<String, dynamic>? m) {
    if (m == null) return defaults;
    double pick(String key, double fallback) {
      final v = m[key];
      return v is num ? v.toDouble() : fallback;
    }

    return ThresholdConfig(
      soundYellow: pick('soundYellow', defaults.soundYellow),
      soundRed: pick('soundRed', defaults.soundRed),
      lightRedLow: pick('lightRedLow', defaults.lightRedLow),
      lightYellowLow: pick('lightYellowLow', defaults.lightYellowLow),
      lightYellowHigh: pick('lightYellowHigh', defaults.lightYellowHigh),
      lightRedHigh: pick('lightRedHigh', defaults.lightRedHigh),
      tempRedLow: pick('tempRedLow', defaults.tempRedLow),
      tempYellowLow: pick('tempYellowLow', defaults.tempYellowLow),
      tempYellowHigh: pick('tempYellowHigh', defaults.tempYellowHigh),
      tempRedHigh: pick('tempRedHigh', defaults.tempRedHigh),
      humidityRedLow: pick('humidityRedLow', defaults.humidityRedLow),
      humidityYellowLow: pick('humidityYellowLow', defaults.humidityYellowLow),
      humidityYellowHigh:
          pick('humidityYellowHigh', defaults.humidityYellowHigh),
      humidityRedHigh: pick('humidityRedHigh', defaults.humidityRedHigh),
    );
  }

  Map<String, dynamic> toMap() => {
        'soundYellow': soundYellow,
        'soundRed': soundRed,
        'lightRedLow': lightRedLow,
        'lightYellowLow': lightYellowLow,
        'lightYellowHigh': lightYellowHigh,
        'lightRedHigh': lightRedHigh,
        'tempRedLow': tempRedLow,
        'tempYellowLow': tempYellowLow,
        'tempYellowHigh': tempYellowHigh,
        'tempRedHigh': tempRedHigh,
        'humidityRedLow': humidityRedLow,
        'humidityYellowLow': humidityYellowLow,
        'humidityYellowHigh': humidityYellowHigh,
        'humidityRedHigh': humidityRedHigh,
      };

  /// Returns a plain-English problem, or null when the values make sense.
  String? validate() {
    if (soundYellow < 0 || soundRed < 0) {
      return 'Sound levels cannot be negative.';
    }
    if (soundYellow >= soundRed) {
      return 'Sound: the yellow level must be lower than the red level.';
    }
    if (lightRedLow < 0) {
      return 'Light levels cannot be negative.';
    }
    if (!(lightRedLow < lightYellowLow &&
        lightYellowLow < lightYellowHigh &&
        lightYellowHigh < lightRedHigh)) {
      return 'Light: values must increase in this order - red low, yellow low, '
          'yellow high, red high.';
    }
    if (!(tempRedLow < tempYellowLow &&
        tempYellowLow < tempYellowHigh &&
        tempYellowHigh < tempRedHigh)) {
      return 'Temperature: values must increase in this order - red low, '
          'yellow low, yellow high, red high.';
    }
    if (!(humidityRedLow < humidityYellowLow &&
        humidityYellowLow < humidityYellowHigh &&
        humidityYellowHigh < humidityRedHigh)) {
      return 'Humidity: values must increase in this order - red low, '
          'yellow low, yellow high, red high.';
    }
    if (humidityRedLow < 0 || humidityRedHigh > 100) {
      return 'Humidity must be between 0 and 100 %.';
    }
    return null;
  }

  Level sound(double v) {
    if (v > soundRed) return Level.red;
    if (v >= soundYellow) return Level.yellow;
    return Level.green;
  }

  Level light(double v) {
    if (v < lightRedLow || v > lightRedHigh) return Level.red;
    if (v < lightYellowLow || v > lightYellowHigh) return Level.yellow;
    return Level.green;
  }

  Level temp(double v) {
    if (v < tempRedLow || v > tempRedHigh) return Level.red;
    if (v < tempYellowLow || v > tempYellowHigh) return Level.yellow;
    return Level.green;
  }

  Level humidity(double v) {
    if (v < humidityRedLow || v > humidityRedHigh) return Level.red;
    if (v < humidityYellowLow || v > humidityYellowHigh) return Level.yellow;
    return Level.green;
  }
}

/// User roles stored in users/{uid}.role
const kRoleStaff = 'staff';
const kRoleViewer = 'viewer';

/// If the newest reading is older than this, the dashboard says the board is
/// not recording (stopped with its button, or offline).
const kStaleAfter = Duration(seconds: 60);

/// How much recent time the dashboard's trend charts cover.
const kRecentWindow = Duration(minutes: 10);

/// Most readings the dashboard loads for its charts. The board saves one
/// every 2 s, so 10 minutes is about 300.
const kRecentMaxReadings = 400;

/// Most readings History loads for one date/time range. Every reading loaded
/// is one Firestore document read (the free plan allows 50,000 a day).
const kHistoryMaxReadings = 2000;

Level worstLevel(Iterable<Level> levels) =>
    levels.reduce((a, b) => a.index >= b.index ? a : b);