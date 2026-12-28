import 'dart:convert';

import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdhkarStorageRepository {
  const AdhkarStorageRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kViewMode = 'adhkar_view_mode';
  static const _kConciseMode = 'adhkar_concise_mode';
  static const _kShowEvidence = 'adhkar_show_evidence';
  static const _kFontSize = 'adhkar_font_size';
  static const _kHaptic = 'adhkar_haptic_enabled';
  static const _kDailyGoal = 'adhkar_daily_goal_categories';
  static const _kProgressDate = 'adhkar_progress_date';
  static const _kCompletedCats = 'adhkar_completed_cats';
  static const _kTapsToday = 'adhkar_taps_today';
  static const _kCustomByCat = 'adhkar_custom_items_by_cat';
  static const _kPersonalDuas = 'adhkar_personal_duas_json';
  static const _kReminders = 'adhkar_reminders_json';

  AdhkarPreferences loadPreferences() {
    final defaults = AdhkarPreferences.defaults();
    return AdhkarPreferences(
      viewMode: AdhkarViewMode.fromKey(_prefs.getString(_kViewMode)),
      conciseMode: _prefs.getBool(_kConciseMode) ?? defaults.conciseMode,
      showEvidence: _prefs.getBool(_kShowEvidence) ?? defaults.showEvidence,
      fontSize:
          (_prefs.getDouble(_kFontSize) ?? defaults.fontSize).clamp(16.0, 30.0),
      hapticEnabled: _prefs.getBool(_kHaptic) ?? defaults.hapticEnabled,
      dailyGoalCategories:
          (_prefs.getInt(_kDailyGoal) ?? defaults.dailyGoalCategories)
              .clamp(1, 5),
    );
  }

  Future<void> savePreferences(AdhkarPreferences prefs) async {
    await _prefs.setString(_kViewMode, prefs.viewMode.key);
    await _prefs.setBool(_kConciseMode, prefs.conciseMode);
    await _prefs.setBool(_kShowEvidence, prefs.showEvidence);
    await _prefs.setDouble(_kFontSize, prefs.fontSize);
    await _prefs.setBool(_kHaptic, prefs.hapticEnabled);
    await _prefs.setInt(_kDailyGoal, prefs.dailyGoalCategories);
  }

  DailyAdhkarProgress loadDailyProgress([DateTime? now]) {
    final todayKey = StreakRepository.formatDateKey(now ?? DateTime.now());
    final savedDate = _prefs.getString(_kProgressDate);
    if (savedDate != todayKey) {
      return DailyAdhkarProgress(
        dateKey: todayKey,
        completedCategoryIds: const {},
        tapsToday: 0,
      );
    }
    final completed = (_prefs.getStringList(_kCompletedCats) ?? const []).toSet();
    final taps = _prefs.getInt(_kTapsToday) ?? 0;
    return DailyAdhkarProgress(
      dateKey: todayKey,
      completedCategoryIds: Set<String>.unmodifiable(completed),
      tapsToday: taps,
    );
  }

  Future<void> saveDailyProgress(DailyAdhkarProgress progress) async {
    await _prefs.setString(_kProgressDate, progress.dateKey);
    await _prefs.setStringList(
      _kCompletedCats,
      progress.completedCategoryIds.toList(growable: false),
    );
    await _prefs.setInt(_kTapsToday, progress.tapsToday);
  }

  Map<String, List<DhikrItem>> loadCustomAdhkarByCategory() {
    final raw = _prefs.getString(_kCustomByCat);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries)
          entry.key: (entry.value as List<dynamic>)
              .map(
                (e) => DhikrItem.fromStorageJson(e as Map<String, dynamic>),
              )
              .toList(growable: false),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveCustomAdhkarByCategory(
    Map<String, List<DhikrItem>> data,
  ) async {
    final encoded = {
      for (final entry in data.entries)
        entry.key:
            entry.value.map((i) => i.toStorageJson()).toList(growable: false),
    };
    await _prefs.setString(_kCustomByCat, jsonEncode(encoded));
  }

  List<DhikrItem> loadPersonalDuas() {
    final raw = _prefs.getString(_kPersonalDuas);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => DhikrItem.fromStorageJson(e as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePersonalDuas(List<DhikrItem> duas) async {
    await _prefs.setString(
      _kPersonalDuas,
      jsonEncode(duas.map((d) => d.toStorageJson()).toList(growable: false)),
    );
  }

  AdhkarReminderConfig loadReminderConfig() {
    final raw = _prefs.getString(_kReminders);
    if (raw == null || raw.isEmpty) return AdhkarReminderConfig.defaults();
    try {
      return AdhkarReminderConfig.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return AdhkarReminderConfig.defaults();
    }
  }

  Future<void> saveReminderConfig(AdhkarReminderConfig config) async {
    await _prefs.setString(_kReminders, jsonEncode(config.toJson()));
  }
}
