import 'package:hijri/hijri_calendar.dart';
import 'package:islam/features/calendar/domain/calendar_models.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';

/// خدمة التقويم الهجري الشهري ومحوّل التاريخ والمناسبات الإسلامية والأيام البيض 100% محلياً
class CalendarService {
  const CalendarService({
    this.hijriService = const HijriDateService(),
  });

  final HijriDateService hijriService;

  static const List<({
    String id,
    int notifId,
    int month,
    int day,
    String title,
    String desc,
  })> _fixedOccasions = [
    (
      id: 'new_year',
      notifId: 9001,
      month: 1,
      day: 1,
      title: 'رأس السنة الهجرية',
      desc: 'بداية العام الهجري الجديد — 1 محرم',
    ),
    (
      id: 'ashura',
      notifId: 9002,
      month: 1,
      day: 10,
      title: 'يوم عاشوراء',
      desc: 'صيامه يكفّر السنة التي قبله — 10 محرم (ويُسنّ صيام تاسوعاء قبله)',
    ),
    (
      id: 'ramadan_start',
      notifId: 9003,
      month: 9,
      day: 1,
      title: 'بداية شهر رمضان المبارك',
      desc: 'شهر القرآن والصيام والقيام — 1 رمضان',
    ),
    (
      id: 'last_ten_ramadan',
      notifId: 9004,
      month: 9,
      day: 21,
      title: 'بداية العشر الأواخر من رمضان',
      desc: 'تحرّي ليلة القدر والاجتهاد في العبادة والاعتكاف',
    ),
    (
      id: 'eid_fitr',
      notifId: 9005,
      month: 10,
      day: 1,
      title: 'عيد الفطر المبارك',
      desc: 'تقبّل الله طاعاتكم — 1 شوال (ويُسنّ صيام ست من شوال بعده)',
    ),
    (
      id: 'dhul_hijjah_ten',
      notifId: 9006,
      month: 12,
      day: 1,
      title: 'بداية عشر ذي الحجة',
      desc: 'أفضل أيام الدنيا للعمل الصالح والتكبير والتهليل',
    ),
    (
      id: 'arafah',
      notifId: 9007,
      month: 12,
      day: 9,
      title: 'يوم عرفة',
      desc: 'صيامه لغير الحاج يكفّر سنتين: السنة الماضية والباقية — 9 ذو الحجة',
    ),
    (
      id: 'eid_adha',
      notifId: 9008,
      month: 12,
      day: 10,
      title: 'عيد الأضحى المبارك',
      desc: 'يوم النحر والتكبير وصلة الأرحام — 10 ذو الحجة',
    ),
  ];

  /// اسم المناسبة ليوم هجري محدد (إن وُجدت)
  String? occasionTitleFor(int hijriMonth, int hijriDay) {
    for (final o in _fixedOccasions) {
      if (o.month == hijriMonth && o.day == hijriDay) {
        return o.title;
      }
    }
    return null;
  }

  /// عدد أيام شهر هجري معيّن (29 أو 30 يوماً وفق تقويم أم القرى)
  int getDaysInHijriMonth(int hijriYear, int hijriMonth) {
    final safeYear = hijriYear.clamp(1356, 1500);
    final safeMonth = hijriMonth.clamp(1, 12);
    return HijriCalendar().getDaysInMonth(safeYear, safeMonth);
  }

  /// تحويل تاريخ هجري إلى ميلادي مع احترام تصحيح التقويم الهجري
  DateTime hijriToGregorian(
    int hijriYear,
    int hijriMonth,
    int hijriDay, {
    int hijriOffsetDays = 0,
  }) {
    final safeYear = hijriYear.clamp(1356, 1500);
    final safeMonth = hijriMonth.clamp(1, 12);
    final maxDay = getDaysInHijriMonth(safeYear, safeMonth);
    final safeDay = hijriDay.clamp(1, maxDay);

    final raw = HijriCalendar().hijriToGregorian(safeYear, safeMonth, safeDay);
    return DateTime(raw.year, raw.month, raw.day)
        .subtract(Duration(days: hijriOffsetDays));
  }

  /// تحويل تاريخ ميلادي إلى هجري
  HijriDateInfo gregorianToHijri(
    DateTime gregorian, {
    int hijriOffsetDays = 0,
  }) {
    return hijriService.fromGregorian(
      gregorian,
      hijriOffsetDays: hijriOffsetDays,
    );
  }

