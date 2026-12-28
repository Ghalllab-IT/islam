import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';
import 'package:islam/features/notifications/data/smart_reminders_repository.dart';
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

/// يراقب تغيّر إعدادات التذكيرات الدورية والسنن ويعيد جدولتها تلقائياً بالخلفية
final smartRemindersSyncProvider = Provider<void>((ref) {
  final service = ref.watch(prayerNotificationServiceProvider);
  final appSettings = ref.watch(settingsProvider);
  final smartSettings = ref.watch(smartRemindersProvider);

  if (appSettings.onboardingCompleted) {
    service.rescheduleSmartReminders(smartSettings);
  }
});
