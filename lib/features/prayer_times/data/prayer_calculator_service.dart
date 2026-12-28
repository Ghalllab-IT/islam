import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:timezone/timezone.dart' as tz;

/// محرك حساب أوقات الصلاة وأوقات الليل الشرعية محلياً 100% بدون إنترنت
class PrayerCalculatorService {
  const PrayerCalculatorService();

  /// حساب جدول الصلوات ليوم محدد وموقع محدد بتوقيت المدينة الصحيح
  DailyPrayerSchedule calculate({
    required DateTime date,
    required CityLocation location,
    required PrayerCalculationMethod method,
    required PrayerMadhab madhab,
    Map<AppPrayer, int> minuteAdjustments = const {},
  }) {
    final params = method.toAdhanParameters();
    params.madhab = madhab.toAdhanMadhab();
    params.highLatitudeRule = adhan.HighLatitudeRule.middleOfTheNight;

    // تمرير تصحيحات الدقائق اليدوية إلى محرك الحساب
    final adjustments = <adhan.Prayer, int>{};
    for (final prayer in AppPrayer.values) {
      final offset = minuteAdjustments[prayer] ?? 0;
      if (offset != 0) {
        adjustments[prayer.toAdhanPrayer()] = offset;
      }
    }
    if (adjustments.isNotEmpty) {
      params.adjustments = adjustments;
    }

    final coordinates = adhan.Coordinates(
      location.latitude,
      location.longitude,
    );

    final utcDate = DateTime.utc(date.year, date.month, date.day);
    final pt = adhan.PrayerTimes(
      date: utcDate,
      coordinates: coordinates,
      calculationParameters: params,
      precision: false,
    );
    final sunnah = adhan.SunnahTimes(pt, precision: false);

    final tzLocation = _resolveLocation(location.timezone);

    DateTime convert(DateTime utc) {
      if (tzLocation != null) {
        return tz.TZDateTime.from(utc.toUtc(), tzLocation);
      }
      return utc.toLocal();
    }

    final displayDate = tzLocation != null
        ? tz.TZDateTime(tzLocation, date.year, date.month, date.day)
        : DateTime(date.year, date.month, date.day);

    return DailyPrayerSchedule(
      date: displayDate,
      location: location,
      fajr: convert(pt.fajr),
      sunrise: convert(pt.sunrise),
      dhuhr: convert(pt.dhuhr),
      asr: convert(pt.asr),
      maghrib: convert(pt.maghrib),
      isha: convert(pt.isha),
      middleOfTheNight: convert(sunnah.middleOfTheNight),
      lastThirdOfTheNight: convert(sunnah.lastThirdOfTheNight),
    );
  }

  /// إرجاع الوقت الحالي بتوقيت المدينة المختارة (مفيد جداً عند تصفح مدن بمناطق زمنية أخرى)
  DateTime nowInLocation(CityLocation location, [DateTime? referenceUtc]) {
    final tzLocation = _resolveLocation(location.timezone);
    final baseUtc = (referenceUtc ?? DateTime.now()).toUtc();
    if (tzLocation != null) {
      return tz.TZDateTime.from(baseUtc, tzLocation);
    }
    return baseUtc.toLocal();
  }

  tz.Location? _resolveLocation(String timezoneName) {
    if (timezoneName.isEmpty) return null;
    try {
      return tz.getLocation(timezoneName);
    } catch (_) {
      return null;
    }
  }
}