  /// بناء خلايا شهر هجري كامل للعرض في الشبكة الشهرية
  List<CalendarDayCell> buildHijriMonthCells({
    required int hijriYear,
    required int hijriMonth,
    required DateTime today,
    int hijriOffsetDays = 0,
  }) {
    final totalDays = getDaysInHijriMonth(hijriYear, hijriMonth);
    final todayBase = DateTime(today.year, today.month, today.day);
    final cells = <CalendarDayCell>[];

    for (int d = 1; d <= totalDays; d++) {
      final greg = hijriToGregorian(
        hijriYear,
        hijriMonth,
        d,
        hijriOffsetDays: hijriOffsetDays,
      );
      final hInfo = HijriDateInfo(
        day: d,
        month: hijriMonth,
        year: hijriYear,
        monthNameAr: HijriDateService.hijriMonthsAr[(hijriMonth - 1).clamp(0, 11)],
        weekdayAr: hijriService
            .fromGregorian(greg, hijriOffsetDays: hijriOffsetDays)
            .weekdayAr,
      );
      final isToday = greg.year == todayBase.year &&
          greg.month == todayBase.month &&
          greg.day == todayBase.day;

      cells.add(
        CalendarDayCell(
          gregorian: greg,
          hijri: hInfo,
          isToday: isToday,
          isWhiteDay: d == 13 || d == 14 || d == 15,
          occasionTitle: occasionTitleFor(hijriMonth, d),
        ),
      );
    }

    return List<CalendarDayCell>.unmodifiable(cells);
  }

  /// حساب إزاحة البداية لأسبوع يبدأ بالسبت (0 = السبت .. 6 = الجمعة)
  static int saturdayFirstColumnIndex(DateTime date) {
    // في Dart: Monday = 1 .. Saturday = 6, Sunday = 7
    return switch (date.weekday) {
      DateTime.saturday => 0,
      DateTime.sunday => 1,
      DateTime.monday => 2,
      DateTime.tuesday => 3,
      DateTime.wednesday => 4,
      DateTime.thursday => 5,
      DateTime.friday => 6,
      _ => 0,
    };
  }

  /// بناء قائمة المناسبات الإسلامية القادمة + أقرب أيام بيض (13-14-15) مرتبة زمنياً
  List<IslamicOccasion> upcomingOccasions(
    DateTime today, {
    int hijriOffsetDays = 0,
  }) {
    final todayBase = DateTime(today.year, today.month, today.day);
    final currentH = hijriService.fromGregorian(
      todayBase,
      hijriOffsetDays: hijriOffsetDays,
    );

    final list = <IslamicOccasion>[];

    // 1. أقرب بداية للأيام البيض (13 من الشهر الهجري الحالي أو القادم)
    int whiteMonth = currentH.month;
    int whiteYear = currentH.year;
    if (currentH.day > 15) {
      whiteMonth += 1;
      if (whiteMonth > 12) {
        whiteMonth = 1;
        whiteYear += 1;
      }
    }
    // نُستثني شهر رمضان لأن الصيام فيه واجب كامل الشهر
    if (whiteMonth == 9) {
      whiteMonth = 10;
    }
    final whiteDay = (currentH.month == whiteMonth &&
            currentH.year == whiteYear &&
            currentH.day >= 13 &&
            currentH.day <= 15)
        ? currentH.day
        : 13;
    final whiteGreg = hijriToGregorian(
      whiteYear,
      whiteMonth,
      whiteDay,
      hijriOffsetDays: hijriOffsetDays,
    );
    final whiteDaysRem = whiteGreg.difference(todayBase).inDays.clamp(0, 400);
    final whiteMonthName =
        HijriDateService.hijriMonthsAr[(whiteMonth - 1).clamp(0, 11)];
    list.add(
      IslamicOccasion(
        id: 'white_days',
        notificationId: 9010,
        title: 'الأيام البيض ($whiteMonthName)',
        description:
            'صيام 13 و 14 و 15 من كل شهر هجري كصيام الدهر كله.',
        hijriMonth: whiteMonth,
        hijriDay: 13,
        hijriYear: whiteYear,
        gregorianDate: whiteGreg,
        daysRemaining: whiteDaysRem,
        isWhiteDay: true,
      ),
    );

    // 2. المناسبات الإسلامية السنوية الثابتة
    for (final occ in _fixedOccasions) {
      int targetYear = currentH.year;
      DateTime greg = hijriToGregorian(
        targetYear,
        occ.month,
        occ.day,
        hijriOffsetDays: hijriOffsetDays,
      );
      if (greg.isBefore(todayBase)) {
        targetYear += 1;
        greg = hijriToGregorian(
          targetYear,
          occ.month,
          occ.day,
          hijriOffsetDays: hijriOffsetDays,
        );
      }
      final daysRem = greg.difference(todayBase).inDays.clamp(0, 400);
      list.add(
        IslamicOccasion(
          id: occ.id,
          notificationId: occ.notifId,
          title: occ.title,
          description: occ.desc,
          hijriMonth: occ.month,
          hijriDay: occ.day,
          hijriYear: targetYear,
          gregorianDate: greg,
          daysRemaining: daysRem,
        ),
      );
    }

    list.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    return List<IslamicOccasion>.unmodifiable(list);
  }
}
