import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/tajweed_parser.dart';
import 'package:islam/features/tajweed/domain/tajweed_book_models.dart';

/// وضع «مصحف التجويد المخطّط المكبّر» المطابق لطلب المستخدم:
/// - خط عثماني كبير فائق الوضوح (KfgqpcHafs) بألوان أحكام التجويد الرسمية حرفاً بحرف
/// - فواصل أفقية بارزة بين كل سطر وآخر لتسهيل التركيز وتتبع أحكام التجويد
/// - مفتاح ألوان تفاعلي أسفل الصفحة يفتح شرح الحكم مباشرة في «كتاب التجويد الشامل»
/// - لمسة واحدة لإظهار/إخفاء القائمة السفلية (أو إيقاف التمرير) + ضغط مطوّل على أي آية للتفسير والصوت
class TajweedLinedPageView extends StatefulWidget {
  const TajweedLinedPageView({
    super.key,
    required this.dataset,
    required this.pageNumber,
    required this.tajweedMatrix,
    required this.scrollController,
    required this.themePreset,
    required this.fontSize,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onAyahLongPress,
    this.gharibDataset,
    this.onGharibTap,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final List<List<String>>? tajweedMatrix;
  final ScrollController scrollController;
  final MushafThemePreset themePreset;
  final double fontSize;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final GharibDataset? gharibDataset;
  final void Function(QuranAyah ayah, GharibEntry entry, Offset? globalPos)?
      onGharibTap;

  @override
  State<TajweedLinedPageView> createState() => _TajweedLinedPageViewState();
}

class _TajweedLinedPageViewState extends State<TajweedLinedPageView> {
  final Map<String, GlobalKey> _ayahKeys = {};
  String? _lastScrolledKey;

  // تخزين مؤقت للأسطر المحسوبة لتفادي إعادة قياس TextPainter أثناء التمرير والتحديثات
  int? _cachedPageNumber;
  double? _cachedLineWidth;
  double? _cachedFontSize;
  bool? _cachedHasTajweed;
  bool? _cachedHasGharib;
  List<_LinedBlock>? _cachedBlocks;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToHighlighted();
  }

  @override
  void didUpdateWidget(covariant TajweedLinedPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightedKey != widget.highlightedKey ||
        oldWidget.pageNumber != widget.pageNumber) {
      _scheduleScrollToHighlighted();
    }
  }

