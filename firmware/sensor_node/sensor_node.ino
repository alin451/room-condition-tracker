/*
  ESP32-S3 Environmental Sensor Node  (v5)

  Sensors:
    DHT11      : Temperature / Humidity   -> GPIO 7
    BH1750     : Light (I2C)              -> SDA 9, SCL 10
    INMP441    : Noise level (dB SPL)     -> SCK 16, WS 18, SD 5, L/R -> GND
    16-pin LCD : OPTIONAL, set USE_LCD to 1 below
                 (RS 1, E 2, D4-D7 11-14, RW -> GND)

  LED Indicator System:
    Green  : GPIO 4
    Yellow : GPIO 6
    Red    : GPIO 15

  Requires:
    ESP32 Arduino core 3.x
    Adafruit DHT sensor library (+ Adafruit Unified Sensor)
    BH1750 library
    hd44780 library by Bill Perry (only needed when USE_LCD is 1)
    Built-in ESP_I2S library

  Serial Monitor: 115200 baud
*/

// Set to 1 when the LCD is connected, 0 when it is not.
#define USE_LCD 1

#include <Wire.h>
#include <DHT.h>
#include <BH1750.h>
#include <ESP_I2S.h>
#include <math.h>

#if USE_LCD
#include <hd44780.h>
#include <hd44780ioClass/hd44780_pinIO.h>
#endif

// ==================================================
// PIN CONFIGURATION
// ==================================================

// DHT11
constexpr uint8_t DHT_PIN  = 7;
constexpr uint8_t DHT_TYPE = DHT11;

// I2C (BH1750)
constexpr uint8_t I2C_SDA = 9;
constexpr uint8_t I2C_SCL = 10;

// I2S Microphone
#define I2S_SCK_PIN 16
#define I2S_WS_PIN  18
#define I2S_SD_PIN  5

// LED Indicators
constexpr uint8_t GREEN_LED  = 4;
constexpr uint8_t YELLOW_LED = 6;
constexpr uint8_t RED_LED    = 15;

#if USE_LCD
// LCD (16-pin parallel, 4-bit mode). RW (pin 5) is tied to GND.
constexpr uint8_t LCD_RS = 1;
constexpr uint8_t LCD_EN = 2;
constexpr uint8_t LCD_D4 = 11;
constexpr uint8_t LCD_D5 = 12;
constexpr uint8_t LCD_D6 = 13;
constexpr uint8_t LCD_D7 = 14;
constexpr uint8_t LCD_COLS = 16;
constexpr uint8_t LCD_ROWS = 2;
#endif

// ==================================================
// SOUND CALIBRATION (dBFS -> dB SPL)
// ==================================================
// INMP441 datasheet: sensitivity = -26 dBFS at 94 dB SPL (1 kHz)
//   => dB SPL = dBFS + 94 + 26 = dBFS + 120
// This is an unweighted, approximate value. To calibrate, compare against
// a phone sound-meter app (or a calibrator) in steady noise and add the
// difference to this offset.
constexpr float SOUND_CAL_OFFSET_DB = 120.0;

// ==================================================
// ADJUSTABLE SENSOR THRESHOLDS
// ==================================================
// WARNING_THRESHOLD  = Yellow LED
// CRITICAL_THRESHOLD = Red LED

// SOUND (dB SPL) - higher = louder
// Placeholder values: set these to match your project requirements.
float SOUND_WARNING_THRESHOLD  = 70.0;
float SOUND_CRITICAL_THRESHOLD = 85.0;

// LIGHT (lux)
float LIGHT_WARNING_THRESHOLD  = 800.0;
float LIGHT_CRITICAL_THRESHOLD = 1500.0;

// TEMPERATURE (Celsius)
float TEMP_WARNING_THRESHOLD  = 30.0;
float TEMP_CRITICAL_THRESHOLD = 35.0;

// HUMIDITY (%)
float HUMIDITY_WARNING_THRESHOLD  = 60.0;
float HUMIDITY_CRITICAL_THRESHOLD = 75.0;

// ==================================================
// TIMING / AUDIO CONFIGURATION
// ==================================================
constexpr unsigned long SERIAL_BAUD         = 115200;
constexpr unsigned long SAMPLE_INTERVAL_MS  = 2000;
constexpr uint32_t      SAMPLE_RATE         = 16000;
constexpr int           NUM_SAMPLES         = 512;
constexpr double        FULL_SCALE_24BIT    = 8388607.0;

