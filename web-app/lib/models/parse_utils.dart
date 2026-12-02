import 'package:cloud_firestore/cloud_firestore.dart';

double? toDouble(dynamic v) => v is num ? v.toDouble() : null;

/// Accepts a Firestore Timestamp or epoch milliseconds. The board sends 0
/// until its clock has synced, so 0 (or less) means "time unknown".
DateTime? parseTime(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is num && v > 0) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
  return null;
}

String two(int n) => n.toString().padLeft(2, '0');

/// "9:05 PM", or "9:05:30 PM" with [seconds].
String formatClock(DateTime t, {bool seconds = false}) {
  final l = t.toLocal();
  final hour12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final ampm = l.hour >= 12 ? 'PM' : 'AM';
  final sec = seconds ? ':${two(l.second)}' : '';
  return '$hour12:${two(l.minute)}$sec $ampm';
}

/// "11/30/2026  9:05 PM"
String formatDateTime(DateTime t) {
  final l = t.toLocal();
  return '${l.month}/${l.day}/${l.year}  ${formatClock(l)}';
}

/// "1h 05m", or "4m 09s" when it is under an hour.
String formatDuration(Duration d) => d.inHours > 0
    ? '${d.inHours}h ${two(d.inMinutes % 60)}m'
    : '${d.inMinutes}m ${two(d.inSeconds % 60)}s';
