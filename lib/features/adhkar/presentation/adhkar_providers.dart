import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/adhkar/data/adhkar_repository.dart';
import 'package:islam/features/adhkar/data/adhkar_storage_repository.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/streak/data/streak_repository.dart';

final adhkarRepositoryProvider = Provider<AdhkarRepository>(
  (ref) => AdhkarRepository(),
);

final adhkarStorageRepositoryProvider = Provider<AdhkarStorageRepository>(
  (ref) => AdhkarStorageRepository(ref.watch(sharedPreferencesProvider)),
);

final adhkarBundleProvider = FutureProvider<AdhkarBundle>((ref) async {
  final base = await ref.watch(adhkarRepositoryProvider).loadBundle();
  final patches = ref.watch(
    remoteConfigProvider.select((s) => s.config.adhkarTextPatches),
  );
  final dynamicItems = ref.watch(
    dynamicContentProvider.select((s) => s.adhkar),
  );
  final patched = patches.isEmpty
      ? base
      : AdhkarRepository.applyRemotePatches(base, patches);
  return DynamicContentNotifier.mergeIntoBundle(patched, dynamicItems);
});

class AdhkarPrefsNotifier extends Notifier<AdhkarPreferences> {
  @override
  AdhkarPreferences build() {
    return ref.watch(adhkarStorageRepositoryProvider).loadPreferences();
  }

  Future<void> _update(AdhkarPreferences next) async {
    state = next;
    await ref.read(adhkarStorageRepositoryProvider).savePreferences(next);
  }

  Future<void> setViewMode(AdhkarViewMode mode) =>
      _update(state.copyWith(viewMode: mode));

  Future<void> setConciseMode(bool concise) =>
      _update(state.copyWith(conciseMode: concise));

  Future<void> toggleShowEvidence() =>
      _update(state.copyWith(showEvidence: !state.showEvidence));

  Future<void> setFontSize(double size) =>
      _update(state.copyWith(fontSize: size));

  Future<void> toggleHaptic() =>
      _update(state.copyWith(hapticEnabled: !state.hapticEnabled));

  Future<void> setDailyGoalCategories(int count) =>
      _update(state.copyWith(dailyGoalCategories: count));
}

final adhkarPrefsProvider =
    NotifierProvider<AdhkarPrefsNotifier, AdhkarPreferences>(
  AdhkarPrefsNotifier.new,
);

class DailyAdhkarProgressNotifier extends Notifier<DailyAdhkarProgress> {
  @override
  DailyAdhkarProgress build() {
    return ref.watch(adhkarStorageRepositoryProvider).loadDailyProgress();
  }

  Future<void> recordTap() async {
    final todayKey = StreakRepository.formatDateKey(DateTime.now());
    final base = state.dateKey == todayKey
        ? state
        : DailyAdhkarProgress(
            dateKey: todayKey,
            completedCategoryIds: const {},
            tapsToday: 0,
          );
    final next = base.copyWith(tapsToday: base.tapsToday + 1);
    state = next;
    await ref.read(adhkarStorageRepositoryProvider).saveDailyProgress(next);
  }

  Future<void> markCategoryCompleted(String categoryId) async {
    final todayKey = StreakRepository.formatDateKey(DateTime.now());
    final base = state.dateKey == todayKey
        ? state
        : DailyAdhkarProgress(
            dateKey: todayKey,
            completedCategoryIds: const {},
            tapsToday: 0,
          );
    final nextSet = Set<String>.from(base.completedCategoryIds)..add(categoryId);
    final next = base.copyWith(
      completedCategoryIds: Set<String>.unmodifiable(nextSet),
    );
    state = next;
    await ref.read(adhkarStorageRepositoryProvider).saveDailyProgress(next);
  }
}

final dailyAdhkarProgressProvider =
    NotifierProvider<DailyAdhkarProgressNotifier, DailyAdhkarProgress>(
  DailyAdhkarProgressNotifier.new,
);

class CustomAdhkarNotifier extends Notifier<Map<String, List<DhikrItem>>> {
  @override
  Map<String, List<DhikrItem>> build() {
    return ref
        .watch(adhkarStorageRepositoryProvider)
        .loadCustomAdhkarByCategory();
  }

  Future<void> addCustomDhikr({
    required String categoryId,
    required String text,
    required int repeatCount,
    String evidence = '',
  }) async {
    final item = DhikrItem(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      text: text.trim(),
      repeatCount: repeatCount.clamp(1, 1000),
      evidence: evidence.trim().isEmpty ? 'ذكر مضاف بواسطة المستخدم.' : evidence.trim(),
      isEssential: true,
      isCustom: true,
    );
    final next = Map<String, List<DhikrItem>>.from(state);
    next[categoryId] = [...(next[categoryId] ?? const []), item];
    state = Map<String, List<DhikrItem>>.unmodifiable(next);
    await ref
        .read(adhkarStorageRepositoryProvider)
        .saveCustomAdhkarByCategory(state);
  }

