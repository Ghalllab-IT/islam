import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:islam/features/tajweed/domain/tajweed_book_models.dart';

/// مقطع نصي واحد داخل آية يحمل حكم التجويد اللوني (أو نصاً عادياً عند null)
class TajweedSegment {
  const TajweedSegment({
    required this.text,
    this.category,
  });

  final String text;
  final TajweedColorCategory? category;
}

/// محلّل مكدّس (Stack-based) لنصوص التجويد الرسمية (`text_uthmani_tajweed`)
/// - يدعم الوسوم المتداخلة مثل `<tajweed class=madda_obligatory>...<tajweed class=slnt>...</tajweed></tajweed>`
/// - يربط الحركات وعلامات المدّ المركّبة (مثل الألف الخنجرية `ٰ` والمدّة `ٓ`) بحرفها الأساسي داخل نفس الـ `TextSpan`
///   لمنع ظهور أي دائرة منقطة `◌` في محرّك تشكيل الحروف العربية (HarfBuzz)
class TajweedParser {
  const TajweedParser._();

  static final RegExp _tokenRegex =
      RegExp(r'<tajweed\s+class=([a-z_]+)>|</tajweed>');

  /// هل الرمز علامة تشكيل أو مدّ غير متباعدة (Unicode Mn) تحتاج لحرف أساس قبلها في نفس الـ TextSpan؟
  static bool _isCombiningMark(int codeUnit) {
    return (codeUnit >= 0x0610 && codeUnit <= 0x061A) ||
        (codeUnit >= 0x064B && codeUnit <= 0x065F) ||
        codeUnit == 0x0670 || // الألف الخنجرية
        (codeUnit >= 0x06D6 && codeUnit <= 0x06DC) ||
        (codeUnit >= 0x06DF && codeUnit <= 0x06E4) ||
        (codeUnit >= 0x06E7 && codeUnit <= 0x06E8) ||
        (codeUnit >= 0x06EA && codeUnit <= 0x06ED);
  }

  static TajweedColorCategory? categoryFromClass(String rawClass) {
    return switch (rawClass) {
      'madda_necessary' => TajweedColorCategory.maddNecessary,
      'madda_obligatory' => TajweedColorCategory.maddObligatory,
      'madda_permissible' || 'madda_normal' => TajweedColorCategory.maddPermissible,
      'qalaqah' => TajweedColorCategory.qalqalah,
      'ghunnah' ||
      'idgham_ghunnah' ||
      'idgham_shafawi' ||
      'ikhafa' ||
      'ikhafa_shafawi' ||
      'iqlab' =>
        TajweedColorCategory.ghunnah,
      'ham_wasl' ||
      'laam_shamsiyah' ||
      'slnt' ||
      'idgham_wo_ghunnah' ||
      'idgham_mutajanisayn' ||
      'idgham_mutaqaribayn' =>
        TajweedColorCategory.silent,
      _ => null,
    };
  }

  static const int _maxCacheEntries = 2500;
  static final Map<String, List<TajweedSegment>> _parseCache = {};
  static final Map<String, List<List<TajweedSegment>>> _wordsCache = {};

  /// تحليل نص آية موسوم بـ `<tajweed ...>` إلى قائمة مقاطع مسطّحة خالية من الدوائر المنقطة
  /// مع تخزين مؤقت في الذاكرة لتجنب إعادة التحليل أثناء التمرير السريع (120Hz)
  static List<TajweedSegment> parse(String markup) {
    if (markup.isEmpty) return const [];
    final cached = _parseCache[markup];
    if (cached != null) return cached;

    final rawSegments = <TajweedSegment>[];
    final stack = <TajweedColorCategory?>[];
    int pos = 0;

    void emit(String chunk) {
      if (chunk.isEmpty) return;
      final clean = chunk.replaceAll('\u200c', '');
      if (clean.isEmpty) return;
      final cat = stack.isEmpty ? null : stack.last;
      if (rawSegments.isNotEmpty && rawSegments.last.category == cat) {
        rawSegments[rawSegments.length - 1] = TajweedSegment(
          text: rawSegments.last.text + clean,
          category: cat,
        );
      } else {
        rawSegments.add(TajweedSegment(text: clean, category: cat));
      }
    }

    for (final match in _tokenRegex.allMatches(markup)) {
      if (match.start > pos) {
        emit(markup.substring(pos, match.start));
      }
      final cls = match.group(1);
      if (cls != null) {
        stack.add(categoryFromClass(cls));
      } else if (stack.isNotEmpty) {
        stack.removeLast();
      }
      pos = match.end;
    }
    if (pos < markup.length) {
      emit(markup.substring(pos));
    }

    final result = List<TajweedSegment>.unmodifiable(
      _attachLeadingCombiningMarks(rawSegments),
    );
    if (_parseCache.length >= _maxCacheEntries) {
      _parseCache.clear();
    }
    _parseCache[markup] = result;
    return result;
  }

