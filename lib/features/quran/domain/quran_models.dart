import 'package:flutter/material.dart';
import 'package:islam/core/utils/arabic_formatters.dart';

class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.ayahNumber,
    required this.uthmaniText,
    required this.cleanText,
    required this.page,
    required this.juz,
    required this.hizbQuarter,
    required this.hasSajdah,
  });

  final int surahNumber;
  final int ayahNumber;
  final String uthmaniText;
  final String cleanText;
  final int page;
  final int juz;
  final int hizbQuarter;
  final bool hasSajdah;

  String get key => '$surahNumber:$ayahNumber';

  String formattedWithTashkeel(String surahNameAr) =>
      '﴿$uthmaniText﴾\n[$surahNameAr: $ayahNumber]';

  String formattedWithoutTashkeel(String surahNameAr) {
    final cleanSurah = ArabicFormatters.cleanSurahNameForUi(surahNameAr);
    return '$cleanText\n[$cleanSurah: $ayahNumber]';
  }
}

class QuranSurah {
  const QuranSurah({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required this.isMeccan,
    required this.ayahs,
  });

  final int number;
  final String nameAr;
  final String nameEn;
  final bool isMeccan;
  final List<QuranAyah> ayahs;

  int get ayahCount => ayahs.length;
  int get firstPage => ayahs.isEmpty ? 1 : ayahs.first.page;
  int get firstJuz => ayahs.isEmpty ? 1 : ayahs.first.juz;

  /// الاسم المختصر للسورة بدون كلمة «سُورَةُ» لعرضه في ترويسة صفحة المصحف الورقي
  String get shortNameAr => nameAr.replaceFirst(RegExp(r'^سُورَةُ\s+'), '');

  /// اسم السورة بعربية صافية متوافقة مع خط الواجهة (Cairo) بلا رموز عثمانية تقطع الحروف
  String get uiNameAr => ArabicFormatters.cleanSurahNameForUi(nameAr);

  /// هل تبدأ السورة ببسملة مستقلة (جميع السور ما عدا الفاتحة والتوبة)
  bool get showsOpeningBismillah => number != 1 && number != 9;
}

/// نوع السطر داخل صفحة مصحف المدينة الورقي (15 سطراً)
enum MushafLineType {
  surahHeader,
  basmalah,
  text,
}

/// مقطع نصي داخل سطر واحد من المصحف الورقي مرتبط برقم السورة والآية
class MushafLineRun {
  const MushafLineRun({
    required this.surahNumber,
    required this.ayahNumber,
    required this.text,
    required this.isEndMarker,
  });

  final int surahNumber;
  final int ayahNumber;
  final String text;
  final bool isEndMarker;

  String get ayahKey => '$surahNumber:$ayahNumber';
}

/// سطر واحد من أسطر صفحة مصحف المدينة (عنوان سورة أو بسملة أو سطر آيات)
class MushafPageLine {
  const MushafPageLine({
    required this.type,
    this.surahNumber,
    this.runs = const [],
  });

  final MushafLineType type;
  final int? surahNumber;
  final List<MushafLineRun> runs;
}

/// التخطيط الدقيق لصفحة واحدة من مصحف المدينة النبوية (15 سطراً، و8 أسطر للصفحتين 1 و2)
class MushafPageLayout {
  const MushafPageLayout({
    required this.pageNumber,
    required this.juzNumber,
    required this.rubElHizb,
    required this.primarySurahNumber,
    required this.lines,
  });

  final int pageNumber;
  final int juzNumber;
  final int rubElHizb;
  final int primarySurahNumber;
  final List<MushafPageLine> lines;

  /// الصفحتان الأولى والثانية (الفاتحة وأول البقرة) لهما إطار زخرفي خاص من 8 أسطر
  bool get isOrnamentalOpening => pageNumber <= 2;
}

