import 'package:hijri/hijri_calendar.dart';
import 'package:islam/core/utils/arabic_formatters.dart';

class HijriDateInfo {
  const HijriDateInfo({
    required this.day,
    required this.month,
    required this.year,
    required this.monthNameAr,
    required this.weekdayAr,
  });

  final int day;
  final int month;
  final int year;
  final String monthNameAr;
  final String weekdayAr;

  String formatAr({required bool useArabicDigits}) {
    final raw = '$weekdayAr $day $monthNameAr $year';
    return ArabicFormatters.formatDigits(
      raw,
      useArabicDigits: useArabicDigits,
    );
  }
}

class RamadanCountdownInfo {
  const RamadanCountdownInfo({
    required this.isInRamadan,
    required this.daysRemaining,
    required this.currentRamadanDay,
  });

  final bool isInRamadan;
  final int daysRemaining;
  final int currentRamadanDay;
}

class HijriDateService {
  const HijriDateService();

  static const List<String> hijriMonthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  /// تحويل التاريخ الميلادي إلى هجري بتقويم أم القرى مع دعم التصحيح (+/- يومين)
  HijriDateInfo fromGregorian(DateTime gregorian, {int hijriOffsetDays = 0}) {
    HijriCalendar.setLocal('ar');
    final adjusted = DateTime(
      gregorian.year,
      gregorian.month,
      gregorian.day,
    ).add(Duration(days: hijriOffsetDays));
    final hijri = HijriCalendar.fromDate(adjusted);

    final monthIdx = (hijri.hMonth - 1).clamp(0, 11);
    return HijriDateInfo(
      day: hijri.hDay,
      month: hijri.hMonth,
      year: hijri.hYear,
      monthNameAr: hijriMonthsAr[monthIdx],
      weekdayAr: ArabicFormatters.weekdayAr(gregorian),
    );
  }

  /// حساب الأيام المتبقية على شهر رمضان المبارك بدقة وفق تقويم أم القرى والتصحيح المعتمد
  RamadanCountdownInfo ramadanCountdown(
    DateTime today, {
    int hijriOffsetDays = 0,
  }) {
    final todayBase = DateTime(today.year, today.month, today.day);
    final currentHijri = fromGregorian(
      todayBase,
      hijriOffsetDays: hijriOffsetDays,
    );

    if (currentHijri.month == 9) {
      return RamadanCountdownInfo(
        isInRamadan: true,
        daysRemaining: 0,
        currentRamadanDay: currentHijri.day,
      );
    }

    // البحث المتدرج لأقرب يوم يوافق 1 رمضان (بحد أقصى 360 يوماً — يستغرق أقل من جزء من المللي ثانية)
    for (int i = 1; i <= 360; i++) {
      final candidate = todayBase.add(Duration(days: i));
      final h = fromGregorian(candidate, hijriOffsetDays: hijriOffsetDays);
      if (h.month == 9 && h.day == 1) {
        return RamadanCountdownInfo(
          isInRamadan: false,
          daysRemaining: i,
          currentRamadanDay: 0,
        );
      }
    }

    return const RamadanCountdownInfo(
      isInRamadan: false,
      daysRemaining: 0,
      currentRamadanDay: 0,
    );
  }
}
