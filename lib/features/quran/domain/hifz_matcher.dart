import 'dart:math' as math;

import 'package:islam/features/quran/domain/quran_models.dart';

/// حالة كل كلمة أثناء جلسة التسميع الصوتي لطلاب التحفيظ
enum HifzWordStatus {
  /// مخفية قبل أن يقرأها الطالب
  hidden,

  /// تلاها الطالب بشكل صحيح
  correct,

  /// أخطأ فيها الطالب أو تجاوزها (تظهر باللون الأحمر الواضح)
  mistake,

  /// كشفها الطالب بطلب تلميح
  hinted,
}

class HifzTargetWord {
  const HifzTargetWord({
    required this.index,
    required this.surahNumber,
    required this.ayahNumber,
    required this.displayUthmani,
    required this.normalized,
    required this.isLastWordOfAyah,
    this.status = HifzWordStatus.hidden,
  });

  final int index;
  final int surahNumber;
  final int ayahNumber;
  final String displayUthmani;
  final String normalized;
  final bool isLastWordOfAyah;
  final HifzWordStatus status;

  String get ayahKey => '$surahNumber:$ayahNumber';

  HifzTargetWord copyWith({HifzWordStatus? status}) => HifzTargetWord(
        index: index,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        displayUthmani: displayUthmani,
        normalized: normalized,
        isLastWordOfAyah: isLastWordOfAyah,
        status: status ?? this.status,
      );
}

class HifzEvaluationResult {
  const HifzEvaluationResult({
    required this.words,
    required this.cursor,
    required this.hadNewMistake,
    required this.hadNewCorrect,
    required this.isCompleted,
    this.lastSpokenToken,
  });

  final List<HifzTargetWord> words;
  final int cursor;
  final bool hadNewMistake;
  final bool hadNewCorrect;
  final bool isCompleted;
  final String? lastSpokenToken;
}

class HifzMasteryReport {
  const HifzMasteryReport({
    required this.totalWords,
    required this.correctWords,
    required this.mistakeWords,
    required this.hintedWords,
    required this.ayahsNeedingReview,
  });

  final int totalWords;
  final int correctWords;
  final int mistakeWords;
  final int hintedWords;
  final List<int> ayahsNeedingReview;

  int get evaluatedWords => correctWords + mistakeWords + hintedWords;

  int get accuracyPercent {
    if (totalWords == 0) return 0;
    return ((correctWords / totalWords) * 100).round().clamp(0, 100);
  }
}

/// محرّك تطبيع ومطابقة التلاوة القرآنية بالرسم العثماني مع مخرجات التعرف الصوتي العربي
class HifzWordMatcher {
  const HifzWordMatcher._();