const List<String> _kArabicJuzOrdinals = [
  'الأول',
  'الثاني',
  'الثالث',
  'الرابع',
  'الخامس',
  'السادس',
  'السابع',
  'الثامن',
  'التاسع',
  'العاشر',
  'الحادي عشر',
  'الثاني عشر',
  'الثالث عشر',
  'الرابع عشر',
  'الخامس عشر',
  'السادس عشر',
  'السابع عشر',
  'الثامن عشر',
  'التاسع عشر',
  'العشرون',
  'الحادي والعشرون',
  'الثاني والعشرون',
  'الثالث والعشرون',
  'الرابع والعشرون',
  'الخامس والعشرون',
  'السادس والعشرون',
  'السابع والعشرون',
  'الثامن والعشرون',
  'التاسع والعشرون',
  'الثلاثون',
];

/// تنسيق ترويسة الجزء والحزب والربع على طريقة مصحف المدينة
/// مثال: «الجزء الأول، ثلاثة أرباع الحزب ٢»
String formatMadinahJuzHizb(
  int juzNumber,
  int rubElHizb, {
  required bool useArabicDigits,
}) {
  final safeJuz = juzNumber.clamp(1, 30);
  final juzLabel = 'الجزء ${_kArabicJuzOrdinals[safeJuz - 1]}';

  final safeRub = rubElHizb.clamp(1, 240);
  final hizb = ((safeRub - 1) ~/ 4) + 1;
  final quarter = (safeRub - 1) % 4;
  final hizbNum = ArabicFormatters.formatInt(
    hizb,
    useArabicDigits: useArabicDigits,
  );

  final hizbLabel = switch (quarter) {
    0 => 'الحزب $hizbNum',
    1 => 'ربع الحزب $hizbNum',
    2 => 'نصف الحزب $hizbNum',
    _ => 'ثلاثة أرباع الحزب $hizbNum',
  };
  return '$juzLabel، $hizbLabel';
}

class JuzMeta {
  const JuzMeta({
    required this.juzNumber,
    required this.startSurah,
    required this.startAyah,
    required this.startPage,
    required this.surahNameAr,
    required this.snippet,
  });

  final int juzNumber;
  final int startSurah;
  final int startAyah;
  final int startPage;
  final String surahNameAr;
  final String snippet;

  String get uiSurahNameAr => ArabicFormatters.cleanSurahNameForUi(surahNameAr);
}

class QuranSearchHit {
  const QuranSearchHit({
    required this.surah,
    required this.ayah,
  });

  final QuranSurah surah;
  final QuranAyah ayah;
}

class QuranBookmark {
  const QuranBookmark({
    required this.surahNumber,
    required this.ayahNumber,
    required this.page,
    required this.surahNameAr,
    required this.snippet,
    required this.createdAtIso,
  });

  final int surahNumber;
  final int ayahNumber;
  final int page;
  final String surahNameAr;
  final String snippet;
  final String createdAtIso;

  String get key => '$surahNumber:$ayahNumber';
  String get uiSurahNameAr => ArabicFormatters.cleanSurahNameForUi(surahNameAr);

  factory QuranBookmark.fromJson(Map<String, dynamic> json) => QuranBookmark(
        surahNumber: (json['surahNumber'] as num).toInt(),
        ayahNumber: (json['ayahNumber'] as num).toInt(),
        page: (json['page'] as num).toInt(),
        surahNameAr: json['surahNameAr'] as String? ?? '',
        snippet: json['snippet'] as String? ?? '',
        createdAtIso: json['createdAtIso'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'ayahNumber': ayahNumber,
        'page': page,
        'surahNameAr': surahNameAr,
        'snippet': snippet,
        'createdAtIso': createdAtIso,
      };
}

class LastReadPosition {
  const LastReadPosition({
    required this.surahNumber,
    required this.ayahNumber,
    required this.page,
    required this.surahNameAr,
    required this.updatedAtIso,
  });

  final int surahNumber;
  final int ayahNumber;
  final int page;
  final String surahNameAr;
  final String updatedAtIso;

  String get uiSurahNameAr => ArabicFormatters.cleanSurahNameForUi(surahNameAr);

