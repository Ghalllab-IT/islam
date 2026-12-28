import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/khatmah/data/khatmah_repository.dart';
import 'package:islam/features/khatmah/domain/khatmah_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('KhatmahPlan & KhatmahRepository', () {
    test('calculates 30-day Khatmah daily Wird and 5-prayer split accurately', () {
      final plan = KhatmahPlan.create(totalDays: 30);
      expect(plan.pagesRead, 0);
      expect(plan.pagesRemaining, 604);
      expect(plan.dailyTargetPages, 21); // ceil(604 / 30) = 21
      expect(plan.todayStartPage, 1);
      expect(plan.todayEndPage, 21);
      expect(plan.pagesPerPrayer, 5); // ceil(21 / 5) = 5

      final afterDay1 = plan.completeTodayWird();
      expect(afterDay1.pagesRead, 21);
      expect(afterDay1.todayStartPage, 22);
      expect(afterDay1.todayEndPage, 42);
      expect(afterDay1.completedWirdsCount, 1);
    });

    test('completes Khatmah cleanly at page 604', () {
      var plan = KhatmahPlan.create(totalDays: 15);
      int guard = 0;
      while (!plan.isCompleted && guard < 20) {
        plan = plan.completeTodayWird();
        guard++;
      }
      expect(plan.isCompleted, isTrue);
      expect(plan.pagesRead, 604);
      expect(plan.pagesRemaining, 0);
      expect(plan.progressPercent, 100);
    });

    test('persists and reloads KhatmahPlan in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = KhatmahRepository(prefs);

      expect(repo.load(), isNull);

      final created = KhatmahPlan.create(
        totalDays: 60,
        reminderEnabled: true,
        reminderHour: 21,
        reminderMinute: 30,
      ).completeTodayWird();

      await repo.save(created);
      final loaded = repo.load();
      expect(loaded, isNotNull);
      expect(loaded!.totalDays, 60);
      expect(loaded.completedWirdsCount, 1);
      expect(loaded.reminderEnabled, isTrue);
      expect(loaded.reminderHour, 21);
      expect(loaded.reminderMinute, 30);
    });
  });
}
