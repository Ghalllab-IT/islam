import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';

final prayerNotificationServiceProvider = Provider<PrayerNotificationService>(
  (ref) => PrayerNotificationService(
    calculator: ref.watch(prayerCalculatorProvider),
  ),
);

/// يراقب تغيّر الإعدادات المؤثرة على المواقيت والتنبيهات ويعيد الجدولة تلقائياً بالخلفية
final notificationSyncProvider = Provider<void>((ref) {
  final service = ref.watch(prayerNotificationServiceProvider);
  final settings = ref.watch(settingsProvider);

  if (settings.onboardingCompleted) {
    service.rescheduleAll(settings);
  }
});
