/// مدخل كلمة غريبة من معجم «السراج في بيان غريب القرآن»
class GharibEntry {
  const GharibEntry({
    required this.word,
    required this.meaning,
  });

  final String word;
  final String meaning;
}

/// مجموعة معاني الكلمات الغريبة مفهرسة برقم الآية ("surah:ayah")
class GharibDataset {
  const GharibDataset({
    required this.sourceName,
    required this.authorName,
    required this.entriesByAyahKey,
  });

  final String sourceName;
  final String authorName;
  final Map<String, List<GharibEntry>> entriesByAyahKey;

  List<GharibEntry> forAyah(int surahNumber, int ayahNumber) =>
      entriesByAyahKey['$surahNumber:$ayahNumber'] ?? const [];

  List<GharibEntry> forKey(String ayahKey) =>
      entriesByAyahKey[ayahKey] ?? const [];
}

/// نطاق حرفي [start, end) داخل نص الآية يطابق كلمة أو عبارة غريبة
class GharibMatchRange {
  const GharibMatchRange({
    required this.start,
    required this.end,
    required this.entry,
  });

  final int start;
  final int end;
  final GharibEntry entry;
}

/// محرّك مطابقة ذكي بين الرسم العثماني في المصحف ورسم الإملاء في معجم «السراج»
class GharibMatcher {
  const GharibMatcher._();

