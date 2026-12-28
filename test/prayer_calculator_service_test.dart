import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/theme/prayer_sky_palette.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  const calculator = PrayerCalculatorService();

  group('PrayerCalculatorService', () {
    test('calculates ordered Sanaa prayer times and night times accurately', () {
      final date = DateTime(2026, 12, 28);
      final today = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );
      final tomorrow = calculator.calculate(
        date: date.add(const Duration(days: 1)),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );

      expect(today.fajr.isBefore(today.sunrise), isTrue);
      expect(today.sunrise.isBefore(today.dhuhr), isTrue);
      expect(today.dhuhr.isBefore(today.asr), isTrue);
      expect(today.asr.isBefore(today.maghrib), isTrue);
      expect(today.maghrib.isBefore(today.isha), isTrue);

      // أوقات الفجر والظهر والمغرب في صنعاء ضمن النطاق الفلكي الصحيح بتوقيت اليمن (UTC+3)
      expect(today.fajr.hour, inInclusiveRange(4, 5));
      expect(today.dhuhr.hour, 12);
      expect(today.maghrib.hour, inInclusiveRange(17, 18));

      // منتصف الليل والثلث الأخير بين المغرب وفجر الغد
      expect(today.middleOfTheNight.isAfter(today.maghrib), isTrue);
      expect(today.lastThirdOfTheNight.isAfter(today.middleOfTheNight), isTrue);
      expect(today.lastThirdOfTheNight.isBefore(tomorrow.fajr), isTrue);
    });

    test('Hanafi Asr is later than Shafi Asr', () {
      final date = DateTime(2026, 12, 28);
      final shafi = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );
      final hanafi = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.hanafi,
      );

      final diffMinutes = hanafi.asr.difference(shafi.asr).inMinutes;
      expect(diffMinutes, greaterThanOrEqualTo(30));
      expect(diffMinutes, lessThanOrEqualTo(75));
    });

    test('applies manual per-prayer minute adjustments cleanly', () {
      final date = DateTime(2026, 12, 28);
      final base = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );
      final adjusted = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
        minuteAdjustments: const {
          AppPrayer.fajr: 5,
          AppPrayer.maghrib: -3,
        },
      );

      expect(adjusted.fajr.difference(base.fajr).inMinutes, 5);
      expect(adjusted.maghrib.difference(base.maghrib).inMinutes, -3);
      expect(adjusted.dhuhr.difference(base.dhuhr).inMinutes, 0);
    });

    test('statusAt switches between 15-min elapsed window and next countdown', () {
      final date = DateTime(2026, 12, 28);
      final today = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );
      final tomorrow = calculator.calculate(
        date: date.add(const Duration(days: 1)),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );

      // بعد المغرب بـ 10 دقائق -> يعرض "المغرب منذ 00:10:00"
      final tenMinAfterMaghrib = today.maghrib.add(const Duration(minutes: 10));
      final elapsedStatus = today.statusAt(tenMinAfterMaghrib, tomorrow);
      expect(elapsedStatus.isElapsedWindow, isTrue);
      expect(elapsedStatus.headerPrayer, AppPrayer.maghrib);
      expect(elapsedStatus.nextPrayer, AppPrayer.isha);
      expect(elapsedStatus.duration, const Duration(minutes: 10));
      expect(elapsedStatus.dayPhase, DayPhase.maghrib);

      // بعد المغرب بـ 25 دقيقة -> ينتقل للعدّاد التنازلي للعشاء
      final twentyFiveAfter = today.maghrib.add(const Duration(minutes: 25));
      final countdownStatus = today.statusAt(twentyFiveAfter, tomorrow);
      expect(countdownStatus.isElapsedWindow, isFalse);
      expect(countdownStatus.headerPrayer, AppPrayer.isha);
      expect(countdownStatus.nextPrayer, AppPrayer.isha);
      expect(
        countdownStatus.duration,
        today.isha.difference(twentyFiveAfter),
      );
    });
  });
}
