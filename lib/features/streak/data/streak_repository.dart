import 'package:shared_preferences/shared_preferences.dart';

class StreakState {
  const StreakState({
    required this.currentStreak,
    required this.lastVisitDateKey,
  });

  final int currentStreak;
  final String? lastVisitDateKey;

  /// رقم اليوم داخل دورة الـ 7 أيام (0..7)
  int get cycleProgress {
    if (currentStreak <= 0) return 0;
    final mod = currentStreak % 7;
    return mod == 0 ? 7 : mod;
  }

  bool get isWeekCompleted => currentStreak > 0 && currentStreak % 7 == 0;

  int get completedWeeks => currentStreak ~/ 7;

  static const StreakState empty = StreakState(
    currentStreak: 0,
    lastVisitDateKey: null,
  );
}

/// مستودع شريط «تابع تطورك» (سلسلة التفاعل اليومية 1–7 أيام)
class StreakRepository {
  const StreakRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _keyCount = 'streak_current_count';
  static const String _keyLastDate = 'streak_last_visit_date';

  StreakState load() {
    final count = _prefs.getInt(_keyCount) ?? 0;
    final lastDate = _prefs.getString(_keyLastDate);
    return StreakState(currentStreak: count, lastVisitDateKey: lastDate);
  }

  /// تسجيل فتح التطبيق اليومي بشكل تلقائي دون تكرار في نفس اليوم
  Future<StreakState> recordDailyVisit(DateTime now) async {
    final todayKey = formatDateKey(now);
    final current = load();

    if (current.lastVisitDateKey == todayKey && current.currentStreak > 0) {
      return current;
    }

    int nextCount = 1;
    if (current.lastVisitDateKey != null && current.currentStreak > 0) {
      final previous = parseDateKey(current.lastVisitDateKey!);
      if (previous != null) {
        final todayDate = DateTime(now.year, now.month, now.day);
        final diffDays = todayDate.difference(previous).inDays;
        if (diffDays == 1) {
          nextCount = current.currentStreak + 1;
        } else if (diffDays == 0) {
          nextCount = current.currentStreak;
        } else {
          nextCount = 1;
        }
      }
    }

    await _prefs.setInt(_keyCount, nextCount);
    await _prefs.setString(_keyLastDate, todayKey);
    return StreakState(currentStreak: nextCount, lastVisitDateKey: todayKey);
  }

  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
