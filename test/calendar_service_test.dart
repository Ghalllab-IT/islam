import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/calendar/data/calendar_service.dart';

void main() {
  const service = CalendarService();

  group('CalendarService Hijri grid, converter & Islamic occasions', () {
    test('builds complete 29/30 day Hijri month with White Days and occasions', () {
      final today = DateTime(2026, 12, 28);
      final cells = service.buildHijriMonthCells(
        hijriYear: 1448,
        hijriMonth: 9, // شهر رمضان
        today: today,
      );

      expect(cells.length, inInclusiveRange(29, 30));
      expect(cells.first.hijri.day, 1);
      expect(cells.first.occasionTitle, contains('رمضان'));

      final whiteDays = cells.where((c) => c.isWhiteDay).toList();
      expect(whiteDays.map((c) => c.hijri.day).toList(), [13, 14, 15]);
    });

    test('converts Hijri to Gregorian and back consistently', () {
      final greg = service.hijriToGregorian(1448, 10, 1); // 1 شوال 1448
      final back = service.gregorianToHijri(greg);

      expect(back.year, 1448);
      expect(back.month, 10);
      expect(back.day, 1);
    });

    test('returns upcoming Islamic occasions and White Days sorted chronologically', () {
      final list = service.upcomingOccasions(DateTime(2026, 12, 28));
      expect(list.length, greaterThanOrEqualTo(9));
      expect(list.any((o) => o.isWhiteDay), isTrue);
      expect(list.any((o) => o.id == 'ramadan_start'), isTrue);
      expect(list.any((o) => o.id == 'arafah'), isTrue);

      for (int i = 1; i < list.length; i++) {
        expect(
          list[i].daysRemaining,
          greaterThanOrEqualTo(list[i - 1].daysRemaining),
        );
      }
    });
  });
}
