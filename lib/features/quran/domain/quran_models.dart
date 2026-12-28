import 'package:flutter/material.dart';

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
    final cleanSurah = surahNameAr
        .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('ٱ', 'ا');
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

  /// هل تبدأ السورة ببسملة مستقلة (جميع السور ما عدا الفاتحة والتوبة)
  bool get showsOpeningBismillah => number != 1 && number != 9;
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
        orElse: () => MushafReadingMode.paged604,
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
        MushafThemePreset.dark => const Color(0xFF0D1824),
      };

  Color get surfaceColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFFF4EAD2),
        MushafThemePreset.light => const Color(0xFFF2F6F5),
        MushafThemePreset.dark => const Color(0xFF152536),
      };

  Color get textColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFF231D14),
        MushafThemePreset.light => const Color(0xFF121C24),
        MushafThemePreset.dark => const Color(0xFFECEAE2),
      };

  Color get accentColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFF0D6E5B),
        MushafThemePreset.light => const Color(0xFF0D6E5B),
        MushafThemePreset.dark => const Color(0xFFE5BE67),
      };

  Color get borderColor => switch (this) {
        MushafThemePreset.sepia => const Color(0xFFDCC9A3),
        MushafThemePreset.light => const Color(0xFFD9E4E0),
        MushafThemePreset.dark => const Color(0xFF243B53),
      };

  static MushafThemePreset fromKey(String? key) =>
      MushafThemePreset.values.firstWhere(
        (p) => p.key == key,
        orElse: () => MushafThemePreset.sepia,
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
  });

  final double fontSize;
  final MushafReadingMode readingMode;
  final MushafThemePreset themePreset;
  final double autoScrollSpeed;
  final bool hifzPeekMode;
  final bool keepScreenAwake;

  factory QuranReaderSettings.defaults() => const QuranReaderSettings(
        fontSize: 25.0,
        readingMode: MushafReadingMode.paged604,
        themePreset: MushafThemePreset.sepia,
        autoScrollSpeed: 1.0,
        hifzPeekMode: false,
        keepScreenAwake: true,
      );

  QuranReaderSettings copyWith({
    double? fontSize,
    MushafReadingMode? readingMode,
    MushafThemePreset? themePreset,
    double? autoScrollSpeed,
    bool? hifzPeekMode,
    bool? keepScreenAwake,
  }) {
    return QuranReaderSettings(
      fontSize: (fontSize ?? this.fontSize).clamp(18.0, 38.0),
      readingMode: readingMode ?? this.readingMode,
      themePreset: themePreset ?? this.themePreset,
      autoScrollSpeed: (autoScrollSpeed ?? this.autoScrollSpeed).clamp(0.5, 3.0),
      hifzPeekMode: hifzPeekMode ?? this.hifzPeekMode,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
    );
  }
}

/// مجموعة البيانات القرآنية الكاملة المفهرسة في الذاكرة للوصول الفوري
class QuranDataset {
  const QuranDataset({
    required this.surahs,
    required this.ayahsByPage,
    required this.juzList,
  });

  static const int totalPages = 604;
  static const int totalSurahs = 114;
  static const int totalJuz = 30;
  static const String bismillahUthmani =
      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

  final List<QuranSurah> surahs;
  final Map<int, List<QuranAyah>> ayahsByPage;
  final List<JuzMeta> juzList;

  QuranSurah surahByNumber(int number) => surahs[(number - 1).clamp(0, 113)];

  List<QuranAyah> ayahsOnPage(int page) =>
      ayahsByPage[page.clamp(1, totalPages)] ?? const [];
}
