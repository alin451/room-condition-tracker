# Classroom Monitor - web app

Web dashboard for the Room Condition Tracker: an ESP32-S3 with sound, light,
temperature and humidity sensors uploads readings to Firebase, and this app
shows them live. Built with Flutter (web) and Firebase (Authentication +
Cloud Firestore).

Live at https://classroom-monitor-team3.web.app

## Features
- Open to everyone: anyone with the link sees the dashboard and history
  without an account. Staff sign in for settings and the team board.
- Live dashboard: 3-light status, current sound / light / temperature /
  humidity, "Recording" or "Not recording", and trend charts for the last
  10 minutes that update with each reading.
- Alerts: red banner and alert log when a sensor passes its alert threshold;
  signed-in users get a "Notify team" button.
- History by date and time: presets (last hour, today, yesterday, last 7
  days) or any start and end date/time. Shows averages, worst level, alerts,
  charts and a CSV copy of the readings.
- Team board (signed in): see who is on the team and post notices.
- Settings: staff edit alert thresholds; everyone can switch between F and C.

There are no runs. The board's button starts and stops recording, every
reading is saved with a timestamp, and the app finds readings by date and time.

## Temperature
The board sends degrees C (`temperature` field). The app converts to F when it
reads the data (`lib/models/reading.dart`), and thresholds are set in F.

## Requirements coverage (app side)
| Req | Summary | Where it is met |
|---|---|---|
| FR1 | Start monitoring on input | Board button; dashboard switches to "Recording" |
| FR2 | Remotely upload room parameters | Board writes to Firestore; app reads live + history |
| FR3 | Connect with other users, send notifications | Team tab; "Notify team" on alerts |
| FR4 | 3-light indicator | Board lights; app shows its own 3-light from the Settings thresholds |
| FR5 | Cease recording while off | Board button; dashboard shows "Not recording" |
| FR6 | 5 recordings within a millisecond | Board only |
| FR7 | Alert staff when a threshold is exceeded | Alert banner + alert log + Notify team |
| FR8 | Show status and readings during and after recording | Live dashboard + History |
| NFR9 | New trendlines within 1 minute | Dashboard charts update with each reading |
| NFR10 | 3-light update within 1 s | Board |
| NFR11-13 | Temperature / light / noise accuracy | Board sensors |
| NFR14 | Select time periods | History date/time range |
| NFR15 | Begin sampling within 1 s | Board |
| NFR16 | Restrict thresholds, durations, logs to authorized users | Only staff can change thresholds (Firestore rules). Readings and history are public on purpose for the presentation; change `allow read: if true` in `firestore.rules` to restrict them again. |
| NFR17 | Repeatable readings across sessions | History + CSV export for comparison |

## Roles
- Visitors (not signed in): Dashboard and History, read only.
- Viewer (any new account): also the Team board.
- Staff: also edit thresholds. To make someone staff: Firebase console ->
  Firestore Database -> users -> (their document) -> set `role` to `staff`.

## Firestore layout
The board follows `../docs/ESP_FIRESTORE_CONTRACT.md`. Summary:
- `live/current` - newest reading (overwritten each time)
- `sensorHistory/{record_id}` - every reading: temperature (C), humidity (%),
  light (lux), sound (dB), status_overall, timestamp (epoch ms)
- `settings/thresholds` - written by staff in the app
- `users/{uid}`, `messages/{id}` - team members and notices

Security rules: `firestore.rules`.

## Run locally
The Firebase settings in `lib/firebase_options.dart` are placeholders in this copy.
To run it, create your own Firebase project and run `flutterfire configure`.

```
cd web-app
flutter pub get
flutter run -d chrome
```

## Test
```
flutter analyze
flutter test
```
Manual test procedures: `TEST_PLAN.md`.

## Firestore free plan
History loads at most 2,000 readings per range and the dashboard about 300,
because each reading loaded is one document read (the Spark plan allows
50,000 reads and 20,000 writes a day). The board uses about 3,600 writes per
hour of recording.
