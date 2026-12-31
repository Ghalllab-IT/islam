import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';
import 'package:islam/features/notifications/data/smart_reminders_repository.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';

final prayerNotificationServiceProvider = Provider<PrayerNotificationService>(
  (ref) => PrayerNotificationService(
    calculator: ref.watch(prayerCalculatorProvider),
  ),
);

/// يراقب تغيّر الإعدادات المحلية والسحابية (KB) المؤثرة على المواقيت ويعيد جدولة الأذان تلقائياً بالخلفية
final notificationSyncProvider = Provider<void>((ref) {
  final service = ref.watch(prayerNotificationServiceProvider);
  final settings = ref.watch(settingsProvider);
  final remoteConfig = ref.watch(remoteConfigProvider).config;

  if (settings.onboardingCompleted) {
    final override = remoteConfig.resolvePrayerRule(
      method: settings.calculationMethod,
      location: settings.location,
    );
    service.rescheduleAll(settings, remoteOverride: override);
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

/// يراقب تغيّر جدول الصلوات وإعدادات تذكيرات الأذكار ليبقي إشعار أذكار المساء (قبل المغرب بربع ساعة) والصباح محدّثاً تلقائياً
final adhkarRemindersSyncProvider = Provider<void>((ref) {
  final appSettings = ref.watch(settingsProvider);
  final config = ref.watch(adhkarReminderProvider);
  final schedule = ref.watch(todayScheduleProvider);
  final notif = ref.watch(prayerNotificationServiceProvider);

  if (!appSettings.onboardingCompleted) return;

  if (config.morningEnabled) {
    final t = config.morningAutoAfterFajr
        ? schedule.fajr.add(const Duration(minutes: 15))
        : DateTime(2026, 1, 1, config.morningHour, config.morningMinute);
    notif.scheduleAdhkarReminder(
      id: PrayerNotificationService.adhkarMorningReminderId,
      title: 'أذكار الصباح ☀️',
      body: 'ابدأ يومك بحفظ الله وبركته مع أذكار الصباح',
      hour: t.hour,
      minute: t.minute,
    );
  } else {
    notif.cancelAdhkarReminder(PrayerNotificationService.adhkarMorningReminderId);
  }

  if (config.eveningEnabled) {
    final t = AdhkarReminderNotifier.resolveEveningReminderTime(
      config: config,
      schedule: schedule,
    );
    notif.scheduleAdhkarReminder(
      id: PrayerNotificationService.adhkarEveningReminderId,
      title: 'أذكار المساء 🌙',
      body: config.eveningAutoBeforeMaghrib
          ? 'تبقّى ربع ساعة على أذان المغرب — حصّن مساءك بأذكار المساء وطمأنينة القلب'
          : 'حصّن مساءك بذكر الله وطمأنينة القلب',
      hour: t.hour,
      minute: t.minute,
    );
  } else {
    notif.cancelAdhkarReminder(PrayerNotificationService.adhkarEveningReminderId);
  }

  if (config.sleepEnabled) {
    notif.scheduleAdhkarReminder(
      id: PrayerNotificationService.adhkarSleepReminderId,
      title: 'أذكار النوم ✨',
      body: 'اختم يومك بأذكار النوم وآية الكرسي',
      hour: config.sleepHour,
      minute: config.sleepMinute,
    );
  } else {
    notif.cancelAdhkarReminder(PrayerNotificationService.adhkarSleepReminderId);
  }
});
