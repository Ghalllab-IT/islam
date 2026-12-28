import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/app.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await PrayerNotificationService.ensureTimezonesInitialized();
  final prefs = await SharedPreferences.getInstance();

  final notificationService = PrayerNotificationService();
  await notificationService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const IslamApp(),
    ),
  );
}
