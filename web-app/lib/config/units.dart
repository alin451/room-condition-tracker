/// Temperatures are stored in °F (the device and thresholds use °F).
/// These helpers convert for display when the user picks °C.
double fToC(double f) => (f - 32) * 5 / 9;

double cToF(double c) => c * 9 / 5 + 32;

double tempForDisplay(double f, bool celsius) => celsius ? fToC(f) : f;

String tempUnit(bool celsius) => celsius ? '°C' : '°F';

/// "70" for whole numbers, "70.5" otherwise.
String compactNumber(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);