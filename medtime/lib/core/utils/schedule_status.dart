import 'package:cloud_firestore/cloud_firestore.dart';

class ScheduleStatus {
  ScheduleStatus._();

  static const int graceMinutes = 5;

  static const String upcoming = 'mendatang';
  static const String due = 'waktunya';
  static const String missed = 'terlewat';
  static const String done = 'selesai';

  static DateTime combine(DateTime date, String jam) {
    final rawJam = jam.trim();
    if (rawJam.isEmpty) {
      return DateTime(date.year, date.month, date.day);
    }

    final upperJam = rawJam.toUpperCase();
    final bool hasAmPm = upperJam.contains('AM') || upperJam.contains('PM');
    final bool isPm = upperJam.contains('PM');
    final bool isAm = upperJam.contains('AM');

    final cleanTime = rawJam.replaceAll(
      RegExp(r'\s*(AM|PM)\s*', caseSensitive: false),
      '',
    );
    final parts = cleanTime.split(':');

    int hour = int.tryParse(parts.isNotEmpty ? parts[0].trim() : '0') ?? 0;
    int minute = int.tryParse(parts.length > 1 ? parts[1].trim() : '0') ?? 0;

    if (hasAmPm) {
      if (isAm && hour == 12) {
        hour = 0;
      } else if (isPm && hour < 12) {
        hour += 12;
      }
    }

    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  static DateTime? scheduledAt(Map<String, dynamic> data) {
    final ts = data['tanggal'];
    if (ts is! Timestamp) return null;
    return combine(ts.toDate(), (data['jam'] ?? '').toString());
  }

  static String effective(Map<String, dynamic> data, DateTime now) {
    final String stored = (data['status'] ?? upcoming).toString().trim();
    if (stored == 'selesai' || stored == 'diminum') return done;

    final at = scheduledAt(data);
    if (at == null) return stored;

    if (now.isBefore(at)) return upcoming;
    if (now.isBefore(at.add(const Duration(minutes: graceMinutes)))) {
      return due;
    }
    return missed;
  }
}