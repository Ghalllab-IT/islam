import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/calendar/data/calendar_service.dart';
import 'package:islam/features/calendar/domain/calendar_models.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';

final calendarServiceProvider = Provider<CalendarService>(
  (ref) => CalendarService(hijriService: ref.watch(hijriDateServiceProvider)),
);

/// إدارة تذكيرات المناسبات الإسلامية والأيام البيض الاختيارية (محفوظة محلياً)
class OccasionRemindersNotifier extends Notifier<Set<String>> {
  static const _kEnabledIds = 'calendar_enabled_occasion_ids';

  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getStringList(_kEnabledIds) ?? const [];
    return Set<String>.unmodifiable(saved.toSet());
  }

  Future<void> toggleOccasion(IslamicOccasion occasion) async {
    final next = Set<String>.from(state);
    final notif = ref.read(prayerNotificationServiceProvider);

    if (next.contains(occasion.id)) {
      next.remove(occasion.id);
      await notif.cancelOccasionReminder(occasion.notificationId);
    } else {
      next.add(occasion.id);
      await notif.requestNotificationPermissionOnly();
      // التذكير الساعة 8:00 صباحاً قبل المناسبة بيوم (أو صباح يوم المناسبة إن كانت غداً/اليوم)
      final reminderDay = occasion.daysRemaining >= 2
          ? occasion.gregorianDate.subtract(const Duration(days: 1))
          : occasion.gregorianDate;
      final fireAt = DateTime(
        reminderDay.year,
        reminderDay.month,
        reminderDay.day,
        8,
        0,
      );
      await notif.scheduleOccasionReminder(
        id: occasion.notificationId,
        title: 'تذكير: ${occasion.title} 🌙',
        body: occasion.description,
        scheduledAt: fireAt,
      );
    }

    state = Set<String>.unmodifiable(next);
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_kEnabledIds, next.toList(growable: false));
  }
}

final occasionRemindersProvider =
    NotifierProvider<OccasionRemindersNotifier, Set<String>>(
  OccasionRemindersNotifier.new,
);