// ==================================================
// SENSOR OBJECTS
// ==================================================
DHT dht(DHT_PIN, DHT_TYPE);
BH1750 lightMeter;
I2SClass i2s;
int32_t samples[NUM_SAMPLES];

#if USE_LCD
hd44780_pinIO lcd(LCD_RS, LCD_EN, LCD_D4, LCD_D5, LCD_D6, LCD_D7);
bool lcdOk = false;
#endif

// ==================================================
// SENSOR VARIABLES
// ==================================================
float temperature = NAN;
float humidity    = NAN;
float lightLevel  = NAN;
float soundLevel  = NAN;   // dB SPL

// Microphone statistics
double   noisePowerSum = 0;
uint32_t noiseWindows  = 0;
double   noisePeakAbs  = 0;

unsigned long lastReport = 0;

// ==================================================
// THRESHOLD CLASSIFICATION
// ==================================================
// (plain integers instead of an enum so the Arduino auto-prototype
//  generator never trips over a custom return type)
constexpr uint8_t LEVEL_NORMAL   = 0;
constexpr uint8_t LEVEL_WARNING  = 1;
constexpr uint8_t LEVEL_CRITICAL = 2;
constexpr uint8_t LEVEL_NO_DATA  = 3;

uint8_t classify(float value, float warnThreshold, float critThreshold) {
  if (isnan(value))               return LEVEL_NO_DATA;
  if (value >= critThreshold)     return LEVEL_CRITICAL;
  if (value >= warnThreshold)     return LEVEL_WARNING;
  return LEVEL_NORMAL;
}

const char *levelName(uint8_t level) {
  switch (level) {
    case LEVEL_NORMAL:   return "NORMAL";
    case LEVEL_WARNING:  return "WARNING";
    case LEVEL_CRITICAL: return "CRITICAL";
    default:             return "NO DATA (sensor error)";
  }
}

// ==================================================
// LED CONTROL
// ==================================================
void setLEDs(bool green, bool yellow, bool red) {
  digitalWrite(GREEN_LED,  green  ? HIGH : LOW);
  digitalWrite(YELLOW_LED, yellow ? HIGH : LOW);
  digitalWrite(RED_LED,    red    ? HIGH : LOW);
}

void updateLEDs() {
  uint8_t levels[4] = {
    classify(soundLevel,  SOUND_WARNING_THRESHOLD,    SOUND_CRITICAL_THRESHOLD),
    classify(lightLevel,  LIGHT_WARNING_THRESHOLD,    LIGHT_CRITICAL_THRESHOLD),
    classify(temperature, TEMP_WARNING_THRESHOLD,     TEMP_CRITICAL_THRESHOLD),
    classify(humidity,    HUMIDITY_WARNING_THRESHOLD, HUMIDITY_CRITICAL_THRESHOLD)
  };

  bool warning  = false;
  bool critical = false;

  for (int i = 0; i < 4; i++) {
    // A failed sensor is treated as critical (fail-safe).
    if (levels[i] == LEVEL_CRITICAL || levels[i] == LEVEL_NO_DATA) critical = true;
    else if (levels[i] == LEVEL_WARNING) warning = true;
  }

  // RED takes priority over YELLOW.
  if (critical) {
    setLEDs(false, false, true);
    Serial.println("OVERALL STATUS: RED - CRITICAL");
  } else if (warning) {
    setLEDs(false, true, false);
    Serial.println("OVERALL STATUS: YELLOW - WARNING");
  } else {
    setLEDs(true, false, false);
    Serial.println("OVERALL STATUS: GREEN - NORMAL");
  }
}

// ==================================================
// LCD DISPLAY (only compiled when USE_LCD is 1)
// ==================================================
#if USE_LCD
// Prints text on one row, padded/truncated to the display width.
void lcdLine(uint8_t row, const char *text) {
  char buf[LCD_COLS + 1];
  snprintf(buf, sizeof(buf), "%-*s", LCD_COLS, text);
  lcd.setCursor(0, row);
  lcd.print(buf);
}

// Formats a value, or "--" if the sensor has no valid reading.
void fmtValue(char *out, size_t size, float value, const char *format) {
  if (isnan(value)) snprintf(out, size, "--");
  else              snprintf(out, size, format, value);
}

