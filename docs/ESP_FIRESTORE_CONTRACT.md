# ESP32-S3 -> Firestore data contract (Classroom Monitor)

Project ID: classroom-monitor-team3 (Cloud Firestore, default database)
Firmware: final_code v13 (Firebase Arduino Client by Mobizt)
Simulator that writes the same data: `tools/fake_esp.py`

There are no "runs" or sessions. The board saves every reading with a
timestamp, and the app finds readings by date and time.

## 1. Sign in
The board signs in **anonymously** with the project's web API key
(`Firebase.signUp(&config, &auth, "", "")`). The security rules let an
anonymous login write `live/` and `sensorHistory/` only.

## 2. Start / stop button
The button turns recording on and off (FR1, FR5). While recording, the board
takes a reading every 2 s (`SAMPLE_INTERVAL_MS`), plus one immediately when the
nice!nano BLE button is pressed. While stopped, it writes nothing.

## 3. Every reading
1. Saved to flash first (LittleFS queue), so nothing is lost while Wi-Fi is down.
2. `live/current` is **overwritten** with the reading (patchDocument, no mask).
3. The queue uploads one saved reading per second, oldest first, to
   `sensorHistory/{record_id}`. Retries overwrite the same document, so there
   are no duplicates.

## 4. Fields (same in live/current and sensorHistory)
| Field | Type | Meaning |
|---|---|---|
| `temperature` | double | **degrees C** (DHT11). The app converts to F. |
| `humidity` | double | % relative humidity |
| `light` | double | lux (BH1750) |
| `sound` | double | dB SPL (INMP441, calibrated offset) |
| `status_overall` | string | `GREEN`, `YELLOW` or `RED` (the board's 3-light) |
| `status_sound`, `status_light`, `status_temperature`, `status_humidity` | string | `NORMAL`, `WARNING`, `CRITICAL` or `NO DATA` |
| `trigger` | string | `auto` or `ble_button` |
| `timestamp` | integer | epoch **milliseconds** (whole seconds from NTP). `0` until the clock syncs; the app ignores those. |
| `uptime_ms` | integer | ms since the board booted |
| `record_id` | string | `<chip>_<boot>_<counter>`; also the sensorHistory document id |

A sensor that fails to read is left out of the document (the app shows `--`).

## 5. Thresholds
The board's LEDs use thresholds built into the firmware. The app colors
readings with the thresholds staff set in Settings (`settings/thresholds`,
temperatures in F), so the two can disagree. To make them match, change the
firmware thresholds or have the board read `settings/thresholds`.

## 6. If you change the firmware
- Keep `temperature` in degrees C, or tell whoever maintains the app (it
  converts C to F in `lib/models/reading.dart`).
- Keep `timestamp` as epoch milliseconds; History queries depend on it.
- Write only to `live/current` and `sensorHistory/`.

## 7. Firestore free plan
Each reading is 2 writes (live/current + sensorHistory), about 3,600 writes
per hour of recording. The no-cost Spark plan allows 20,000 writes a day
(reset at midnight Pacific), so recording more than about 5 hours in a day
needs a longer interval or the Blaze plan.
