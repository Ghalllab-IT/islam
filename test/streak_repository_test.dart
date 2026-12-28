import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('StreakRepository', () {
    test('increments on consecutive days, stays idempotent same day, resets on gap', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = StreakRepository(prefs);

      // اليوم الأول
      final day1 = await repo.recordDailyVisit(DateTime(2026, 12, 20, 8, 0));
      expect(day1.currentStreak, 1);
      expect(day1.cycleProgress, 1);
      expect(day1.isWeekCompleted, isFalse);

      // زيارة ثانية في نفس اليوم لا تضاعف العداد
      final sameDay = await repo.recordDailyVisit(DateTime(2026, 12, 20, 21, 0));
      expect(sameDay.currentStreak, 1);

      // 6 أيام متتالية أخرى حتى إكمال الأسبوع (7 أيام)
      StreakState latest = sameDay;
      for (int i = 1; i <= 6; i++) {
        latest = await repo.recordDailyVisit(DateTime(2026, 12, 20 + i, 9, 0));
      }
      expect(latest.currentStreak, 7);
      expect(latest.cycleProgress, 7);
      expect(latest.isWeekCompleted, isTrue);

      // اليوم الثامن يبدأ دورة أسبوعية جديدة مع الاحتفاظ بالمجموع
      final day8 = await repo.recordDailyVisit(DateTime(2026, 12, 27, 9, 0));
      expect(day8.currentStreak, 8);
      expect(day8.cycleProgress, 1);

      // الانقطاع ليومين يعيد السلسلة إلى 1
      final afterGap = await repo.recordDailyVisit(DateTime(2026, 12, 30, 9, 0));
      expect(afterGap.currentStreak, 1);
    });
  });
}
