import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/models/app_user.dart';
import '../../core/network/api_client.dart';
import '../../core/notifications/phone_reminder_service.dart';
import '../../core/notifications/web_push_service.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/feedback_states.dart';
import '../../core/widgets/toast.dart';

/// The member's notification preferences (GET/PUT `/me/notification-preferences`).
final notificationPrefsProvider = FutureProvider.autoDispose<NotificationPrefs>(
  (ref) async {
    final client = ref.watch(apiClientProvider);
    // Don't attempt a network call when the session has no token (e.g. offline
    // mode after a failed refresh). The provider will re-evaluate when the
    // auth state changes and a new token becomes available.
    if (!client.hasSession) return const NotificationPrefs();
    try {
      final data = await client.get('/me/notification-preferences');
      if (data is Map<String, dynamic>) {
        return NotificationPrefs.fromJson(data);
      }
      return const NotificationPrefs();
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 404 || e.statusCode == 501) {
        // 401: token expired mid-request — use defaults until reconnect.
        // 404/501: Endpoint not configured yet — fall back to defaults.
        return const NotificationPrefs();
      }
      rethrow;
    }
  },
);

/// Reusable notification-preferences editor, used by the notifications
/// screen bottom sheet and the profile screen.
class NotificationPrefsSection extends ConsumerStatefulWidget {
  const NotificationPrefsSection({super.key});

  @override
  ConsumerState<NotificationPrefsSection> createState() =>
      _NotificationPrefsSectionState();
}