  void _scheduleScrollToHighlighted() {
    final target = widget.highlightedKey;
    if (target == null || target == _lastScrolledKey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _ayahKeys[target];
      final ctx = key?.currentContext;
      if (ctx != null) {
        _lastScrolledKey = target;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  List<_LinedBlock> _resolveBlocks({
    required List<QuranAyah> ayahs,
    required double lineWidth,
    required double bigFontSize,
  }) {
    final hasTajweed = widget.tajweedMatrix != null;
    final hasGharib = widget.gharibDataset != null;
    if (_cachedBlocks != null &&
        _cachedPageNumber == widget.pageNumber &&
        _cachedLineWidth == lineWidth &&
        _cachedFontSize == bigFontSize &&
        _cachedHasTajweed == hasTajweed &&
        _cachedHasGharib == hasGharib) {
      return _cachedBlocks!;
    }

    final blocks = <_LinedBlock>[];
    final wordTokens = <_TajweedToken>[];

    void flushTokens() {
      if (wordTokens.isEmpty) return;
      final packed = _packIntoVisualLines(
        wordTokens,
        maxWidth: lineWidth,
        fontSize: bigFontSize,
      );
      for (final line in packed) {
        blocks.add(_LinedBlock.textLine(line));
      }
      wordTokens.clear();
    }

    int? lastSurah;
    for (final ayah in ayahs) {
      if (ayah.ayahNumber == 1 && lastSurah != ayah.surahNumber) {
        flushTokens();
        final surah = widget.dataset.surahByNumber(ayah.surahNumber);
        blocks.add(_LinedBlock.surahHeader(surah));
        if (surah.showsOpeningBismillah) {
          blocks.add(const _LinedBlock.basmalah());
        }
      }
      lastSurah = ayah.surahNumber;

      final markup = _lookupMarkup(ayah.surahNumber, ayah.ayahNumber);
      final words = markup != null
          ? TajweedParser.parseWords(markup)
          : ayah.uthmaniText
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .map((w) => [TajweedSegment(text: w)])
              .toList(growable: false);

      final gharibEntries = widget.gharibDataset?.forKey(ayah.key) ?? const [];
      final matchedByIdx = gharibEntries.isEmpty
          ? const <int, GharibEntry>{}
          : GharibMatcher.matchWordList(
              words.map((segs) => segs.map((s) => s.text).join()).toList(),
              gharibEntries,
            );

      for (int wIdx = 0; wIdx < words.length; wIdx++) {
        wordTokens.add(
          _TajweedToken(
            ayah: ayah,
            segments: words[wIdx],
            isEndMarker: false,
            gharibEntry: matchedByIdx[wIdx],
          ),
        );
      }
      wordTokens.add(
        _TajweedToken(
          ayah: ayah,
          segments: [
            TajweedSegment(
              text: ArabicFormatters.formatInt(
                ayah.ayahNumber,
                useArabicDigits: true,
              ),
            ),
          ],
          isEndMarker: true,
        ),
      );
    }
    flushTokens();

    _cachedPageNumber = widget.pageNumber;
    _cachedLineWidth = lineWidth;
    _cachedFontSize = bigFontSize;
    _cachedHasTajweed = hasTajweed;
    _cachedHasGharib = hasGharib;
    _cachedBlocks = blocks;
    return blocks;
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.themePreset;
    final isDark = preset == MushafThemePreset.dark;
    final canvasBg = isDark ? const Color(0xFF000000) : preset.backgroundColor;
    final ruleLineColor = isDark
        ? Colors.white.withValues(alpha: 0.72)
        : preset.borderColor.withValues(alpha: 0.95);
    final bookmarkedKeys = widget.bookmarks.map((b) => b.key).toSet();

    final ayahs = widget.dataset.ayahsOnPage(widget.pageNumber);
    final layout = widget.dataset.layoutForPage(widget.pageNumber);
    final primarySurah = widget.dataset.surahByNumber(
      layout?.primarySurahNumber ??
          (ayahs.isNotEmpty ? ayahs.first.surahNumber : 1),
    );
    final juzHizbText = layout != null
        ? formatMadinahJuzHizb(
            layout.juzNumber,
            layout.rubElHizb,
            useArabicDigits: true,
          )
        : 'الجزء ${ArabicFormatters.formatInt(ayahs.isNotEmpty ? ayahs.first.juz : 1, useArabicDigits: true)}';
    final pageAr = ArabicFormatters.formatInt(
      widget.pageNumber,
      useArabicDigits: true,
    );

    // حجم خط مكبّر وواضح جداً لإبراز حروف التجويد الملوّنة
    final bigFontSize = (widget.fontSize + 9.0).clamp(28.0, 48.0);

    _ayahKeys.clear();
    final boundKeys = <String>{};

    return Container(
      color: canvasBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = math.min(constraints.maxWidth, 680.0);
          final lineWidth = math.max(220.0, maxWidth - 24.0);
          final blocks = _resolveBlocks(
            ayahs: ayahs,
            lineWidth: lineWidth,
            bigFontSize: bigFontSize,
          );

          return SingleChildScrollView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 112),
            child: Center(
              child: SizedBox(
                width: lineWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الترويسة العلوية الهادئة (اسم السورة + رقم الصفحة + الجزء)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Text(
                            primarySurah.nameAr,
                            style: TextStyle(
                              fontFamily: 'KfgqpcHafs',
                              fontSize: 15,
                              color: preset.mutedTextColor,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            pageAr,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: preset.accentColor,
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            flex: 2,
                            child: Text(
                              juzHizbText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: preset.mutedTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1.4, thickness: 1.2, color: ruleLineColor),

                    // الأسطر المكبّرة المفصولة بخطوط أفقية واضحة (مطابقة للصورة المرجعية)
                    for (final block in blocks) ...[
                      if (block.surah != null)
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: preset.surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.gold.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Text(
                            block.surah!.nameAr,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'KfgqpcHafs',
                              fontSize: (bigFontSize * 0.72).clamp(20.0, 30.0),
                              color: preset.textColor,
                            ),
                          ),
                        )
                      else if (block.isBasmalah)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            QuranDataset.bismillahUthmani,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'KfgqpcHafs',
                              fontSize: (bigFontSize * 0.82).clamp(22.0, 34.0),
                              color: preset.textColor,
                              height: 1.6,
                            ),
                          ),
                        )
                      else
                        Builder(
                          builder: (context) {
                            final lineTokens = block.tokens!;
                            GlobalKey? anchorKey;
                            for (final tk in lineTokens) {
                              if (boundKeys.add(tk.ayah.key)) {
                                final k = GlobalKey();
                                _ayahKeys[tk.ayah.key] = k;
                                anchorKey ??= k;
                              }
                            }
                            return RepaintBoundary(
                              child: Container(
                                key: anchorKey,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: ruleLineColor,
                                      width: 1.15,
                                    ),
                                  ),
                                ),
                                child: _LinedTajweedTextRow(
                                  tokens: lineTokens,
                                  fontSize: bigFontSize,
                                  isDark: isDark,
                                  preset: preset,
                                  bookmarkedKeys: bookmarkedKeys,
                                  highlightedKey: widget.highlightedKey,
                                  onAyahLongPress: widget.onAyahLongPress,
                                  onGharibTap: widget.onGharibTap,
                                ),
                              ),
                            );
                          },
                        ),
                    ],

