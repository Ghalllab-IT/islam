class DhikrItem {
  const DhikrItem({
    required this.id,
    required this.text,
    required this.repeatCount,
    required this.evidence,
    this.isEssential = true,
    this.isCustom = false,
  });

  final String id;
  final String text;
  final int repeatCount;
  final String evidence;
  final bool isEssential;
  final bool isCustom;

  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]',
  );

  String get textWithoutTashkeel =>
      text.replaceAll(_diacriticsRegex, '').replaceAll('ٱ', 'ا');

  String formattedWithTashkeel(String categoryTitle) =>
      '$text\n\n[$categoryTitle]';

  String formattedWithoutTashkeel(String categoryTitle) {
    final cleanTitle =
        categoryTitle.replaceAll(_diacriticsRegex, '').replaceAll('ٱ', 'ا');
    return '$textWithoutTashkeel\n\n[$cleanTitle]';
  }

  factory DhikrItem.fromBundleJson(Map<String, dynamic> json) => DhikrItem(
        id: json['id'] as String? ?? '',
        text: json['t'] as String? ?? '',
        repeatCount: ((json['c'] as num?) ?? 1).toInt().clamp(1, 1000),
        evidence: json['e'] as String? ?? '',
        isEssential: ((json['es'] as num?) ?? 1).toInt() == 1,
      );

  factory DhikrItem.fromStorageJson(Map<String, dynamic> json) => DhikrItem(
        id: json['id'] as String? ?? '',
        text: json['text'] as String? ?? '',
        repeatCount: ((json['repeatCount'] as num?) ?? 1).toInt().clamp(1, 1000),
        evidence: json['evidence'] as String? ?? '',
        isEssential: json['isEssential'] as bool? ?? true,
        isCustom: json['isCustom'] as bool? ?? true,
      );

  Map<String, dynamic> toStorageJson() => {
        'id': id,
        'text': text,
        'repeatCount': repeatCount,
        'evidence': evidence,
        'isEssential': isEssential,
        'isCustom': isCustom,
      };
}

class DhikrCategory {
  const DhikrCategory({
    required this.id,
    required this.title,
    required this.iconKey,
    required this.items,
    this.subtitle = '',
    this.supportsConciseMode = false,
  });

  final String id;
  final String title;
  final String iconKey;
  final List<DhikrItem> items;
  final String subtitle;
  final bool supportsConciseMode;

  List<DhikrItem> itemsForMode({required bool concise}) {
    if (!concise || !supportsConciseMode) return items;
    final filtered = items.where((i) => i.isEssential).toList(growable: false);
    return filtered.isEmpty ? items : filtered;
  }
}

class HisnThemeGroup {
  const HisnThemeGroup({
    required this.id,
    required this.title,
    required this.iconKey,
    required this.chapters,
  });

  final String id;
  final String title;
  final String iconKey;
  final List<DhikrCategory> chapters;

  int get totalItems =>
      chapters.fold<int>(0, (sum, ch) => sum + ch.items.length);
}

class AdhkarSearchHit {
  const AdhkarSearchHit({
    required this.category,
    required this.item,
  });

  final DhikrCategory category;
  final DhikrItem item;
}

class AdhkarBundle {
  const AdhkarBundle({
    required this.daily,
    required this.hisnGroups,
    required this.kunooz,
    required this.quranicDuas,
    required this.prophetsDuas,
    required this.propheticDuas,
    required this.tasbihPresets,
  });

  final List<DhikrCategory> daily;
  final List<HisnThemeGroup> hisnGroups;
  final List<DhikrCategory> kunooz;
  final List<DhikrItem> quranicDuas;
  final List<DhikrItem> prophetsDuas;
  final List<DhikrItem> propheticDuas;
  final List<({String id, String text, int target, String virtue})> tasbihPresets;

  List<DhikrCategory> get allHisnChapters =>
      hisnGroups.expand((g) => g.chapters).toList(growable: false);

  DhikrCategory? findCategoryById(String id) {
    for (final c in daily) {
      if (c.id == id) return c;
    }
    for (final c in kunooz) {
      if (c.id == id) return c;
    }
    for (final g in hisnGroups) {
      for (final ch in g.chapters) {
        if (ch.id == id) return ch;
      }
    }
    return null;
  }
}

enum AdhkarViewMode {
  cards('cards'),
  verticalList('verticalList');

  const AdhkarViewMode(this.key);
  final String key;

  static AdhkarViewMode fromKey(String? key) =>
      AdhkarViewMode.values.firstWhere(
        (m) => m.key == key,
        orElse: () => AdhkarViewMode.cards,
      );
}

class AdhkarPreferences {
  const AdhkarPreferences({
    required this.viewMode,
    required this.conciseMode,
    required this.showEvidence,
    required this.fontSize,
    required this.hapticEnabled,
    required this.dailyGoalCategories,
  });

  final AdhkarViewMode viewMode;
  final bool conciseMode;
  final bool showEvidence;
  final double fontSize;
  final bool hapticEnabled;
  final int dailyGoalCategories;

  factory AdhkarPreferences.defaults() => const AdhkarPreferences(
        viewMode: AdhkarViewMode.cards,
        conciseMode: false,
        showEvidence: true,
        fontSize: 20.0,
        hapticEnabled: true,
        dailyGoalCategories: 3,
      );

