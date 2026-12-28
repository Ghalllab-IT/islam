import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';

void main() {
  const service = HijriDateService();

  group('HijriDateService', () {
    test('converts Gregorian date to Umm al-Qura Hijri date accurately', () {
      final info = service.fromGregorian(DateTime(2026, 12, 28));
      expect(info.year, 1448);
      expect(info.month, 7); // رجب
      expect(info.monthNameAr, 'رجب');
      expect(info.day, inInclusiveRange(18, 20));
    });

    test('applies positive and negative Hijri day offsets', () {
      final base = service.fromGregorian(DateTime(2026, 12, 28));
      final plusOne = service.fromGregorian(
        DateTime(2026, 12, 28),
        hijriOffsetDays: 1,
      );
      final minusOne = service.fromGregorian(
        DateTime(2026, 12, 28),
        hijriOffsetDays: -1,
      );

      expect(plusOne.day, base.day + 1);
      expect(minusOne.day, base.day - 1);
    });

    test('computes Ramadan countdown before Ramadan and detects in-Ramadan', () {
      final beforeRamadan = service.ramadanCountdown(DateTime(2026, 12, 28));
      expect(beforeRamadan.isInRamadan, isFalse);
      expect(beforeRamadan.daysRemaining, inInclusiveRange(35, 50));

      // التحقق من اليوم الذي يوافق 1 رمضان بعدد الأيام المحسوب
      final ramadanDay1 = DateTime(2026, 12, 28)
          .add(Duration(days: beforeRamadan.daysRemaining));
      final inRamadan = service.ramadanCountdown(ramadanDay1);
      expect(inRamadan.isInRamadan, isTrue);
      expect(inRamadan.currentRamadanDay, 1);
      expect(inRamadan.daysRemaining, 0);
    });
  });
}