class _NotificationPrefsSectionState
    extends ConsumerState<NotificationPrefsSection> {
  final _reminderTime = TextEditingController();
  final _sessionMinutes = TextEditingController();
  bool _emailEnabled = true;
  bool _emailAccount = true;
  bool _emailReminders = true;
  bool _emailProgress = true;
  bool _emailAccountability = true;
  bool _emailAnnouncements = true;
  bool _emailPayments = true;
  bool _dailyReminderEnabled = true;
  bool _phoneRemindersEnabled = false;
  bool _webPushEnabled = false;
  bool _weeklyReportReminder = true;
  bool _monthlyReportReminder = true;
  bool _sessionReminders = true;
  String _summaryFrequency = 'DAILY';
  bool _initialized = false;
  bool _busy = false;

  @override
  void dispose() {
    _reminderTime.dispose();
    _sessionMinutes.dispose();
    super.dispose();
  }

  void _initFrom(NotificationPrefs prefs) {
    _emailEnabled = prefs.emailEnabled;
    _emailAccount = prefs.emailAccount;
    _emailReminders = prefs.emailReminders;
    _emailProgress = prefs.emailProgress;
    _emailAccountability = prefs.emailAccountability;
    _emailAnnouncements = prefs.emailAnnouncements;
    _emailPayments = prefs.emailPayments;
    _dailyReminderEnabled = prefs.dailyReminderEnabled;
    _phoneRemindersEnabled = prefs.phoneRemindersEnabled;
    _webPushEnabled = prefs.webPushEnabled;
    unawaited(
      PhoneReminderService.instance.sync(
        dailyEnabled: prefs.dailyReminderEnabled,
        phoneEnabled: prefs.phoneRemindersEnabled,
        time: prefs.dailyReminderTime,
        timeZone: prefs.timeZone,
      ),
    );
    _reminderTime.text = prefs.dailyReminderTime;
    _weeklyReportReminder = prefs.weeklyReportReminder;
    _monthlyReportReminder = prefs.monthlyReportReminder;
    _sessionReminders = prefs.sessionReminders;
    _sessionMinutes.text = '${prefs.sessionReminderMinutes}';
    _summaryFrequency =
        const ['DAILY', 'WEEKLY', 'OFF'].contains(prefs.summaryFrequency)
        ? prefs.summaryFrequency
        : 'DAILY';
    _initialized = true;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final client = ref.read(apiClientProvider);
    final prefs = NotificationPrefs(
      emailEnabled: _emailEnabled,
      emailAccount: _emailAccount,
      emailReminders: _emailReminders,
      emailProgress: _emailProgress,
      emailAccountability: _emailAccountability,
      emailAnnouncements: _emailAnnouncements,
      emailPayments: _emailPayments,
      dailyReminderEnabled: _dailyReminderEnabled,
      phoneRemindersEnabled: _phoneRemindersEnabled,
      webPushEnabled: _webPushEnabled,
      dailyReminderTime: _reminderTime.text.trim().isEmpty
          ? '06:00'
          : _reminderTime.text.trim(),
      weeklyReportReminder: _weeklyReportReminder,
      monthlyReportReminder: _monthlyReportReminder,
      sessionReminders: _sessionReminders,
      sessionReminderMinutes: int.tryParse(_sessionMinutes.text.trim()) ?? 30,
      timeZone:
          ref.read(notificationPrefsProvider).value?.timeZone ?? 'Africa/Lagos',
      summaryFrequency: _summaryFrequency,
    );
    try {
      final currentPrefs =
          ref.read(notificationPrefsProvider).value ??
          const NotificationPrefs();
      // Ask for browser permission first, while the Save button still carries
      // the user gesture required by browsers for notification prompts.
      if (WebPushService.instance.supported &&
          _webPushEnabled &&
          currentPrefs.webPushAvailable) {
        final subscription = await WebPushService.instance.subscribe(
          currentPrefs.webPushPublicKey,
        );
        if (subscription == null) {
          if (!currentPrefs.webPushEnabled && mounted) {
            Toast.error(
              context,
              'Allow browser notifications to turn web reminders on.',
            );
          }
          if (!currentPrefs.webPushEnabled) return;
        } else {
          await client.post('/me/web-push-subscription', body: subscription);
        }
      } else if (WebPushService.instance.supported &&
          !_webPushEnabled &&
          currentPrefs.webPushEnabled) {
        await client.delete('/me/web-push-subscription');
        await WebPushService.instance.unsubscribe();
      }
      if (_phoneRemindersEnabled && PhoneReminderService.instance.supported) {
        final permissionGranted = await PhoneReminderService.instance
            .requestPermission();
        if (!permissionGranted) {
          if (mounted) {
            Toast.error(
              context,
              'Allow notifications on your phone to turn this on.',
            );
          }
          return;
        }
      }
      await client.put('/me/notification-preferences', body: prefs.toJson());
      await PhoneReminderService.instance.sync(
        dailyEnabled: _dailyReminderEnabled,
        phoneEnabled: _phoneRemindersEnabled,
        time: prefs.dailyReminderTime,
        timeZone: prefs.timeZone,
      );
      ref.invalidate(notificationPrefsProvider);
      if (mounted) Toast.success(context, 'Notification preferences saved.');
    } on ApiException catch (e) {
      if (mounted) Toast.error(context, e.fieldError ?? e.message);
    } catch (_) {
      if (mounted) {
        Toast.error(context, 'Unable to save preferences just now.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationPrefsProvider);
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: SkeletonBox(height: 280, radius: 14),
      ),
      error: (e, _) => ErrorState(
        error: e,
        compact: true,
        onRetry: () => ref.invalidate(notificationPrefsProvider),
      ),
      data: (prefs) {
        if (!_initialized) _initFrom(prefs);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSwitchRow(
              label: 'Email notifications',
              subtitle: 'Security and payment emails stay on by default.',
              value: _emailEnabled,
              onChanged: (v) => setState(() => _emailEnabled = v),
            ),
            if (_emailEnabled) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Email categories',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              AppSwitchRow(
                label: 'Account',
                subtitle: 'Welcome, password changes, and new device sign-ins.',
                value: _emailAccount,
                onChanged: (v) => setState(() => _emailAccount = v),
              ),
              AppSwitchRow(
                label: 'Reminders',
                subtitle: 'Optional reminder emails. Phone and in-app reminders are separate.',
                value: _emailReminders,
                onChanged: (v) => setState(() => _emailReminders = v),
              ),
              AppSwitchRow(
                label: 'Progress',
                subtitle: 'Weekly summaries, streaks, and completed goals.',
                value: _emailProgress,
                onChanged: (v) => setState(() => _emailProgress = v),
              ),
              AppSwitchRow(
                label: 'Accountability',
                subtitle: 'Partner comments and reports due.',
                value: _emailAccountability,
                onChanged: (v) => setState(() => _emailAccountability = v),
              ),
              AppSwitchRow(
                label: 'Announcements',
                subtitle: 'Devotionals, programmes, events, and app updates.',
                value: _emailAnnouncements,
                onChanged: (v) => setState(() => _emailAnnouncements = v),
              ),
              AppSwitchRow(
                label: 'Payments',
                subtitle:
                    'Successful or failed payments and subscription reminders.',
                value: _emailPayments,
                onChanged: (v) => setState(() => _emailPayments = v),
              ),
            ],
            AppSwitchRow(
              label: 'Daily Bible reading and prayer reminders',
              subtitle: 'A gentle nudge for your Bible reading and prayer.',
              value: _dailyReminderEnabled,
              onChanged: (v) => setState(() => _dailyReminderEnabled = v),
            ),
            if (_dailyReminderEnabled) ...[
              if (PhoneReminderService.instance.supported)
                AppSwitchRow(
                  label: 'Phone notifications',
                  subtitle: 'Show this reminder even when MyGrowth is closed.',
                  value: _phoneRemindersEnabled,
                  onChanged: (v) => setState(() => _phoneRemindersEnabled = v),
                ),
              if (WebPushService.instance.supported)
                AppSwitchRow(
                  label: 'PWA web push notifications',
                  subtitle: prefs.webPushAvailable
                      ? 'Show reminders in your browser or installed PWA when it is closed.'
                      : 'The backend needs VAPID keys before web push can be enabled.',
                  value: _webPushEnabled,
                  onChanged: prefs.webPushAvailable || _webPushEnabled
                      ? (v) => setState(() => _webPushEnabled = v)
                      : null,
                ),
              AppTextField(
                label: 'Daily reminder time (HH:MM)',
                controller: _reminderTime,
                hint: '06:00',
                keyboardType: TextInputType.datetime,
              ),
              const SizedBox(height: fieldGap),
            ],
            AppSwitchRow(
              label: 'Weekly report reminder',
              value: _weeklyReportReminder,
              onChanged: (v) => setState(() => _weeklyReportReminder = v),
            ),
            AppSwitchRow(
              label: 'Monthly report reminder',
              value: _monthlyReportReminder,
              onChanged: (v) => setState(() => _monthlyReportReminder = v),
            ),
            AppSwitchRow(
              label: 'Prayer session reminders',
              subtitle: 'Get reminded before prayer-partner sessions.',
              value: _sessionReminders,
              onChanged: (v) => setState(() => _sessionReminders = v),
            ),
            if (_sessionReminders) ...[
              AppTextField(
                label: 'Remind me this many minutes before',
                controller: _sessionMinutes,
                hint: '30',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: fieldGap),
            ],
            AppDropdown<String>(
              label: 'Email summary frequency',
              value: _summaryFrequency,
              items: const [
                DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')),
                DropdownMenuItem(value: 'OFF', child: Text('Off')),
              ],
              onChanged: (v) =>
                  setState(() => _summaryFrequency = v ?? 'DAILY'),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Save preferences',
              icon: Icons.save_outlined,
              busy: _busy,
              expand: true,
              onPressed: _save,
            ),
          ],
        );
      },
    );
  }
}
