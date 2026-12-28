import 'dart:convert';

import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:islam/features/taatak/domain/taatak_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مستودع سجل «طاعاتك» اليومي المحلي (خصوصية تامة 100% داخل جهاز المستخدم)
class TaatakRepository {
  const TaatakRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kRecords = 'taatak_daily_records_v1';
  static const int _maxStoredDays = 60;

  Map<String, DailyTaatakRecord> loadAll() {
    final raw = _prefs.getString(_kRecords);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return Map<String, DailyTaatakRecord>.unmodifiable({
        for (final entry in decoded.entries)
          entry.key: DailyTaatakRecord.fromJson(
            entry.key,
            entry.value as Map<String, dynamic>,
          ),
      });
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveAll(Map<String, DailyTaatakRecord> records) async {
    // الاحتفاظ بآخر 60 يوماً فقط للحفاظ على سرعة وخفة التخزين
    final sortedKeys = records.keys.toList()..sort();
    final trimmedKeys = sortedKeys.length > _maxStoredDays
        ? sortedKeys.sublist(sortedKeys.length - _maxStoredDays)
        : sortedKeys;
    final encoded = {
      for (final k in trimmedKeys) k: records[k]!.toJson(),
    };
    await _prefs.setString(_kRecords, jsonEncode(encoded));
  }

  /// بناء ملخص آخر 7 أيام للرسم البياني الأسبوعي
  static List<WeeklyTaatakDay> buildLast7Days(
    Map<String, DailyTaatakRecord> records, [
    DateTime? now,
  ]) {
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final result = <WeeklyTaatakDay>[];

    for (int i = 6; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      final key = StreakRepository.formatDateKey(date);
      final rec = records[key] ?? DailyTaatakRecord.empty(key);
      final fullName = ArabicFormatters.weekdayAr(date);
      final shortName = fullName.replaceFirst('ال', '');
      result.add(
        WeeklyTaatakDay(
          dateKey: key,
          weekdayShort: shortName,
          ratio: rec.completionRatio,
          completedCount: rec.completedCount,
          isToday: i == 0,
        ),
      );
    }

    return List<WeeklyTaatakDay>.unmodifiable(result);
  }
}