  // إزالة جميع حركات التشكيل والألف الخنجرية وعلامات الوقف والتطويل
  static final RegExp _diacriticsAndStops = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200C\u200D\uFEFF\u06DD\u06DE\u06E9]',
  );

  // إزالة علامات الترقيم والرموز غير العربية
  static final RegExp _nonArabicChars = RegExp(r'[^\u0621-\u064A\s]');

  // علامات الوقف المنفصلة التي قد تظهر كرموز مستقلة داخل النص العثماني
  static final RegExp _standaloneStopMarks = RegExp(r'^[\u06D6-\u06ED\u06DE\u06E9۞۩]+$');

  /// قاموس مطابقة الفروق الإملائية الشهيرة بين الرسم العثماني والإملاء القياسي لمحرّك الصوت
  static const Map<String, String> _uthmaniToStandardMap = {
    'الصلوه': 'الصلاه',
    'صلوه': 'صلاه',
    'الزكوه': 'الزكاه',
    'زكوه': 'زكاه',
    'الحيوه': 'الحياه',
    'حيوه': 'حياه',
    'الغدوه': 'الغداه',
    'الربوا': 'الربا',
    'مشكوه': 'مشكاه',
    'النجوه': 'النجاه',
    'سموت': 'سماوات',
    'السموت': 'السماوات',
    'السموات': 'السماوات',
    'الرحمن': 'الرحمن',
    'العلمين': 'العالمين',
    'الصلحين': 'الصالحين',
    'الظلمين': 'الظالمين',
    'المسلين': 'المسلمين',
    'الكتب': 'الكتاب',
    'كتب': 'كتاب',
    'ابرهيم': 'ابراهيم',
    'اسمعيل': 'اسماعيل',
    'اسحق': 'اسحاق',
    'سليمن': 'سليمان',
    'هرون': 'هارون',
    'لقمن': 'لقمان',
    'عمرن': 'عمران',
    'شيا': 'شيئا',
    'هدا': 'هذا',
    'هذان': 'هذان',
    'هولاء': 'هؤلاء',
    'اوليك': 'اولئك',
    'ذلك': 'ذلك',
    'ذالك': 'ذلك',
    'لكن': 'لكن',
    'لاكن': 'لكن',
    'اله': 'اله',
    'الاله': 'الاله',
    'يايها': 'ياايها',
    'اليل': 'الليل',
    'الذين': 'الذين',
    'التي': 'التي',
    'ملك': 'مالك',
    'صرط': 'صراط',
    'الصرط': 'الصراط',
    'المستقيم': 'المستقيم',
    'المغضوب': 'المغضوب',
    'الضالين': 'الضالين',
    'مايه': 'مائه',
    'ءامنوا': 'امنوا',
    'ءامن': 'امن',
    'ءادم': 'ادم',
    'ءايت': 'ايات',
    'ايت': 'ايات',
    'الاخره': 'الاخره',
    'اولوا': 'اولو',
    'الشيطن': 'الشيطان',
    'شيطن': 'شيطان',
    'سبحن': 'سبحان',
    'قرءان': 'قران',
    'القرءان': 'القران',
    'موسى': 'موسي',
    'عيسى': 'عيسي',
    'يحيى': 'يحيي',
    'الهدى': 'الهدي',
    'التقوى': 'التقوي',
  };

  /// تطبيع أي كلمة عربية أو عثمانية إلى صورة موحّدة دقيقة للمقارنة الصوتية
  static String normalizeWord(String raw) {
    if (raw.isEmpty) return '';
    var s = raw
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ئ', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ة', 'ه')
        .replaceAll('ک', 'ك')
        .replaceAll('ی', 'ي')
        .replaceAll(_diacriticsAndStops, '')
        .replaceAll(_nonArabicChars, '')
        .trim();

    if (s.isEmpty) return '';

    // توحيد الهمزة المفردة الساكنة في بداية/وسط الكلمة العثمانية (مثل ءامن -> امن)
    s = s.replaceAll('ءا', 'ا').replaceAll('ء', '');

    // إزالة الألف الفارقة المتطرفة في واو الجماعة إن اختلفت بين المصحف ومحرك الصوت
    if (_uthmaniToStandardMap.containsKey(s)) {
      s = _uthmaniToStandardMap[s]!;
    }
    return s;
  }

  /// تحويل قائمة من الآيات إلى قائمة كلمات هدف مرتّبة مع تجاهل رموز الوقف المنفصلة
  static List<HifzTargetWord> buildTargets(List<QuranAyah> ayahs) {
    final result = <HifzTargetWord>[];
    int runningIndex = 0;

    for (final ayah in ayahs) {
      final rawParts = ayah.uthmaniText
          .split(RegExp(r'\s+'))
          .where((p) => p.trim().isNotEmpty && !_standaloneStopMarks.hasMatch(p.trim()))
          .toList(growable: false);

      final validPairs = <({String display, String norm})>[];
      for (final raw in rawParts) {
        final norm = normalizeWord(raw);
        if (norm.isNotEmpty) {
          validPairs.add((display: raw, norm: norm));
        }
      }

      for (int i = 0; i < validPairs.length; i++) {
        result.add(
          HifzTargetWord(
            index: runningIndex++,
            surahNumber: ayah.surahNumber,
            ayahNumber: ayah.ayahNumber,
            displayUthmani: validPairs[i].display,
            normalized: validPairs[i].norm,
            isLastWordOfAyah: i == validPairs.length - 1,
          ),
        );
      }
    }
    return result;
  }

  /// تقسيم الجملة المنطوقة من الميكروفون إلى كلمات مطبّعة
  static List<String> tokenizeSpoken(String spokenTranscript) {
    if (spokenTranscript.trim().isEmpty) return const [];
    final tokens = <String>[];
    for (final part in spokenTranscript.trim().split(RegExp(r'\s+'))) {
      final norm = normalizeWord(part);
      if (norm.isNotEmpty) {
        tokens.add(norm);
      }
    }
    return tokens;
  }

  /// هل تطابق الكلمة المنطوقة الكلمة القرآنية المطلوبة (مع تسامح مدروس لفروق النطق العثماني)؟
  static bool wordsMatch(String expectedNorm, String spokenNorm) {
    if (expectedNorm.isEmpty || spokenNorm.isEmpty) return false;
    if (expectedNorm == spokenNorm) return true;

    // حالات خاصة شائعة (مثل «يا أيها» ينطقها محرك الصوت كلمتين أو كلمة)
    if ((expectedNorm == 'ملك' && spokenNorm == 'مالك') ||
        (expectedNorm == 'مالك' && spokenNorm == 'ملك')) {
      return true;
    }

    // تسامح حذف/إضافة «ال» أو حرف مد واحد للكلمات الطويلة
    final maxLen = math.max(expectedNorm.length, spokenNorm.length);
    if (maxLen <= 2) {
      return expectedNorm == spokenNorm;
    }
    final dist = _levenshtein(expectedNorm, spokenNorm);
    if (maxLen <= 4) {
      return dist <= 1;
    }
    final similarity = 1.0 - (dist / maxLen);
    return similarity >= 0.72;
  }

  /// معالجة دفعة جديدة من الكلمات المنطوقة انطلاقاً من موضع المؤشر الحالي
  static HifzEvaluationResult applySpokenTokens({
    required List<HifzTargetWord> currentWords,
    required int currentCursor,
    required List<String> newSpokenTokens,
  }) {
    if (newSpokenTokens.isEmpty || currentCursor >= currentWords.length) {
      return HifzEvaluationResult(
        words: currentWords,
        cursor: currentCursor,
        hadNewMistake: false,
        hadNewCorrect: false,
        isCompleted: currentCursor >= currentWords.length,
      );
    }

    final updated = List<HifzTargetWord>.from(currentWords);
    int cursor = currentCursor;
    bool hadMistake = false;
    bool hadCorrect = false;
    String? lastToken;

    for (final spoken in newSpokenTokens) {
      if (cursor >= updated.length) break;
      lastToken = spoken;

      // 1. هل تطابق الكلمة الحالية؟
      if (wordsMatch(updated[cursor].normalized, spoken)) {
        updated[cursor] = updated[cursor].copyWith(
          status: updated[cursor].status == HifzWordStatus.mistake
              ? HifzWordStatus.correct
              : HifzWordStatus.correct,
        );
        cursor++;
        hadCorrect = true;
        continue;
      }

      // 2. هل تلا الطالب كلمة مركّبة (مثل «يا أيها» -> كلمتان متتاليتان نطقهما محرك الصوت ككلمة أو العكس)؟
      if (cursor + 1 < updated.length &&
          wordsMatch(
            updated[cursor].normalized + updated[cursor + 1].normalized,
            spoken,
          )) {
        updated[cursor] = updated[cursor].copyWith(status: HifzWordStatus.correct);
        updated[cursor + 1] =
            updated[cursor + 1].copyWith(status: HifzWordStatus.correct);
        cursor += 2;
        hadCorrect = true;
        continue;
      }

      // 3. هل تجاوز الطالب كلمة أو كلمتين وقرأ التي بعدها؟ نلوّن المتجاوزة بالأحمر ونكمل بسلاسة
      int lookAheadMatch = -1;
      for (int offset = 1; offset <= 2; offset++) {
        final probe = cursor + offset;
        if (probe < updated.length &&
            wordsMatch(updated[probe].normalized, spoken)) {
          lookAheadMatch = probe;
          break;
        }
      }

      if (lookAheadMatch != -1) {
        for (int m = cursor; m < lookAheadMatch; m++) {
          if (updated[m].status == HifzWordStatus.hidden) {
            updated[m] = updated[m].copyWith(status: HifzWordStatus.mistake);
            hadMistake = true;
          }
        }
        updated[lookAheadMatch] =
            updated[lookAheadMatch].copyWith(status: HifzWordStatus.correct);
        cursor = lookAheadMatch + 1;
        hadCorrect = true;
        continue;
      }

      // 4. كلمة خاطئة: نكشف الكلمة المطلوبة باللون الأحمر ليتنبه الطالب فوراً
      if (updated[cursor].status != HifzWordStatus.mistake) {
        updated[cursor] = updated[cursor].copyWith(
          status: HifzWordStatus.mistake,
        );
        hadMistake = true;
      }
    }

    return HifzEvaluationResult(
      words: updated,
      cursor: cursor,
      hadNewMistake: hadMistake,
      hadNewCorrect: hadCorrect,
      isCompleted: cursor >= updated.length,
      lastSpokenToken: lastToken,
    );
  }

  /// بناء تقرير إتقان التسميع في نهاية الجلسة
  static HifzMasteryReport buildReport(List<HifzTargetWord> words) {
    int correct = 0;
    int mistake = 0;
    int hinted = 0;
    final reviewAyahs = <int>{};

    for (final w in words) {
      switch (w.status) {
        case HifzWordStatus.correct:
          correct++;
        case HifzWordStatus.mistake:
          mistake++;
          reviewAyahs.add(w.ayahNumber);
        case HifzWordStatus.hinted:
          hinted++;
          reviewAyahs.add(w.ayahNumber);
        case HifzWordStatus.hidden:
          break;
      }
    }

    final sortedAyahs = reviewAyahs.toList()..sort();
    return HifzMasteryReport(
      totalWords: words.length,
      correctWords: correct,
      mistakeWords: mistake,
      hintedWords: hinted,
      ayahsNeedingReview: sortedAyahs,
    );
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }
}
