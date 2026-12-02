# Room Condition Tracker

An ESP32-S3 classroom monitor that measures sound, light, temperature, and humidity, rates the room green / yellow / red on three LEDs, shows the readings on a 16x2 LCD, and logs them to a live web dashboard.

Team project for IECE 442 (Systems Analysis and Design) at the University at Albany, Fall 2026.

**Live dashboard:** https://classroom-monitor-team3.web.app

![Breadboard prototype showing live readings on the LCD](images/prototype.jpg)

## What's in this repo

| Folder | Contents |
|---|---|
| `firmware/sensor_node` | My ESP32-S3 sensor firmware (Arduino, C++): microphone, light, temperature/humidity, LCD, and status LEDs |
| `web-app` | The Flutter web dashboard (Firebase Authentication + Cloud Firestore), with unit tests and a manual test plan |
| `docs` | The data contract between the board and Firestore |
| `images` | Prototype photo, schematic, and an accuracy check |

The board's final firmware builds on this sensor code with Wi-Fi, the Firestore upload, and the start/stop button. A teammate finished that version, so it isn't included here.

## How the firmware works

- **Sound:** reads the INMP441 microphone over I2S at 16 kHz in 512-sample windows, removes the DC offset, and converts the RMS level to dB SPL using the datasheet sensitivity (-26 dBFS at 94 dB SPL). Only the level is kept; no audio is stored.
- **Light, temperature, humidity:** every 2 seconds, reads the BH1750 over I2C and the DHT11 over its single-wire bus.
- **Rating:** checks each reading against warning and critical thresholds and lights one LED: green (normal), yellow (warning), or red (critical). Red wins over yellow, and a failed sensor counts as critical, so a fault never shows green.
- **Display:** shows all four readings on a 16x2 LCD in 4-bit parallel mode, with `--` for any sensor that fails.

## Hardware

| Part | Measures / does | Interface | ESP32-S3 pins |
|---|---|---|---|
| INMP441 MEMS microphone | Sound level (dB SPL) | I2S | SCK 16, WS 18, SD 5 |
| BH1750 | Light (lux) | I2C | SDA 9, SCL 10 |
| DHT11 | Temperature and humidity | Single-wire | 7 |
| 16x2 LCD | Live readings | 4-bit parallel | RS 1, E 2, D4–D7 11–14 |
| Green / yellow / red LEDs | Room rating | GPIO, 220 Ω resistors | 4 / 6 / 15 |

![Prototype schematic (KiCad)](images/schematic.jpg)

## Web dashboard

Live readings with a three-light status, trend charts, alerts with a log, and history for any date and time range with averages and CSV export. Staff-only settings are enforced by Firestore security rules (`web-app/firestore.rules`). See `web-app/README.md` for details and setup.

## Testing

- **Unit tests** for thresholds, alerts, CSV export, humidity, and board readings: run `flutter test` in `web-app`.
- **Manual test plan** with 15 test cases tied to the requirements: `web-app/TEST_PLAN.md`.
- **Accuracy check:** the board's temperature and humidity next to a reference thermometer.

![Board LCD next to a reference thermometer](images/accuracy-check.jpg)

## Running the firmware

Open `firmware/sensor_node/sensor_node.ino` in the Arduino IDE with the ESP32 Arduino core 3.x and an ESP32-S3 board selected. Install the libraries listed at the top of the sketch, then upload. Readings print to the Serial Monitor at 115200 baud. Set `USE_LCD` to 0 if no LCD is connected.

## My role

- Wrote the ESP32-S3 sensor firmware in this repo
- Built the Flutter web dashboard: app setup, reading history, trend charts, and testing
- Wrote acceptance criteria and verification procedures for 6 of the system's 17 requirements
- Kept the team's project repository organized as team archivist