  /// ربط أي مقطع يبدأ بحركة مركّبة (مثل الألف الخنجرية `ٰ` بعد حرف غير متصل مثل `رَ`)
  /// بآخر حرف أساس في المقطع السابق حتى يُشكِّل HarfBuzz الكلمة كاملة بلا أي دائرة منقطة `◌`
  static List<TajweedSegment> _attachLeadingCombiningMarks(
    List<TajweedSegment> input,
  ) {
    if (input.length <= 1) return input;
    final out = <TajweedSegment>[];

    for (final seg in input) {
      if (seg.text.isEmpty) continue;

      if (out.isNotEmpty && _isCombiningMark(seg.text.codeUnitAt(0))) {
        final prev = out.last;
        final prevText = prev.text;
        // البحث للخلف عن آخر حرف أساس (غير حركة مركبة وغير مسافة)
        int clusterStart = prevText.length - 1;
        while (clusterStart >= 0 &&
            _isCombiningMark(prevText.codeUnitAt(clusterStart))) {
          clusterStart--;
        }

        if (clusterStart >= 0 && prevText.codeUnitAt(clusterStart) != 0x20) {
          final prefix = prevText.substring(0, clusterStart);
          final baseCluster = prevText.substring(clusterStart);

          if (prefix.isEmpty) {
            out.removeLast();
          } else {
            out[out.length - 1] = TajweedSegment(
              text: prefix,
              category: prev.category,
            );
          }

          final mergedText = baseCluster + seg.text;
          if (out.isNotEmpty && out.last.category == seg.category) {
            out[out.length - 1] = TajweedSegment(
              text: out.last.text + mergedText,
              category: seg.category,
            );
          } else {
            out.add(TajweedSegment(text: mergedText, category: seg.category));
          }
          continue;
        }
      }

      if (out.isNotEmpty && out.last.category == seg.category) {
        out[out.length - 1] = TajweedSegment(
          text: out.last.text + seg.text,
          category: seg.category,
        );
      } else {
        out.add(seg);
      }
    }

    return out;
  }

  /// تقسيم مقاطع الآية إلى كلمات ملوّنة لمطابقتها بدقة 1:1 مع أسطر مصحف المدينة (15 سطراً)
  /// مع استبعاد رمز بداية الحزب المستقل `۞` لأن `MadinahPaperPageView` يعرضه من بيانات الأسطر مباشرة
  static List<List<TajweedSegment>> parseWords(String markup) {
    if (markup.isEmpty) return const [];
    final cached = _wordsCache[markup];
    if (cached != null) return cached;

    final flat = parse(markup);
    final words = <List<TajweedSegment>>[];
    var current = <TajweedSegment>[];

    void flushWord() {
      if (current.isEmpty) return;
      final joined = current.map((s) => s.text).join().trim();
      if (joined.isNotEmpty && joined != '۞') {
        words.add(List<TajweedSegment>.unmodifiable(current));
      }
      current = <TajweedSegment>[];
    }

    for (final seg in flat) {
      final parts = seg.text.split(' ');
      for (int i = 0; i < parts.length; i++) {
        if (parts[i].isNotEmpty) {
          current.add(TajweedSegment(text: parts[i], category: seg.category));
        }
        if (i < parts.length - 1) {
          flushWord();
        }
      }
    }
    flushWord();
    final result = List<List<TajweedSegment>>.unmodifiable(words);
    if (_wordsCache.length >= _maxCacheEntries) {
      _wordsCache.clear();
    }
    _wordsCache[markup] = result;
    return result;
  }

  /// بناء `InlineSpan` ملوّن بأحكام التجويد مع الحفاظ الكامل على اتصال الحروف العربية
  static List<InlineSpan> buildSpans(
    List<TajweedSegment> segments, {
    required Color defaultColor,
    required bool isDark,
    Color? backgroundColor,
    GestureRecognizer? recognizer,
  }) {
    return [
      for (final seg in segments)
        TextSpan(
          text: seg.text,
          recognizer: recognizer,
          style: TextStyle(
            color: seg.category == null
                ? defaultColor
                : seg.category!.colorFor(isDark: isDark),
            backgroundColor: backgroundColor,
          ),
        ),
    ];
  }
}
