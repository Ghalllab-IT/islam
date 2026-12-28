import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/khatmah/data/khatmah_repository.dart';
import 'package:islam/features/khatmah/domain/khatmah_models.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';

final khatmahRepositoryProvider = Provider<KhatmahRepository>(
  (ref) => KhatmahRepository(ref.watch(sharedPreferencesProvider)),
);

class KhatmahNotifier extends Notifier<KhatmahPlan?> {
  @override
  KhatmahPlan? build() {
    return ref.watch(khatmahRepositoryProvider).load();
  }

  Future<void> _persist(KhatmahPlan? next) async {
    state = next;
    await ref.read(khatmahRepositoryProvider).save(next);
    await _syncReminder(next);
  }

  Future<void> _syncReminder(KhatmahPlan? plan) async {
    final notif = ref.read(prayerNotificationServiceProvider);
    if (plan == null || !plan.reminderEnabled || plan.isCompleted) {
      await notif.cancelKhatmahReminder();
    } else {
      await notif.scheduleKhatmahDailyReminder(
        hour: plan.reminderHour,
        minute: plan.reminderMinute,
        wirdPages: plan.todayWirdPages,
      );
    }
  }

  Future<void> startNewPlan({
    required int totalDays,
    bool reminderEnabled = false,
    int reminderHour = 20,
    int reminderMinute = 0,
  }) {
    final plan = KhatmahPlan.create(
      totalDays: totalDays,
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
    return _persist(plan);
  }

  Future<void> completeTodayWird() async {
    final current = state;
    if (current == null) return;
    await _persist(current.completeTodayWird());
  }

  Future<void> updateDuration(int totalDays) async {
    final current = state;
    if (current == null) return;
    await _persist(current.copyWith(totalDays: totalDays));
  }

  Future<void> updateReminder({
    required bool enabled,
    int? hour,
    int? minute,
  }) async {
    final current = state;
    if (current == null) return;
    if (enabled) {
      await ref.read(prayerNotificationServiceProvider).requestPermissions();
    }
    await _persist(
      current.copyWith(
        reminderEnabled: enabled,
        reminderHour: hour ?? current.reminderHour,
        reminderMinute: minute ?? current.reminderMinute,
      ),
    );
  }

  Future<void> resetPlan() => _persist(null);
}

final khatmahProvider = NotifierProvider<KhatmahNotifier, KhatmahPlan?>(
  KhatmahNotifier.new,
);