void updateLCD() {
  if (!lcdOk) return;

  char t[12], h[12], l[12], s[12], line[32];
  fmtValue(t, sizeof(t), temperature, "%.1f");
  fmtValue(h, sizeof(h), humidity,    "%.0f");
  fmtValue(l, sizeof(l), lightLevel,  "%.0f");
  fmtValue(s, sizeof(s), soundLevel,  "%.0f");

  snprintf(line, sizeof(line), "T:%sC H:%s%%", t, h);
  lcdLine(0, line);

  snprintf(line, sizeof(line), "L:%slx S:%sdB", l, s);
  lcdLine(1, line);
}
#endif

// ==================================================
// MICROPHONE SAMPLING
// ==================================================
void sampleMic() {
  size_t bytesRead = i2s.readBytes((char *)samples, sizeof(samples));
  int n = bytesRead / sizeof(int32_t);
  if (n <= 0) return;

  // Convert 32-bit slot to 24-bit signed data.
  double mean = 0;
  for (int i = 0; i < n; i++) {
    samples[i] >>= 8;
    mean += samples[i];
  }
  mean /= n;

  // Mean-square noise (DC removed) and peak.
  double sumSq = 0;
  for (int i = 0; i < n; i++) {
    double s = samples[i] - mean;
    sumSq += s * s;
    double a = fabs(s);
    if (a > noisePeakAbs) noisePeakAbs = a;
  }

  noisePowerSum += sumSq / n;
  noiseWindows++;
}

// ==================================================
// NOISE READING (reported in dB SPL)
// ==================================================
bool readNoiseReading() {
  if (noiseWindows == 0) {
    Serial.println("Microphone read failed!");
    soundLevel = NAN;
    return false;
  }

  double rms      = sqrt(noisePowerSum / noiseWindows);
  double dbfs     = 20.0 * log10((rms + 1.0) / FULL_SCALE_24BIT);
  double peakDbfs = 20.0 * log10((noisePeakAbs + 1.0) / FULL_SCALE_24BIT);

  // Reset microphone statistics.
  noisePowerSum = 0;
  noiseWindows  = 0;
  noisePeakAbs  = 0;

  // -138.5 dBFS is the floor of the formula: every sample was identical,
  // so the mic is not working. Treat it as a sensor error.
  if (dbfs < -130.0) {
    Serial.println("Sound: no signal - mic returning constant data (check mic power/wiring).");
    soundLevel = NAN;
    return false;
  }

  soundLevel = (float)(dbfs + SOUND_CAL_OFFSET_DB);
  float peakSpl = (float)(peakDbfs + SOUND_CAL_OFFSET_DB);

  // Level bar (-90 to -20 dBFS)
  int bar = constrain((int)map((long)dbfs, -90, -20, 0, 40), 0, 40);

  Serial.printf("Sound: %.1f dB SPL | Peak: %.1f dB SPL | (%.1f dBFS) | ",
                soundLevel, peakSpl, dbfs);
  for (int i = 0; i < bar; i++) Serial.print('#');
  Serial.println();
  return true;
}

// ==================================================
// DHT11 TEMPERATURE AND HUMIDITY
// ==================================================
bool readDhtReadings() {
  temperature = dht.readTemperature();
  humidity    = dht.readHumidity();

  if (isnan(temperature) || isnan(humidity)) {
    Serial.println("DHT11 read failed!");
    temperature = NAN;
    humidity    = NAN;
    return false;
  }

  Serial.print("Temperature: ");
  Serial.print(temperature);
  Serial.println(" C");
  Serial.print("Humidity: ");
  Serial.print(humidity);
  Serial.println(" %");
  return true;
}

// ==================================================
// BH1750 LIGHT SENSOR
// ==================================================
bool readLightReading() {
  lightLevel = lightMeter.readLightLevel();

  if (!isfinite(lightLevel) || lightLevel < 0) {
    Serial.println("BH1750 read failed!");
    lightLevel = NAN;
    return false;
  }

  Serial.print("Light: ");
  Serial.print(lightLevel);
  Serial.println(" lux");
  return true;
}

