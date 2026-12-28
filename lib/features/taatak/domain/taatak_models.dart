enum TaahCategory {
  obligatory('الصلوات المفروضة'),
  sunnah('السنن والنوافل'),
  wird('القرآن والأذكار');

  const TaahCategory(this.arabicTitle);
  final String arabicTitle;
}

class TaahDefinition {
  const TaahDefinition({
    required this.id,
    required this.title,
    required this.category,
    this.supportsCongregation = false,
  });

  final String id;
  final String title;
  final TaahCategory category;
  final bool supportsCongregation;

  static const List<TaahDefinition> all = [
    TaahDefinition(
      id: 'prayer_fajr',
      title: 'صلاة الفجر',
      category: TaahCategory.obligatory,
      supportsCongregation: true,
    ),
    TaahDefinition(
      id: 'prayer_dhuhr',
      title: 'صلاة الظهر',
      category: TaahCategory.obligatory,
      supportsCongregation: true,
    ),
    TaahDefinition(
      id: 'prayer_asr',
      title: 'صلاة العصر',
      category: TaahCategory.obligatory,
      supportsCongregation: true,
    ),
    TaahDefinition(
      id: 'prayer_maghrib',
      title: 'صلاة المغرب',
      category: TaahCategory.obligatory,
      supportsCongregation: true,
    ),
    TaahDefinition(
      id: 'prayer_isha',
      title: 'صلاة العشاء',
      category: TaahCategory.obligatory,
      supportsCongregation: true,
    ),
    TaahDefinition(
      id: 'sunnah_fajr',
      title: 'سنة الفجر القبلية',
      category: TaahCategory.sunnah,
    ),
    TaahDefinition(
      id: 'sunnah_duha',
      title: 'صلاة الضحى',
      category: TaahCategory.sunnah,
    ),
    TaahDefinition(
      id: 'sunnah_rawatib',
      title: 'السنن الرواتب',
      category: TaahCategory.sunnah,
    ),
    TaahDefinition(
      id: 'sunnah_witr',
      title: 'الوتر وقيام الليل',
      category: TaahCategory.sunnah,
    ),
    TaahDefinition(
      id: 'wird_quran',
      title: 'الورد القرآني اليومي',
      category: TaahCategory.wird,
    ),
    TaahDefinition(
      id: 'wird_morning_adhkar',
      title: 'أذكار الصباح',
      category: TaahCategory.wird,
    ),
    TaahDefinition(
      id: 'wird_evening_adhkar',
      title: 'أذكار المساء',
      category: TaahCategory.wird,
    ),
  ];
}

class DailyTaatakRecord {
  const DailyTaatakRecord({
    required this.dateKey,
    required this.completedIds,
    required this.congregationIds,
  });

  final String dateKey;
  final Set<String> completedIds;
  final Set<String> congregationIds;

  int get completedCount => completedIds.length;

  double get completionRatio => TaahDefinition.all.isEmpty
      ? 0
      : (completedIds.length / TaahDefinition.all.length).clamp(0.0, 1.0);

  DailyTaatakRecord copyWith({
    Set<String>? completedIds,
    Set<String>? congregationIds,
  }) =>
      DailyTaatakRecord(
        dateKey: dateKey,
        completedIds: completedIds ?? this.completedIds,
        congregationIds: congregationIds ?? this.congregationIds,
      );

  factory DailyTaatakRecord.empty(String dateKey) => DailyTaatakRecord(
        dateKey: dateKey,
        completedIds: const {},
        congregationIds: const {},
      );

  factory DailyTaatakRecord.fromJson(String dateKey, Map<String, dynamic> json) {
    final comp = (json['c'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final cong = (json['g'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    return DailyTaatakRecord(
      dateKey: dateKey,
      completedIds: Set<String>.unmodifiable(comp),
      congregationIds: Set<String>.unmodifiable(cong),
    );
  }

  Map<String, dynamic> toJson() => {
        'c': completedIds.toList(growable: false),
        'g': congregationIds.toList(growable: false),
      };
}

class WeeklyTaatakDay {
  const WeeklyTaatakDay({
    required this.dateKey,
    required this.weekdayShort,
    required this.ratio,
    required this.completedCount,
    required this.isToday,
  });

  final String dateKey;
  final String weekdayShort;
  final double ratio;
  final int completedCount;
  final bool isToday;
}