  factory LastReadPosition.fromJson(Map<String, dynamic> json) =>
      LastReadPosition(
        surahNumber: (json['surahNumber'] as num).toInt(),
        ayahNumber: (json['ayahNumber'] as num).toInt(),
        page: (json['page'] as num).toInt(),
        surahNameAr: json['surahNameAr'] as String? ?? '',
        updatedAtIso: json['updatedAtIso'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'ayahNumber': ayahNumber,
        'page': page,
        'surahNameAr': surahNameAr,
        'updatedAtIso': updatedAtIso,
      };
}

enum MushafReadingMode {
  paged604('paged604'),
  continuousSurah('continuousSurah');

  const MushafReadingMode(this.key);
  final String key;

  static MushafReadingMode fromKey(String? key) =>
      MushafReadingMode.values.firstWhere(
        (m) => m.key == key,
        orElse: () => MushafReadingMode.continuousSurah,
      );
}

enum MushafThemePreset {
  sepia('sepia'),
  light('light'),
  dark('dark');

  const MushafThemePreset(this.key);
  final String key;

  Color get backgroundColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFFFBF5E6),
        MushafThemePreset.light => const Color(0xFFFFFFFF),
        MushafThemePreset.dark => const Color(0xFF05080C),
      };

  Color get surfaceColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFFF4EAD2),
        MushafThemePreset.light => const Color(0xFFF2F6F5),
        MushafThemePreset.dark => const Color(0xFF101821),
      };

  Color get textColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFF201A12),
        MushafThemePreset.light => const Color(0xFF111920),
        MushafThemePreset.dark => const Color(0xFFF3EFE6),
      };

  Color get mutedTextColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFF6B5D47),
        MushafThemePreset.light => const Color(0xFF53636D),
        MushafThemePreset.dark => const Color(0xFFA9B2BC),
      };

  Color get accentColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFF0D6E5B),
        MushafThemePreset.light => const Color(0xFF0D6E5B),
        MushafThemePreset.dark => const Color(0xFFD9B462),
      };

  Color get borderColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFFDCC9A3),
        MushafThemePreset.light => const Color(0xFFD9E4E0),
        MushafThemePreset.dark => const Color(0xFF1F2F3F),
      };

  static MushafThemePreset fromKey(String? key) =>
      MushafThemePreset.values.firstWhere(
        (p) => p.key == key,
        orElse: () => MushafThemePreset.sepia,
      );
}

/// اختيار المصحف داخل القارئ (مصحف المدينة الأصلي 1405هـ / التجويد الملوّن / النصّي المرن)
enum MushafEdition {
  madinah1405('madinah1405', 'مصحف المدينة (1405هـ)'),
  tajweedColored('tajweedColored', 'مصحف التجويد الملوّن'),
  flexibleText('flexibleText', 'المصحف النصّي المرن');

  const MushafEdition(this.key, this.arabicLabel);
  final String key;
  final String arabicLabel;

  static MushafEdition fromKey(String? key) =>
      MushafEdition.values.firstWhere(
        (e) => e.key == key,
        orElse: () => MushafEdition.flexibleText,
      );
}

class QuranReaderSettings {
  const QuranReaderSettings({
    required this.fontSize,
    required this.readingMode,
    required this.themePreset,
    required this.autoScrollSpeed,
    required this.hifzPeekMode,
    required this.keepScreenAwake,
    this.mushafEdition = MushafEdition.flexibleText,
    this.usePaperMushafLayout = false,
    this.tajweedColorsEnabled = false,
    this.tajweedLinedMode = false,
    this.showGharibWords = true,
  });

  final double fontSize;
  final MushafReadingMode readingMode;
  final MushafThemePreset themePreset;
  final double autoScrollSpeed;
  final bool hifzPeekMode;
  final bool keepScreenAwake;

  /// المصحف المختار حالياً (الافتراضي: المصحف النصّي المرن)
  final MushafEdition mushafEdition;

