import 'package:flutter/material.dart';

/// تصنيف الألوان المعتمدة في مصحف التجويد وكتاب التجويد الشامل
enum TajweedColorCategory {
  maddNecessary(
    labelAr: 'المد اللازم (٦ حركات)',
    shortLabel: 'مد لازم',
    chapterId: 'madd',
    lightColor: Color(0xFFC62828),
    darkColor: Color(0xFFFF5252),
  ),
  maddObligatory(
    labelAr: 'المد الواجب المتصل والمنفصل (٤–٥ حركات)',
    shortLabel: 'مد واجب/جائز',
    chapterId: 'madd',
    lightColor: Color(0xFFE64A19),
    darkColor: Color(0xFFFF6E40),
  ),
  maddPermissible(
    labelAr: 'المد العارض للسكون والطبيعي (٢–٦ حركات)',
    shortLabel: 'مد عارض/طبيعي',
    chapterId: 'madd',
    lightColor: Color(0xFFD97706),
    darkColor: Color(0xFFFFB74D),
  ),
  qalqalah(
    labelAr: 'القلقلة (قطب جد)',
    shortLabel: 'قلقلة',
    chapterId: 'qalqalah_tafkheem',
    lightColor: Color(0xFF0284C7),
    darkColor: Color(0xFF29D3E6),
  ),
  ghunnah(
    labelAr: 'الغنة والإدغام بغنة والإخفاء والإقلاب (حركتان)',
    shortLabel: 'غنة / إدغام / إخفاء',
    chapterId: 'nun_sakinah',
    lightColor: Color(0xFF15803D),
    darkColor: Color(0xFF4ADE80),
  ),
  silent(
    labelAr: 'حروف لا تُنطق (إدغام بلا غنة / همزة وصل / لام شمسية)',
    shortLabel: 'لا يُنطق / إدغام بلا غنة',
    chapterId: 'nun_sakinah',
    lightColor: Color(0xFF8A949E),
    darkColor: Color(0xFF8E99A4),
  );

  const TajweedColorCategory({
    required this.labelAr,
    required this.shortLabel,
    required this.chapterId,
    required this.lightColor,
    required this.darkColor,
  });

  final String labelAr;
  final String shortLabel;
  final String chapterId;
  final Color lightColor;
  final Color darkColor;

  Color colorFor({required bool isDark}) => isDark ? darkColor : lightColor;
}

class TajweedExample {
  const TajweedExample({
    required this.before,
    required this.highlighted,
    required this.after,
    required this.surahRef,
    required this.note,
    this.colorCategory,
  });

  final String before;
  final String highlighted;
  final String after;
  final String surahRef;
  final String note;
  final TajweedColorCategory? colorCategory;

  String get plainText => '$before$highlighted$after';
}

class TajweedTableData {
  const TajweedTableData({
    required this.title,
    required this.headers,
    required this.rows,
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class TajweedLesson {
  const TajweedLesson({
    required this.id,
    required this.title,
    required this.summary,
    required this.paragraphs,
    this.keyLetters = '',
    this.colorCategory,
    this.examples = const [],
    this.tables = const [],
    this.practicalTip = '',
  });

  final String id;
  final String title;
  final String summary;
  final List<String> paragraphs;
  final String keyLetters;
  final TajweedColorCategory? colorCategory;
  final List<TajweedExample> examples;
  final List<TajweedTableData> tables;
  final String practicalTip;

  String get searchableText =>
      '$title $summary ${paragraphs.join(' ')} $keyLetters $practicalTip';
}

class TajweedChapter {
  const TajweedChapter({
    required this.id,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.lessons,
  });

  final String id;
  final int number;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<TajweedLesson> lessons;
}