  static final RegExp _diacriticsAndMarks = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640\u06E5\u06E6\u06E2\u06ED\u0653\u0654\u0655\u0615-\u0617\u200B-\u200F\u202A-\u202E\u06DD\u06DE\u06E9]',
  );

  static final RegExp _nonArabicLetters = RegExp(r'[^\u0621-\u064A\u0670\u0671]');

  /// تطبيع أساسي يحوّل الألف الخنجرية إلى ألف ويوحّد الهمزات والألف المقصورة والتاء المربوطة
  static String normalizeStandard(String input) {
    var s = input.replaceAll(_diacriticsAndMarks, '');
    s = s.replaceAll('\u0670', 'ا'); // ألف خنجرية -> ا
    s = s.replaceAll('\u0671', 'ا'); // همزة وصل -> ا
    s = s.replaceAll(_nonArabicLetters, '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '');
    return s;
  }

  /// هيكل صامت مرن يُسقط الألفات الوسطية الزائدة في الرسم العثماني (مثل صلوة/صلاة وسموت/سماوات)
  static String normalizeSkeleton(String input) {
    final std = normalizeStandard(input);
    if (std.length <= 2) return std;
    final buf = StringBuffer(std[0]);
    for (int i = 1; i < std.length; i++) {
      final ch = std[i];
      if (ch == 'ا') continue;
      // توحيد الواو الزائدة في الرسم العثماني قبل التاء مثل صلوة/زكوة/حيوة
      if (ch == 'و' && i + 1 < std.length && std[i + 1] == 'ه') continue;
      buf.write(ch);
    }
    return buf.toString();
  }

  static bool _tokensMatch(String ayahToken, String entryToken) {
    if (ayahToken.isEmpty || entryToken.isEmpty) return false;
    final aStd = normalizeStandard(ayahToken);
    final eStd = normalizeStandard(entryToken);
    if (aStd.isEmpty || eStd.isEmpty) return false;
    if (aStd == eStd) return true;

    final aSkel = normalizeSkeleton(ayahToken);
    final eSkel = normalizeSkeleton(entryToken);
    if (aSkel.isNotEmpty && aSkel == eSkel) return true;

    // مطابقة مع إسقاط حرف عطف/جر ملتصق بأول الكلمة العثمانية (و / ف / ب / ل / ك / ال)
    if (eStd.length >= 3) {
      for (final prefix in const ['و', 'ف', 'ب', 'ل', 'ك', 'ال', 'وال', 'فال', 'بال', 'كال', 'لل']) {
        if (aStd.startsWith(prefix) && aStd.length > prefix.length + 1) {
          final stripped = aStd.substring(prefix.length);
          if (stripped == eStd || normalizeSkeleton(stripped) == eSkel) {
            return true;
          }
        }
        if (eStd.startsWith(prefix) && eStd.length > prefix.length + 1) {
          final stripped = eStd.substring(prefix.length);
          if (aStd == stripped || aSkel == normalizeSkeleton(stripped)) {
            return true;
          }
        }
      }
    }

    // مطابقة مع إسقاط ألف الجماعة الفارقة أو تاء مفتوحة في الرسم العثماني (رحمت/رحمة)
    if (aStd.endsWith('ت') && eStd.endsWith('ه')) {
      if (aStd.substring(0, aStd.length - 1) == eStd.substring(0, eStd.length - 1)) {
        return true;
      }
    }
    return false;
  }

  /// استخراج نطاقات الكلمات الغريبة المطابقة داخل نص الآية العثماني بدون تداخل
  static List<GharibMatchRange> findMatches(
    String ayahText,
    List<GharibEntry> entries,
  ) {
    if (ayahText.isEmpty || entries.isEmpty) return const [];

    // تقسيم نص الآية إلى رموز (كلمات) مع حفظ مواقعها الحرفية الدقيقة
    final tokens = <({int start, int end, String text})>[];
    final tokenRe = RegExp(r'\S+');
    for (final m in tokenRe.allMatches(ayahText)) {
      final raw = m.group(0)!;
      // تجاهل علامات الوقف المستقلة (مثل ۚ ۖ ۗ ۘ ۙ ۛ ۜ)
      if (normalizeStandard(raw).isEmpty) continue;
      tokens.add((start: m.start, end: m.end, text: raw));
    }
    if (tokens.isEmpty) return const [];

    final usedTokenIndices = <int>{};
    final matches = <GharibMatchRange>[];

    for (final entry in entries) {
      final entryWords = entry.word
          .split(RegExp(r'\s+'))
          .where((w) => normalizeStandard(w).isNotEmpty)
          .toList(growable: false);
      if (entryWords.isEmpty) continue;

      final windowLen = entryWords.length;
      for (int i = 0; i <= tokens.length - windowLen; i++) {
        bool alreadyUsed = false;
        for (int k = 0; k < windowLen; k++) {
          if (usedTokenIndices.contains(i + k)) {
            alreadyUsed = true;
            break;
          }
        }
        if (alreadyUsed) continue;

        bool allMatch = true;
        for (int k = 0; k < windowLen; k++) {
          if (!_tokensMatch(tokens[i + k].text, entryWords[k])) {
            allMatch = false;
            break;
          }
        }
        if (allMatch) {
          for (int k = 0; k < windowLen; k++) {
            usedTokenIndices.add(i + k);
          }
          matches.add(
            GharibMatchRange(
              start: tokens[i].start,
              end: tokens[i + windowLen - 1].end,
              entry: entry,
            ),
          );
          break;
        }
      }
    }

    matches.sort((a, b) => a.start.compareTo(b.start));
    return matches;
  }

  /// مطابقة قائمة كلمات مقسّمة مسبقاً (كما في عارض التجويد) وإرجاع خريطة رقم الكلمة -> مدخل الغريب
  static Map<int, GharibEntry> matchWordList(
    List<String> words,
    List<GharibEntry> entries,
  ) {
    if (words.isEmpty || entries.isEmpty) return const {};

    // تصفية الرموز التي تحتوي حروفاً عربية فعلية مع حفظ الفهرس الأصلي
    final indexed = <({int origIdx, String text})>[];
    for (int i = 0; i < words.length; i++) {
      if (normalizeStandard(words[i]).isNotEmpty) {
        indexed.add((origIdx: i, text: words[i]));
      }
    }
    if (indexed.isEmpty) return const {};

    final result = <int, GharibEntry>{};
    final used = <int>{};

    for (final entry in entries) {
      final entryWords = entry.word
          .split(RegExp(r'\s+'))
          .where((w) => normalizeStandard(w).isNotEmpty)
          .toList(growable: false);
      if (entryWords.isEmpty) continue;

      final wLen = entryWords.length;
      for (int i = 0; i <= indexed.length - wLen; i++) {
        bool clash = false;
        for (int k = 0; k < wLen; k++) {
          if (used.contains(i + k)) {
            clash = true;
            break;
          }
        }
        if (clash) continue;

        bool ok = true;
        for (int k = 0; k < wLen; k++) {
          if (!_tokensMatch(indexed[i + k].text, entryWords[k])) {
            ok = false;
            break;
          }
        }
        if (ok) {
          for (int k = 0; k < wLen; k++) {
            used.add(i + k);
            result[indexed[i + k].origIdx] = entry;
          }
          break;
        }
      }
    }
    return result;
  }
}
