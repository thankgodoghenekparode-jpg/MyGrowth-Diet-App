import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The programme begins on January 1, 2027.
final DateTime appStartDate = DateTime(2027, 1, 1);

/// Current local date and time from the device clock.
DateTime appClockNow() => DateTime.now();

/// Programme date, clamped to the programme start date before launch.
DateTime appDateNow() {
  final now = appClockNow();
  final today = DateTime(now.year, now.month, now.day);
  return today.isBefore(appStartDate) ? appStartDate : now;
}

/// Today's date at midnight according to the app's programme calendar.
DateTime appToday() {
  final now = appDateNow();
  return DateTime(now.year, now.month, now.day);
}

/// Emits the current programme day immediately and again after the device
/// crosses midnight. The minute check also catches a day change after the app
/// resumes from the background or the device timezone changes.
Stream<DateTime> _appDayChanges() async* {
  DateTime? previous;
  while (true) {
    final today = appToday();
    if (previous == null || !DateUtils.isSameDay(previous, today)) {
      yield today;
      previous = today;
    }
    await Future<void>.delayed(const Duration(minutes: 1));
  }
}

final appTodayProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => _appDayChanges(),
);