// ==================================================
// THRESHOLD STATUS REPORT
// ==================================================
void printThresholdStatus() {
  Serial.println("\n--- SENSOR THRESHOLD STATUS ---");

  Serial.print("Sound: ");
  Serial.println(levelName(classify(soundLevel, SOUND_WARNING_THRESHOLD, SOUND_CRITICAL_THRESHOLD)));

  Serial.print("Light: ");
  Serial.println(levelName(classify(lightLevel, LIGHT_WARNING_THRESHOLD, LIGHT_CRITICAL_THRESHOLD)));

  Serial.print("Temperature: ");
  Serial.println(levelName(classify(temperature, TEMP_WARNING_THRESHOLD, TEMP_CRITICAL_THRESHOLD)));

  Serial.print("Humidity: ");
  Serial.println(levelName(classify(humidity, HUMIDITY_WARNING_THRESHOLD, HUMIDITY_CRITICAL_THRESHOLD)));

  Serial.println("-------------------------------");
}

// ==================================================
// SETUP
// ==================================================
void setup() {
  Serial.begin(SERIAL_BAUD);
  delay(1000);

  // LEDs
  pinMode(GREEN_LED, OUTPUT);
  pinMode(YELLOW_LED, OUTPUT);
  pinMode(RED_LED, OUTPUT);
  setLEDs(false, false, false);

  // DHT11
  dht.begin();

  // I2C bus (BH1750)
  Wire.begin(I2C_SDA, I2C_SCL);
  if (!lightMeter.begin()) {
    Serial.println("BH1750 not detected!");
  }

#if USE_LCD
  // LCD (parallel; a wiring problem shows up as a blank or garbled screen)
  if (lcd.begin(LCD_COLS, LCD_ROWS) == 0) {
    lcdOk = true;
    lcdLine(0, "Sensor node");
    if (LCD_ROWS > 1) lcdLine(1, "Starting...");
  } else {
    Serial.println("LCD init failed! Check the LCD pin wiring.");
  }
#endif

  // I2S microphone
  i2s.setPins(I2S_SCK_PIN, I2S_WS_PIN, -1, I2S_SD_PIN);
  if (!i2s.begin(I2S_MODE_STD,
                 SAMPLE_RATE,
                 I2S_DATA_BIT_WIDTH_32BIT,
                 I2S_SLOT_MODE_MONO,
                 I2S_STD_SLOT_LEFT)) {
    Serial.println("ERROR: I2S failed to start. Check pins/core version.");
    while (true) {
      delay(1000);
    }
  }
  i2s.setTimeout(100);  // don't let a stalled mic block the loop for 1 s

  // Startup info
  Serial.println("\n=================================");
  Serial.println("ENVIRONMENTAL SENSOR NODE");
  Serial.println("=================================");

  Serial.println("\nConfigured Warning Thresholds:");
  Serial.printf("Sound: %.1f dB SPL\n",  SOUND_WARNING_THRESHOLD);
  Serial.printf("Light: %.1f lux\n",     LIGHT_WARNING_THRESHOLD);
  Serial.printf("Temperature: %.1f C\n", TEMP_WARNING_THRESHOLD);
  Serial.printf("Humidity: %.1f %%\n",   HUMIDITY_WARNING_THRESHOLD);

  Serial.println("\nConfigured Critical Thresholds:");
  Serial.printf("Sound: %.1f dB SPL\n",  SOUND_CRITICAL_THRESHOLD);
  Serial.printf("Light: %.1f lux\n",     LIGHT_CRITICAL_THRESHOLD);
  Serial.printf("Temperature: %.1f C\n", TEMP_CRITICAL_THRESHOLD);
  Serial.printf("Humidity: %.1f %%\n",   HUMIDITY_CRITICAL_THRESHOLD);

  Serial.println("\nSensors initialized!");

  lastReport = millis();
}

// ==================================================
// MAIN LOOP
// ==================================================
void loop() {
  // Continuously drain microphone buffer.
  sampleMic();

  // Report sensors every SAMPLE_INTERVAL_MS.
  if (millis() - lastReport >= SAMPLE_INTERVAL_MS) {
    lastReport = millis();

    Serial.println("\n========== SENSOR READINGS ==========");

    readDhtReadings();
    readLightReading();
    readNoiseReading();

    printThresholdStatus();
    updateLEDs();
#if USE_LCD
    updateLCD();
#endif

    Serial.println("======================================");
  }
}