                    const SizedBox(height: 18),

                    // مفتاح ألوان التجويد التفاعلي (الضغط يفتح الشرح في كتاب التجويد الشامل)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: preset.surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: preset.borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.palette_outlined,
                                size: 16,
                                color: preset.accentColor,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'دليل ألوان التجويد (اضغط لأحكام وشرح كل لون)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: preset.textColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  minimumSize: const Size(0, 28),
                                ),
                                onPressed: () => context.push('/tajweed-book'),
                                child: Text(
                                  'كتاب التجويد',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: preset.accentColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final cat in TajweedColorCategory.values)
                                InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () => context.push(
                                    '/tajweed-book?chapter=${cat.chapterId}',
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cat
                                          .colorFor(isDark: isDark)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: cat
                                            .colorFor(isDark: isDark)
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 9,
                                          height: 9,
                                          decoration: BoxDecoration(
                                            color: cat.colorFor(isDark: isDark),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          cat.shortLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: preset.textColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String? _lookupMarkup(int surahNum, int ayahNum) {
    final matrix = widget.tajweedMatrix;
    if (matrix == null) return null;
    final sIdx = surahNum - 1;
    final aIdx = ayahNum - 1;
    if (sIdx < 0 || sIdx >= matrix.length) return null;
    final row = matrix[sIdx];
    if (aIdx < 0 || aIdx >= row.length) return null;
    return row[aIdx];
  }

  /// تعبئة كلمات الصفحة في أسطر متوازنة العرض بحيث لا يلتف أي سطر ولا يضيق
  List<List<_TajweedToken>> _packIntoVisualLines(
    List<_TajweedToken> tokens, {
    required double maxWidth,
    required double fontSize,
  }) {
    final style = TextStyle(
      fontFamily: 'KfgqpcHafs',
      fontSize: fontSize,
      height: 1.0,
    );
    final spaceTp = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();
    final spaceW = spaceTp.width + 2.0;

    final lines = <List<_TajweedToken>>[];
    var current = <_TajweedToken>[];
    double currentW = 0.0;

    for (final token in tokens) {
      final tp = TextPainter(
        text: TextSpan(text: token.plainText, style: style),
        textDirection: TextDirection.rtl,
        maxLines: 1,
      )..layout();
      final w = tp.width;
      final needed = current.isEmpty ? w : (currentW + spaceW + w);

      if (current.isNotEmpty && needed > maxWidth) {
        lines.add(current);
        current = [token];
        currentW = w;
      } else {
        current.add(token);
        currentW = needed;
      }
    }
    if (current.isNotEmpty) {
      lines.add(current);
    }
    return lines;
  }
}

class _LinedTajweedTextRow extends StatefulWidget {
  const _LinedTajweedTextRow({
    required this.tokens,
    required this.fontSize,
    required this.isDark,
    required this.preset,
    required this.bookmarkedKeys,
    required this.highlightedKey,
    required this.onAyahLongPress,
    this.onGharibTap,
  });

  final List<_TajweedToken> tokens;
  final double fontSize;
  final bool isDark;
  final MushafThemePreset preset;
  final Set<String> bookmarkedKeys;
  final String? highlightedKey;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final void Function(QuranAyah ayah, GharibEntry entry, Offset? globalPos)?
      onGharibTap;

  @override
  State<_LinedTajweedTextRow> createState() => _LinedTajweedTextRowState();
}

class _LinedTajweedTextRowState extends State<_LinedTajweedTextRow> {
  final Map<String, LongPressGestureRecognizer> _recognizers = {};
  final Map<int, TapGestureRecognizer> _gharibRecognizers = {};

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  @override
  void didUpdateWidget(covariant _LinedTajweedTextRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tokens != widget.tokens ||
        oldWidget.onAyahLongPress != widget.onAyahLongPress ||
        oldWidget.onGharibTap != widget.onGharibTap) {
      _rebuild();
    }
  }

  void _rebuild() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    for (final r in _gharibRecognizers.values) {
      r.dispose();
    }
    _gharibRecognizers.clear();

    for (int i = 0; i < widget.tokens.length; i++) {
      final tk = widget.tokens[i];
      _recognizers.putIfAbsent(tk.ayah.key, () {
        return LongPressGestureRecognizer()
          ..onLongPress = () => widget.onAyahLongPress(tk.ayah);
      });
      final entry = tk.gharibEntry;
      if (entry != null && widget.onGharibTap != null) {
        Offset? lastTapPos;
        _gharibRecognizers[i] = TapGestureRecognizer()
          ..onTapDown = (d) {
            lastTapPos = d.globalPosition;
          }
          ..onTap = () => widget.onGharibTap?.call(tk.ayah, entry, lastTapPos);
      }
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    for (final r in _gharibRecognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    for (int i = 0; i < widget.tokens.length; i++) {
      final tk = widget.tokens[i];
      final key = tk.ayah.key;
      final isHighlighted = widget.highlightedKey == key;
      final isBookmarked = widget.bookmarkedKeys.contains(key);
      final recognizer = _recognizers[key];
      final gharibRecognizer = _gharibRecognizers[i];
      final isGharib = tk.gharibEntry != null && gharibRecognizer != null;
      final Color? bg = isHighlighted
          ? widget.preset.accentColor.withValues(alpha: 0.28)
          : (isBookmarked ? AppColors.gold.withValues(alpha: 0.16) : null);

      if (i > 0) {
        final sameAyah = widget.tokens[i - 1].ayah.key == key;
        spans.add(
          TextSpan(
            text: ' ',
            recognizer: sameAyah ? recognizer : null,
            style: TextStyle(backgroundColor: sameAyah ? bg : null),
          ),
        );
      }

      if (tk.isEndMarker) {
        spans.add(
          TextSpan(
            text: tk.plainText,
            recognizer: recognizer,
            style: TextStyle(
              color: isBookmarked
                  ? AppColors.gold
                  : (widget.isDark
                      ? Colors.white.withValues(alpha: 0.92)
                      : widget.preset.accentColor),
              backgroundColor: bg,
            ),
          ),
        );
      } else {
        for (final seg in tk.segments) {
          spans.add(
            TextSpan(
              text: seg.text,
              recognizer: isGharib ? gharibRecognizer : recognizer,
              style: TextStyle(
                color: seg.category == null
                    ? widget.preset.textColor
                    : seg.category!.colorFor(isDark: widget.isDark),
                backgroundColor: bg,
                decoration: isGharib ? TextDecoration.underline : null,
                decorationStyle: isGharib ? TextDecorationStyle.dotted : null,
                decorationColor: isGharib
                    ? AppColors.gold.withValues(alpha: 0.85)
                    : null,
                decorationThickness: isGharib ? 1.5 : null,
              ),
            ),
          );
        }
      }
    }

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: RichText(
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'KfgqpcHafs',
              fontSize: widget.fontSize,
              height: 1.55,
              color: widget.preset.textColor,
            ),
            children: spans,
          ),
        ),
      ),
    );
  }
}

class _TajweedToken {
  const _TajweedToken({
    required this.ayah,
    required this.segments,
    required this.isEndMarker,
    this.gharibEntry,
  });

  final QuranAyah ayah;
  final List<TajweedSegment> segments;
  final bool isEndMarker;
  final GharibEntry? gharibEntry;

  String get plainText => segments.map((s) => s.text).join();
}

class _LinedBlock {
  const _LinedBlock._({
    this.surah,
    this.isBasmalah = false,
    this.tokens,
  });

  const _LinedBlock.surahHeader(QuranSurah s) : this._(surah: s);
  const _LinedBlock.basmalah() : this._(isBasmalah: true);
  const _LinedBlock.textLine(List<_TajweedToken> t) : this._(tokens: t);

  final QuranSurah? surah;
  final bool isBasmalah;
  final List<_TajweedToken>? tokens;
}
