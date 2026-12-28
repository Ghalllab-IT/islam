import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/notifications/domain/smart_reminders_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SmartRemindersRepository {
  const SmartRemindersRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _storageKey = 'smart_reminders_settings_v1';

  SmartRemindersSettings load() {
    return SmartRemindersSettings.fromJsonString(_prefs.getString(_storageKey));
  }

  Future<void> save(SmartRemindersSettings settings) async {
    await _prefs.setString(_storageKey, settings.toJsonString());
  }
}

final smartRemindersRepositoryProvider = Provider<SmartRemindersRepository>(
  (ref) => SmartRemindersRepository(ref.watch(sharedPreferencesProvider)),
);

class SmartRemindersNotifier extends Notifier<SmartRemindersSettings> {
  @override
  SmartRemindersSettings build() {
    return ref.watch(smartRemindersRepositoryProvider).load();
  }

  Future<void> _update(SmartRemindersSettings next) async {
    state = next;
    await ref.read(smartRemindersRepositoryProvider).save(next);
  }

  Future<void> setPeriodicEnabled(bool enabled) =>
      _update(state.copyWith(periodicEnabled: enabled));

  Future<void> setPeriodicIntervalHours(int hours) =>
      _update(state.copyWith(periodicIntervalHours: hours));

  Future<void> setQuietHours(int startHour, int endHour) => _update(
        state.copyWith(quietStartHour: startHour, quietEndHour: endHour),
      );

  Future<void> setCategoryEnabled(SmartReminderKind kind, bool enabled) {
    final next = switch (kind) {
      SmartReminderKind.tasbih => state.copyWith(includeTasbih: enabled),
      SmartReminderKind.dua => state.copyWith(includeDuas: enabled),
      SmartReminderKind.salawat => state.copyWith(includeSalawat: enabled),
      _ => state,
    };
    // ضمان بقاء تصنيف واحد على الأقل مفعّلاً عند تفعيل التذكير الدوري
    if (!next.includeTasbih && !next.includeDuas && !next.includeSalawat) {
      return _update(next.copyWith(periodicEnabled: false));
    }
    return _update(next);
  }

  Future<void> setFridayEnabled(bool enabled) =>
      _update(state.copyWith(fridayEnabled: enabled));

  Future<void> setFridayTime(int hour, int minute) =>
      _update(state.copyWith(fridayHour: hour, fridayMinute: minute));

  Future<void> setDuhaEnabled(bool enabled) =>
      _update(state.copyWith(duhaEnabled: enabled));

  Future<void> setDuhaTime(int hour, int minute) =>
      _update(state.copyWith(duhaHour: hour, duhaMinute: minute));

  Future<void> setQiyamEnabled(bool enabled) =>
      _update(state.copyWith(qiyamEnabled: enabled));

  Future<void> setQiyamTime(int hour, int minute) =>
      _update(state.copyWith(qiyamHour: hour, qiyamMinute: minute));
}

final smartRemindersProvider =
    NotifierProvider<SmartRemindersNotifier, SmartRemindersSettings>(
  SmartRemindersNotifier.new,
);