  AdhkarPreferences copyWith({
    AdhkarViewMode? viewMode,
    bool? conciseMode,
    bool? showEvidence,
    double? fontSize,
    bool? hapticEnabled,
    int? dailyGoalCategories,
  }) {
    return AdhkarPreferences(
      viewMode: viewMode ?? this.viewMode,
      conciseMode: conciseMode ?? this.conciseMode,
      showEvidence: showEvidence ?? this.showEvidence,
      fontSize: (fontSize ?? this.fontSize).clamp(16.0, 30.0),
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      dailyGoalCategories:
          (dailyGoalCategories ?? this.dailyGoalCategories).clamp(1, 5),
    );
  }
}

class DailyAdhkarProgress {
  const DailyAdhkarProgress({
    required this.dateKey,
    required this.completedCategoryIds,
    required this.tapsToday,
  });

  final String dateKey;
  final Set<String> completedCategoryIds;
  final int tapsToday;

  int get completedCount => completedCategoryIds.length;

  DailyAdhkarProgress copyWith({
    String? dateKey,
    Set<String>? completedCategoryIds,
    int? tapsToday,
  }) {
    return DailyAdhkarProgress(
      dateKey: dateKey ?? this.dateKey,
      completedCategoryIds: completedCategoryIds ?? this.completedCategoryIds,
      tapsToday: tapsToday ?? this.tapsToday,
    );
  }
}

class AdhkarReminderConfig {
  const AdhkarReminderConfig({
    required this.morningEnabled,
    required this.morningAutoAfterFajr,
    required this.morningHour,
    required this.morningMinute,
    required this.eveningEnabled,
    required this.eveningAutoAfterAsr,
    required this.eveningHour,
    required this.eveningMinute,
    required this.sleepEnabled,
    required this.sleepHour,
    required this.sleepMinute,
  });

  final bool morningEnabled;
  final bool morningAutoAfterFajr;
  final int morningHour;
  final int morningMinute;
  final bool eveningEnabled;

  /// ربط إشعار أذكار المساء تلقائياً بوقت صلاة المغرب (قبل أذان المغرب بـ 15 دقيقة)
  final bool eveningAutoAfterAsr;
  final int eveningHour;
  final int eveningMinute;
  final bool sleepEnabled;
  final int sleepHour;
  final int sleepMinute;

  /// اسم توضيحي واضح لربط أذكار المساء بقبل أذان المغرب بربع ساعة
  bool get eveningAutoBeforeMaghrib => eveningAutoAfterAsr;

  factory AdhkarReminderConfig.defaults() => const AdhkarReminderConfig(
        morningEnabled: false,
        morningAutoAfterFajr: true,
        morningHour: 6,
        morningMinute: 0,
        eveningEnabled: true,
        eveningAutoAfterAsr: true,
        eveningHour: 17,
        eveningMinute: 30,
        sleepEnabled: false,
        sleepHour: 22,
        sleepMinute: 0,
      );

  AdhkarReminderConfig copyWith({
    bool? morningEnabled,
    bool? morningAutoAfterFajr,
    int? morningHour,
    int? morningMinute,
    bool? eveningEnabled,
    bool? eveningAutoAfterAsr,
    int? eveningHour,
    int? eveningMinute,
    bool? sleepEnabled,
    int? sleepHour,
    int? sleepMinute,
  }) {
    return AdhkarReminderConfig(
      morningEnabled: morningEnabled ?? this.morningEnabled,
      morningAutoAfterFajr: morningAutoAfterFajr ?? this.morningAutoAfterFajr,
      morningHour: morningHour ?? this.morningHour,
      morningMinute: morningMinute ?? this.morningMinute,
      eveningEnabled: eveningEnabled ?? this.eveningEnabled,
      eveningAutoAfterAsr: eveningAutoAfterAsr ?? this.eveningAutoAfterAsr,
      eveningHour: eveningHour ?? this.eveningHour,
      eveningMinute: eveningMinute ?? this.eveningMinute,
      sleepEnabled: sleepEnabled ?? this.sleepEnabled,
      sleepHour: sleepHour ?? this.sleepHour,
      sleepMinute: sleepMinute ?? this.sleepMinute,
    );
  }

  factory AdhkarReminderConfig.fromJson(Map<String, dynamic> json) =>
      AdhkarReminderConfig(
        morningEnabled: json['morningEnabled'] as bool? ?? false,
        morningAutoAfterFajr: json['morningAutoAfterFajr'] as bool? ?? true,
        morningHour: (json['morningHour'] as num? ?? 6).toInt(),
        morningMinute: (json['morningMinute'] as num? ?? 0).toInt(),
        eveningEnabled: json['eveningEnabled'] as bool? ?? true,
        eveningAutoAfterAsr: json['eveningAutoAfterAsr'] as bool? ?? true,
        eveningHour: (json['eveningHour'] as num? ?? 17).toInt(),
        eveningMinute: (json['eveningMinute'] as num? ?? 30).toInt(),
        sleepEnabled: json['sleepEnabled'] as bool? ?? false,
        sleepHour: (json['sleepHour'] as num? ?? 22).toInt(),
        sleepMinute: (json['sleepMinute'] as num? ?? 0).toInt(),
      );

  Map<String, dynamic> toJson() => {
        'morningEnabled': morningEnabled,
        'morningAutoAfterFajr': morningAutoAfterFajr,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'eveningEnabled': eveningEnabled,
        'eveningAutoAfterAsr': eveningAutoAfterAsr,
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
        'sleepEnabled': sleepEnabled,
        'sleepHour': sleepHour,
        'sleepMinute': sleepMinute,
      };
}
