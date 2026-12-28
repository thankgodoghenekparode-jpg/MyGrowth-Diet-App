import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app/app.dart';
import 'core/performance/app_performance.dart';
import 'core/notifications/phone_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppPerformance.start();
  await PhoneReminderService.instance.initialize();

  // Keeps music playing when the app is backgrounded and exposes lock-screen /
  // notification controls on mobile. On web this is a harmless no-op.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.mygrowth.mygrowth_app.audio',
    androidNotificationChannelName: 'Music playback',
    androidNotificationOngoing: true,
    androidStopForegroundOnPause: false,
  );

  runApp(const ProviderScope(child: MyGrowthApp()));
  AppPerformance.markFirstFrame();
}
