import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules the daily Bible and prayer reminder on the user's device. This is
/// independent of email and works while the app is closed on Android and iOS.
class PhoneReminderService {
  PhoneReminderService._();

  static final PhoneReminderService instance = PhoneReminderService._();
  static const int _dailyReminderId = 27001;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (!supported || _initialized) return;
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  /// Requests OS permission only after the member has opted in in settings.
  Future<bool> requestPermission() async {
    if (!supported) return false;
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  Future<void> sync({
    required bool dailyEnabled,
    required bool phoneEnabled,
    required String time,
    required String timeZone,
  }) async {
    if (!supported) return;
    await initialize();
    if (!dailyEnabled || !phoneEnabled) {
      await _plugin.cancel(id: _dailyReminderId);
      return;
    }

    final parts = time.split(':');
    final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 6;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    final location = _location(timeZone);
    final now = tz.TZDateTime.now(location);
    var firstReminder = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!firstReminder.isAfter(now)) {
      firstReminder = tz.TZDateTime(
        location,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }

    await _plugin.zonedSchedule(
      id: _dailyReminderId,
      title: 'Time for Bible reading and prayer',
      body: 'Take a few quiet minutes for today\'s reading and prayer.',
      scheduledDate: firstReminder,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_spiritual_reminders',
          'Daily reminders',
          channelDescription: 'Bible reading and prayer reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancel() async {
    if (!supported) return;
    await initialize();
    await _plugin.cancel(id: _dailyReminderId);
  }

  tz.Location _location(String name) {
    try {
      return tz.getLocation(name);
    } catch (_) {
      return tz.local;
    }
  }
}
