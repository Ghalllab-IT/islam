import 'package:islam/features/prayer_times/data/hijri_date_service.dart';

class CalendarDayCell {
  const CalendarDayCell({
    required this.gregorian,
    required this.hijri,
    required this.isToday,
    required this.isWhiteDay,
    this.occasionTitle,
  });

  final DateTime gregorian;
  final HijriDateInfo hijri;
  final bool isToday;
  final bool isWhiteDay;
  final String? occasionTitle;

  bool get hasOccasion => occasionTitle != null;
}

class IslamicOccasion {
  const IslamicOccasion({
    required this.id,
    required this.notificationId,
    required this.title,
    required this.description,
    required this.hijriMonth,
    required this.hijriDay,
    required this.hijriYear,
    required this.gregorianDate,
    required this.daysRemaining,
    this.isWhiteDay = false,
  });

  final String id;
  final int notificationId;
  final String title;
  final String description;
  final int hijriMonth;
  final int hijriDay;
  final int hijriYear;
  final DateTime gregorianDate;
  final int daysRemaining;
  final bool isWhiteDay;
}