  Future<void> deleteCustomDhikr(String categoryId, String itemId) async {
    final next = Map<String, List<DhikrItem>>.from(state);
    final list = (next[categoryId] ?? const [])
        .where((i) => i.id != itemId)
        .toList(growable: false);
    next[categoryId] = list;
    state = Map<String, List<DhikrItem>>.unmodifiable(next);
    await ref
        .read(adhkarStorageRepositoryProvider)
        .saveCustomAdhkarByCategory(state);
  }
}

final customAdhkarProvider =
    NotifierProvider<CustomAdhkarNotifier, Map<String, List<DhikrItem>>>(
  CustomAdhkarNotifier.new,
);

class PersonalDuasNotifier extends Notifier<List<DhikrItem>> {
  @override
  List<DhikrItem> build() {
    return ref.watch(adhkarStorageRepositoryProvider).loadPersonalDuas();
  }

  Future<void> addDua(String text, {String note = ''}) async {
    final item = DhikrItem(
      id: 'my_dua_${DateTime.now().millisecondsSinceEpoch}',
      text: text.trim(),
      repeatCount: 1,
      evidence: note.trim().isEmpty ? 'دعاء خاص محفوظ محلياً.' : note.trim(),
      isCustom: true,
    );
    state = List<DhikrItem>.unmodifiable([item, ...state]);
    await ref.read(adhkarStorageRepositoryProvider).savePersonalDuas(state);
  }

  Future<void> deleteDua(String id) async {
    state = List<DhikrItem>.unmodifiable(state.where((d) => d.id != id));
    await ref.read(adhkarStorageRepositoryProvider).savePersonalDuas(state);
  }
}

final personalDuasProvider =
    NotifierProvider<PersonalDuasNotifier, List<DhikrItem>>(
  PersonalDuasNotifier.new,
);

class AdhkarReminderNotifier extends Notifier<AdhkarReminderConfig> {
  @override
  AdhkarReminderConfig build() {
    return ref.watch(adhkarStorageRepositoryProvider).loadReminderConfig();
  }

  Future<void> update(AdhkarReminderConfig next) async {
    state = next;
    await ref.read(adhkarStorageRepositoryProvider).saveReminderConfig(next);
    await syncNotifications();
  }

  /// حساب وقت إشعار أذكار المساء الفعلي (قبل أذان المغرب بـ 15 دقيقة تلقائياً أو الوقت المخصص)
  static DateTime resolveEveningReminderTime({
    required AdhkarReminderConfig config,
    required DailyPrayerSchedule schedule,
  }) {
    return config.eveningAutoBeforeMaghrib
        ? schedule.maghrib.subtract(const Duration(minutes: 15))
        : DateTime(2026, 1, 1, config.eveningHour, config.eveningMinute);
  }

  Future<void> syncNotifications({bool requestPermissionsIfNeeded = true}) async {
    final notif = ref.read(prayerNotificationServiceProvider);
    final schedule = ref.read(todayScheduleProvider);
    final c = state;

    if (requestPermissionsIfNeeded &&
        (c.morningEnabled || c.eveningEnabled || c.sleepEnabled)) {
      await notif.requestPermissions();
    }

    if (c.morningEnabled) {
      final t = c.morningAutoAfterFajr
          ? schedule.fajr.add(const Duration(minutes: 15))
          : DateTime(2026, 1, 1, c.morningHour, c.morningMinute);
      await notif.scheduleAdhkarReminder(
        id: PrayerNotificationService.adhkarMorningReminderId,
        title: 'أذكار الصباح ☀️',
        body: 'ابدأ يومك بحفظ الله وبركته مع أذكار الصباح',
        hour: t.hour,
        minute: t.minute,
      );
    } else {
      await notif.cancelAdhkarReminder(
        PrayerNotificationService.adhkarMorningReminderId,
      );
    }

    if (c.eveningEnabled) {
      final t = resolveEveningReminderTime(config: c, schedule: schedule);
      await notif.scheduleAdhkarReminder(
        id: PrayerNotificationService.adhkarEveningReminderId,
        title: 'أذكار المساء 🌙',
        body: c.eveningAutoBeforeMaghrib
            ? 'تبقّى ربع ساعة على أذان المغرب — حصّن مساءك بأذكار المساء وطمأنينة القلب'
            : 'حصّن مساءك بذكر الله وطمأنينة القلب',
        hour: t.hour,
        minute: t.minute,
      );
    } else {
      await notif.cancelAdhkarReminder(
        PrayerNotificationService.adhkarEveningReminderId,
      );
    }

    if (c.sleepEnabled) {
      await notif.scheduleAdhkarReminder(
        id: PrayerNotificationService.adhkarSleepReminderId,
        title: 'أذكار النوم ✨',
        body: 'اختم يومك بأذكار النوم وآية الكرسي',
        hour: c.sleepHour,
        minute: c.sleepMinute,
      );
    } else {
      await notif.cancelAdhkarReminder(
        PrayerNotificationService.adhkarSleepReminderId,
      );
    }
  }
}

final adhkarReminderProvider =
    NotifierProvider<AdhkarReminderNotifier, AdhkarReminderConfig>(
  AdhkarReminderNotifier.new,
);