  /// تفعيل تخطيط المصحف الورقي المطابق لمصحف المدينة (15 سطراً) مع التكبير باللمس
  /// أو التبديل إلى «الخط المكبّر المريح» القابل للتكبير بالتمرير
  final bool usePaperMushafLayout;

  /// تفعيل تلوين أحكام التجويد (المدود، القلقلة، الغنة، الإدغام، الإخفاء)
  final bool tajweedColorsEnabled;

  /// وضع «مصحف التجويد المخطّط المكبّر» بخط واضح وفواصل أفقية بين الأسطر
  final bool tajweedLinedMode;

  /// تمييز وتفسير الكلمات الغريبة بلمسة واحدة (السراج في بيان غريب القرآن)
  final bool showGharibWords;

  bool get isAuthenticMadinahActive =>
      mushafEdition == MushafEdition.madinah1405 && !hifzPeekMode;

  factory QuranReaderSettings.defaults() => const QuranReaderSettings(
        fontSize: 22.0,
        readingMode: MushafReadingMode.continuousSurah,
        themePreset: MushafThemePreset.sepia,
        autoScrollSpeed: 1.0,
        hifzPeekMode: false,
        keepScreenAwake: true,
        mushafEdition: MushafEdition.flexibleText,
        usePaperMushafLayout: false,
        tajweedColorsEnabled: false,
        tajweedLinedMode: false,
        showGharibWords: true,
      );

  QuranReaderSettings copyWith({
    double? fontSize,
    MushafReadingMode? readingMode,
    MushafThemePreset? themePreset,
    double? autoScrollSpeed,
    bool? hifzPeekMode,
    bool? keepScreenAwake,
    MushafEdition? mushafEdition,
    bool? usePaperMushafLayout,
    bool? tajweedColorsEnabled,
    bool? tajweedLinedMode,
    bool? showGharibWords,
  }) {
    return QuranReaderSettings(
      fontSize: (fontSize ?? this.fontSize).clamp(18.0, 44.0),
      readingMode: readingMode ?? this.readingMode,
      themePreset: themePreset ?? this.themePreset,
      autoScrollSpeed: (autoScrollSpeed ?? this.autoScrollSpeed).clamp(0.5, 3.0),
      hifzPeekMode: hifzPeekMode ?? this.hifzPeekMode,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      mushafEdition: mushafEdition ?? this.mushafEdition,
      usePaperMushafLayout: usePaperMushafLayout ?? this.usePaperMushafLayout,
      tajweedColorsEnabled: tajweedColorsEnabled ?? this.tajweedColorsEnabled,
      tajweedLinedMode: tajweedLinedMode ?? this.tajweedLinedMode,
      showGharibWords: showGharibWords ?? this.showGharibWords,
    );
  }
}

/// مجموعة البيانات القرآنية الكاملة المفهرسة في الذاكرة للوصول الفوري
class QuranDataset {
  const QuranDataset({
    required this.surahs,
    required this.ayahsByPage,
    required this.juzList,
    this.pageLayouts = const {},
  });

  static const int totalPages = 604;
  static const int totalSurahs = 114;
  static const int totalJuz = 30;
  static const String bismillahUthmani =
      'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

  final List<QuranSurah> surahs;
  final Map<int, List<QuranAyah>> ayahsByPage;
  final List<JuzMeta> juzList;
  final Map<int, MushafPageLayout> pageLayouts;

  QuranSurah surahByNumber(int number) => surahs[(number - 1).clamp(0, 113)];

  List<QuranAyah> ayahsOnPage(int page) =>
      ayahsByPage[page.clamp(1, totalPages)] ?? const [];

  MushafPageLayout? layoutForPage(int page) =>
      pageLayouts[page.clamp(1, totalPages)];

  QuranAyah? ayahByKey(int surahNumber, int ayahNumber) {
    if (surahNumber < 1 || surahNumber > surahs.length) return null;
    final ayahs = surahs[surahNumber - 1].ayahs;
    if (ayahNumber < 1 || ayahNumber > ayahs.length) return null;
    return ayahs[ayahNumber - 1];
  }
}
