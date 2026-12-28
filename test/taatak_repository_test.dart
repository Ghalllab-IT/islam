import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/taatak/data/taatak_repository.dart';
import 'package:islam/features/taatak/presentation/taatak_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TaatakRepository & TaatakNotifier', () {
    test('persists daily worship items, auto-marks prayer on congregation, and builds 7-day trend', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      final notifier = c1.read(taatakProvider.notifier);

      await notifier.toggleCongregation('2026-12-28', 'prayer_fajr');
      await notifier.toggleItem('2026-12-28', 'sunnah_duha');
      await notifier.toggleItem('2026-12-27', 'wird_quran');

      final dayToday = c1.read(taatakProvider)['2026-12-28']!;
      expect(dayToday.completedIds.contains('prayer_fajr'), isTrue);
      expect(dayToday.congregationIds.contains('prayer_fajr'), isTrue);
      expect(dayToday.completedCount, 2);
      c1.dispose();

      // إعادة التحميل من SharedPreferences للتحقق من الحفظ
      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);
      final reloaded = c2.read(taatakProvider);
      expect(reloaded['2026-12-28']?.completedCount, 2);
      expect(reloaded['2026-12-27']?.completedCount, 1);

      final weekly = TaatakRepository.buildLast7Days(
        reloaded,
        DateTime(2026, 12, 28),
      );
      expect(weekly.length, 7);
      expect(weekly.last.isToday, isTrue);
      expect(weekly.last.completedCount, 2);
      expect(weekly[5].completedCount, 1);
    });
  });
}
