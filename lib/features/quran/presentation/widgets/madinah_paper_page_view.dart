import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/tajweed_parser.dart';

/// عارض الصفحة الورقية المطابق لمصحف المدينة النبوية:
/// - 15 سطراً دقيقاً لكل صفحة (و8 أسطر مؤطّرة للصفحتين 1 و2)
/// - خط مجمع الملك فهد الرسمي (KfgqpcHafs / uthmanic_hafs_v22.ttf)
/// - دعم اختياري لتلوين أحكام التجويد مباشرة على الحروف
/// - تكبير باللمس بإصبعين (Pinch-to-Zoom حتى 3×) في الوضع العمودي مع زر إعادة فوري (1×)
/// - عرض أفقي عريض ومكبّر بسلاسة عند تدوير الشاشة
/// - ضغط مطوّل على أي آية يفتح التفسير والحفظ والمشاركة وتشغيل التلاوة فوراً
class MadinahPaperPageView extends StatefulWidget {
  const MadinahPaperPageView({
    super.key,
    required this.dataset,
    required this.layout,
    required this.scrollController,
    required this.themePreset,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onAyahTap,
    required this.onZoomChanged,
    this.tajweedMatrix,
    this.useLongPressForAyah = true,
    this.onCanvasTap,
  });

  final QuranDataset dataset;
  final MushafPageLayout layout;
  final ScrollController scrollController;
  final MushafThemePreset themePreset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final ValueChanged<QuranAyah> onAyahTap;
  final ValueChanged<bool> onZoomChanged;

  /// مصفوفة أحكام التجويد (عند تمريرها تُلوّن حروف التجويد داخل الأسطر الـ 15)
  final List<List<String>>? tajweedMatrix;

  /// استخدام الضغط المطوّل لفتح خيارات الآية وترك اللمسة الواحدة للقائمة السفلية والتمرير
  final bool useLongPressForAyah;

  /// لمسة واحدة على الصفحة الورقية لفتح/إغلاق القائمة السفلية أو إيقاف التمرير التلقائي
  final VoidCallback? onCanvasTap;

  @override
  State<MadinahPaperPageView> createState() => _MadinahPaperPageViewState();
}

class _MadinahPaperPageViewState extends State<MadinahPaperPageView> {
  final TransformationController _transformController =
      TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_onTransformChanged);
  }

  @override
  void didUpdateWidget(covariant MadinahPaperPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.pageNumber != widget.layout.pageNumber && _isZoomed) {
      _resetZoom();
    }
  }

  void _onTransformChanged() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    final zoomedNow = scale > 1.02;
    if (zoomedNow != _isZoomed) {
      setState(() => _isZoomed = zoomedNow);
      widget.onZoomChanged(zoomedNow);
    }
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    if (_isZoomed) {
      setState(() => _isZoomed = false);
      widget.onZoomChanged(false);
    }
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformChanged);
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.themePreset;
    final bookmarkedKeys = widget.bookmarks.map((b) => b.key).toSet();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight;

        if (isLandscape) {
          final maxPageWidth = math.min(constraints.maxWidth - 36.0, 760.0);
          return SingleChildScrollView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 96),
            child: Center(
              child: SizedBox(
                width: maxPageWidth,
                child: RepaintBoundary(
                  child: _MadinahPageCanvas(
                    dataset: widget.dataset,
                    layout: widget.layout,
                    themePreset: preset,
                    bookmarkedKeys: bookmarkedKeys,
                    highlightedKey: widget.highlightedKey,
                    tajweedMatrix: widget.tajweedMatrix,
                    useLongPressForAyah: widget.useLongPressForAyah,
                    onAyahTap: widget.onAyahTap,
                    availableWidth: maxPageWidth,
                    availableHeight: null,
                  ),
                ),
              ),
            ),
          );
        }

        final pageMaxWidth = math.min(constraints.maxWidth, 560.0);
        final horizontalPad = constraints.maxWidth > 420 ? 18.0 : 12.0;
        final innerWidth = math.max(240.0, pageMaxWidth - horizontalPad * 2);
        final bottomInset = MediaQuery.paddingOf(context).bottom;
        final innerHeight = math.max(
          320.0,
          constraints.maxHeight - bottomInset - 8.0,
        );

        return Stack(
          children: [
            InteractiveViewer(
              transformationController: _transformController,
              minScale: 1.0,
              maxScale: 3.0,
              panEnabled: _isZoomed,
              scaleEnabled: true,
              boundaryMargin: EdgeInsets.zero,
              clipBehavior: Clip.hardEdge,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: widget.onCanvasTap,
                child: Container(
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  color: preset.backgroundColor,
                  alignment: Alignment.topCenter,
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    4,
                    horizontalPad,
                    bottomInset + 4,
                  ),
                  child: SizedBox(
                    width: innerWidth,
                    height: innerHeight,
                    child: RepaintBoundary(
                      child: _MadinahPageCanvas(
                        dataset: widget.dataset,
                        layout: widget.layout,
                        themePreset: preset,
                        bookmarkedKeys: bookmarkedKeys,
                        highlightedKey: widget.highlightedKey,
                        tajweedMatrix: widget.tajweedMatrix,
                        useLongPressForAyah: widget.useLongPressForAyah,
                        onAyahTap: widget.onAyahTap,
                        availableWidth: innerWidth,
                        availableHeight: innerHeight,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            if (_isZoomed)
              PositionedDirectional(
                bottom: bottomInset + 14,
                start: 14,
                child: Material(
                  elevation: 4,
                  color: preset.surfaceColor.withValues(alpha: 0.94),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: preset.accentColor.withValues(alpha: 0.55),
                    ),
                  ),
                  child: InkWell(
                    onTap: _resetZoom,
                    customBorder: const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_out_map_rounded,
                            size: 16,
                            color: preset.accentColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'إعادة الحجم ١×',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: preset.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// جسم صفحة مصحف المدينة (الترويسة العلوية + الأسطر الـ 15 + تذييل رقم الصفحة)
class _MadinahPageCanvas extends StatelessWidget {
  const _MadinahPageCanvas({
    required this.dataset,
    required this.layout,
    required this.themePreset,
    required this.bookmarkedKeys,
    required this.highlightedKey,
    required this.tajweedMatrix,
    required this.useLongPressForAyah,
    required this.onAyahTap,
    required this.availableWidth,
    required this.availableHeight,
  });

  final QuranDataset dataset;
  final MushafPageLayout layout;
  final MushafThemePreset themePreset;
  final Set<String> bookmarkedKeys;
  final String? highlightedKey;
  final List<List<String>>? tajweedMatrix;
  final bool useLongPressForAyah;
  final ValueChanged<QuranAyah> onAyahTap;
  final double availableWidth;
  final double? availableHeight;

  static const double _kRefFontSize = 24.0;

  Map<int, List<List<TajweedSegment>?>> _resolveRunTajweed() {
    final matrix = tajweedMatrix;
    if (matrix == null) return const {};

    // بناء خريطة كلمات التجويد لكل آية موجودة في هذه الصفحة + حساب الكلمات السابقة في الصفحة السابقة إن كانت الآية مقسومة بين صفحتين
    final ayahTajweedWords = <String, List<List<TajweedSegment>>>{};
    final ayahWordCursors = <String, int>{};

    // فحص ما إذا كانت أول آية في الصفحة بدأت في الصفحة السابقة لحساب عدد كلماتها السابقة بدقة
    if (layout.pageNumber > 1) {
      final firstTextRun = layout.lines
          .where((l) => l.type == MushafLineType.text)
          .expand((l) => l.runs)
          .cast<MushafLineRun?>()
          .firstWhere((r) => r != null && !r.isEndMarker, orElse: () => null);
      if (firstTextRun != null) {
        final prevLayout = dataset.layoutForPage(layout.pageNumber - 1);
        if (prevLayout != null) {
          int prevWords = 0;
          for (final l in prevLayout.lines) {
            if (l.type != MushafLineType.text) continue;
            for (final r in l.runs) {
              if (!r.isEndMarker && r.ayahKey == firstTextRun.ayahKey) {
                prevWords += _countNonEmptyWords(r.text);
              }
            }
          }
          if (prevWords > 0) {
            ayahWordCursors[firstTextRun.ayahKey] = prevWords;
          }
        }
      }
    }

    final result = <int, List<List<TajweedSegment>?>>{};
    for (int i = 0; i < layout.lines.length; i++) {
      final line = layout.lines[i];
      if (line.type != MushafLineType.text) continue;

      final lineRunsSegments = <List<TajweedSegment>?>[];
      for (final run in line.runs) {
        if (run.isEndMarker) {
          lineRunsSegments.add(null);
          continue;
        }
        final key = run.ayahKey;
        final words = ayahTajweedWords.putIfAbsent(key, () {
          final sIdx = run.surahNumber - 1;
          final aIdx = run.ayahNumber - 1;
          if (sIdx < 0 || sIdx >= matrix.length) return const [];
          final row = matrix[sIdx];
          if (aIdx < 0 || aIdx >= row.length) return const [];
          return TajweedParser.parseWords(row[aIdx]);
        });

        final runWords = run.text
            .split(' ')
            .where((w) => w.isNotEmpty)
            .toList(growable: false);
        // تجاهل رمز بداية الحزب ۞ في حساب مؤشر الكلمات إن وجد في أول السطر
        final hasRubPrefix = runWords.isNotEmpty && runWords.first == '۞';
        final wordCount = hasRubPrefix ? runWords.length - 1 : runWords.length;
        final cursor = ayahWordCursors[key] ?? 0;

        if (words.isNotEmpty && cursor + wordCount <= words.length) {
          final segs = <TajweedSegment>[];
          if (hasRubPrefix) {
            segs.add(const TajweedSegment(text: '۞ '));
          }
          for (int w = 0; w < wordCount; w++) {
            if (w > 0) segs.add(const TajweedSegment(text: ' '));
            segs.addAll(words[cursor + w]);
          }
          ayahWordCursors[key] = cursor + wordCount;
          lineRunsSegments.add(segs);
        } else {
          ayahWordCursors[key] = cursor + wordCount;
          lineRunsSegments.add(null);
        }
      }
      result[i] = lineRunsSegments;
    }
    return result;
  }

  static int _countNonEmptyWords(String text) {
    return text
        .split(' ')
        .where((w) => w.isNotEmpty && w != '۞')
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final surah = dataset.surahByNumber(layout.primarySurahNumber);
    final juzHizbText = formatMadinahJuzHizb(
      layout.juzNumber,
      layout.rubElHizb,
      useArabicDigits: true,
    );
    final pageNumText = ArabicFormatters.formatInt(
      layout.pageNumber,
      useArabicDigits: true,
    );

    final isOpening = layout.isOrnamentalOpening;
    final frameHorizontalInset = isOpening ? 24.0 : 0.0;
    final textWidth = math.max(180.0, availableWidth - frameHorizontalInset * 2);
    final runTajweedMap = _resolveRunTajweed();

    const refStyle = TextStyle(
      fontFamily: 'KfgqpcHafs',
      fontSize: _kRefFontSize,
      height: 1.0,
    );

    final linePlainTexts = <int, String>{};
    final lineRefWidths = <int, double>{};
    for (int i = 0; i < layout.lines.length; i++) {
      final line = layout.lines[i];
      if (line.type != MushafLineType.text || line.runs.isEmpty) continue;
      final plain = _joinLinePlainText(line.runs, runTajweedMap[i]);
      linePlainTexts[i] = plain;
      final tp = TextPainter(
        text: TextSpan(text: plain, style: refStyle),
        textDirection: TextDirection.rtl,
        maxLines: 1,
      )..layout();
      lineRefWidths[i] = tp.width;
    }

    final double targetFontSize;
    final double lineSlotHeight;
    final lineCount = layout.lines.length;

    final sortedWidths = lineRefWidths.values.toList()..sort();
    final double representativeWidth;
    if (sortedWidths.isEmpty) {
      representativeWidth = textWidth;
    } else if (isOpening) {
      representativeWidth = sortedWidths.last * 1.06;
    } else {
      final pIdx = ((sortedWidths.length - 1) * 0.78).round();
      representativeWidth = math.max(sortedWidths[pIdx], sortedWidths.last * 0.91);
    }

    final widthDrivenFont = _kRefFontSize * (textWidth / representativeWidth);

    if (availableHeight == null) {
      targetFontSize = widthDrivenFont.clamp(22.0, 42.0);
      lineSlotHeight = targetFontSize * 1.92;
    } else {
      const headerHeight = 26.0;
      const footerHeight = 30.0;
      final openingExtraPad = isOpening ? 42.0 : 8.0;
      final linesAreaHeight = math.max(
        220.0,
        availableHeight! - headerHeight - footerHeight - openingExtraPad,
      );
      final rawSlotHeight = linesAreaHeight / math.max(1, lineCount);
      final maxFontByHeight = isOpening
          ? rawSlotHeight * 0.50
          : rawSlotHeight * 0.565;
      targetFontSize = math.min(widthDrivenFont, maxFontByHeight).clamp(
        14.0,
        isOpening ? 30.0 : 27.5,
      );
      lineSlotHeight = isOpening
          ? math.min(rawSlotHeight, targetFontSize * 2.05)
          : rawSlotHeight;
    }

    final actualMeasureStyle = TextStyle(
      fontFamily: 'KfgqpcHafs',
      fontSize: targetFontSize,
      height: 1.0,
    );

    final linesWidget = Column(
      mainAxisSize: availableHeight == null ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: isOpening
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: [
        for (int i = 0; i < layout.lines.length; i++)
          _buildLineSlot(
            index: i,
            line: layout.lines[i],
            nextLine: i + 1 < layout.lines.length ? layout.lines[i + 1] : null,
            slotHeight: lineSlotHeight,
            textWidth: textWidth,
            fontSize: targetFontSize,
            plainText: linePlainTexts[i],
            runTajweed: runTajweedMap[i],
            measureStyle: actualMeasureStyle,
            isOpening: isOpening,
          ),
      ],
    );

    return Column(
      mainAxisSize: availableHeight == null ? MainAxisSize.min : MainAxisSize.max,
      children: [
        SizedBox(
          height: 26,
          child: Row(
            children: [
              Text(
                surah.shortNameAr,
                style: TextStyle(
                  fontFamily: 'KfgqpcHafs',
                  fontSize: 15,
                  height: 1.3,
                  color: themePreset.mutedTextColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  juzHizbText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: themePreset.mutedTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),

        if (availableHeight == null)
          isOpening
              ? _OpeningPageOrnamentFrame(
                  preset: themePreset,
                  child: linesWidget,
                )
              : linesWidget
        else
          Expanded(
            child: isOpening
                ? Center(
                    child: _OpeningPageOrnamentFrame(
                      preset: themePreset,
                      child: linesWidget,
                    ),
                  )
                : linesWidget,
          ),

        const SizedBox(height: 4),

        SizedBox(
          height: 26,
          child: Center(
            child: _MadinahPageNumberBadge(
              pageText: pageNumText,
              preset: themePreset,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLineSlot({
    required int index,
    required MushafPageLine line,
    required MushafPageLine? nextLine,
    required double slotHeight,
    required double textWidth,
    required double fontSize,
    required String? plainText,
    required List<List<TajweedSegment>?>? runTajweed,
    required TextStyle measureStyle,
    required bool isOpening,
  }) {
    if (line.type == MushafLineType.surahHeader) {
      final headerSurah = dataset.surahByNumber(
        line.surahNumber ?? layout.primarySurahNumber,
      );
      return SizedBox(
        width: textWidth,
        height: slotHeight,
        child: _MadinahSurahHeaderLine(
          surah: headerSurah,
          preset: themePreset,
          slotHeight: slotHeight,
        ),
      );
    }

    if (line.type == MushafLineType.basmalah) {
      return SizedBox(
        width: textWidth,
        height: slotHeight,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              QuranDataset.bismillahUthmani,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'KfgqpcHafs',
                fontSize: fontSize * 0.96,
                height: 1.25,
                color: themePreset.textColor,
              ),
            ),
          ),
        ),
      );
    }

    final plain = plainText ?? _joinLinePlainText(line.runs, runTajweed);
    final tp = TextPainter(
      text: TextSpan(text: plain, style: measureStyle),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();
    final naturalWidth = tp.width;
    final spaceCount = _countSpaces(plain);

    final isBeforeSurahHeader =
        nextLine != null && nextLine.type == MushafLineType.surahHeader;
    final isLastLineOnLastPage =
        layout.pageNumber == QuranDataset.totalPages &&
        index == layout.lines.length - 1;

    final bool shouldCenter = isOpening ||
        spaceCount == 0 ||
        naturalWidth < textWidth * 0.66 ||
        ((isBeforeSurahHeader || isLastLineOnLastPage) &&
            naturalWidth < textWidth * 0.86);

    double computedWordSpacing = 0.0;
    if (!shouldCenter && naturalWidth < textWidth && spaceCount > 0) {
      final rawExtra = (textWidth - naturalWidth) / spaceCount;
      computedWordSpacing = rawExtra.clamp(0.0, fontSize * 0.65);
    }

    return SizedBox(
      width: textWidth,
      height: slotHeight,
      child: _MadinahInteractiveTextLine(
        dataset: dataset,
        runs: line.runs,
        runTajweed: runTajweed,
        themePreset: themePreset,
        bookmarkedKeys: bookmarkedKeys,
        highlightedKey: highlightedKey,
        fontSize: fontSize,
        wordSpacing: computedWordSpacing,
        centerLine: shouldCenter,
        scaleDownIfOverflow: naturalWidth > textWidth * 0.995,
        useLongPressForAyah: useLongPressForAyah,
        onAyahTap: onAyahTap,
      ),
    );
  }

  static String _joinLinePlainText(
    List<MushafLineRun> runs,
    List<List<TajweedSegment>?>? runTajweed,
  ) {
    final buffer = StringBuffer();
    for (int i = 0; i < runs.length; i++) {
      if (i > 0) buffer.write(' ');
      final segs =
          runTajweed != null && i < runTajweed.length ? runTajweed[i] : null;
      if (segs != null) {
        for (final s in segs) {
          buffer.write(s.text);
        }
      } else {
        buffer.write(runs[i].text);
      }
    }
    return buffer.toString();
  }

  static int _countSpaces(String text) {
    int count = 0;
    for (int i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 0x20) count++;
    }
    return count;
  }
}

/// سطر واحد تفاعلي من أسطر المصحف: يدعم تلوين التجويد والضغط المطوّل لفتح التفسير والصوت
class _MadinahInteractiveTextLine extends StatefulWidget {
  const _MadinahInteractiveTextLine({
    required this.dataset,
    required this.runs,
    required this.runTajweed,
    required this.themePreset,
    required this.bookmarkedKeys,
    required this.highlightedKey,
    required this.fontSize,
    required this.wordSpacing,
    required this.centerLine,
    required this.scaleDownIfOverflow,
    required this.useLongPressForAyah,
    required this.onAyahTap,
  });

  final QuranDataset dataset;
  final List<MushafLineRun> runs;
  final List<List<TajweedSegment>?>? runTajweed;
  final MushafThemePreset themePreset;
  final Set<String> bookmarkedKeys;
  final String? highlightedKey;
  final double fontSize;
  final double wordSpacing;
  final bool centerLine;
  final bool scaleDownIfOverflow;
  final bool useLongPressForAyah;
  final ValueChanged<QuranAyah> onAyahTap;

  @override
  State<_MadinahInteractiveTextLine> createState() =>
      _MadinahInteractiveTextLineState();
}

class _MadinahInteractiveTextLineState
    extends State<_MadinahInteractiveTextLine> {
  final Map<String, GestureRecognizer> _recognizers = {};

  @override
  void initState() {
    super.initState();
    _syncRecognizers();
  }

  @override
  void didUpdateWidget(covariant _MadinahInteractiveTextLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.runs != widget.runs ||
        oldWidget.onAyahTap != widget.onAyahTap ||
        oldWidget.useLongPressForAyah != widget.useLongPressForAyah) {
      _syncRecognizers();
    }
  }

  void _syncRecognizers() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    for (final run in widget.runs) {
      _recognizers.putIfAbsent(run.ayahKey, () {
        void trigger() {
          final ayah = widget.dataset.ayahByKey(
            run.surahNumber,
            run.ayahNumber,
          );
          if (ayah != null) {
            widget.onAyahTap(ayah);
          }
        }

        if (widget.useLongPressForAyah) {
          return LongPressGestureRecognizer()..onLongPress = trigger;
        }
        return TapGestureRecognizer()..onTap = trigger;
      });
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.themePreset;
    final isDark = preset == MushafThemePreset.dark;
    final spans = <InlineSpan>[];

    for (int i = 0; i < widget.runs.length; i++) {
      final run = widget.runs[i];
      final key = run.ayahKey;
      final isHighlighted = widget.highlightedKey == key;
      final isBookmarked = widget.bookmarkedKeys.contains(key);
      final recognizer = _recognizers[key];

      final Color? highlightBg = isHighlighted
          ? preset.accentColor.withValues(alpha: 0.24)
          : (isBookmarked ? AppColors.gold.withValues(alpha: 0.16) : null);

      if (i > 0) {
        final prevKey = widget.runs[i - 1].ayahKey;
        final sameAyahGap = prevKey == key;
        spans.add(
          TextSpan(
            text: ' ',
            recognizer: sameAyahGap ? recognizer : null,
            style: TextStyle(
              backgroundColor: sameAyahGap ? highlightBg : null,
            ),
          ),
        );
      }

      final segs = widget.runTajweed != null && i < widget.runTajweed!.length
          ? widget.runTajweed![i]
          : null;

      if (!run.isEndMarker && segs != null) {
        for (final s in segs) {
          spans.add(
            TextSpan(
              text: s.text,
              recognizer: recognizer,
              style: TextStyle(
                color: s.category == null
                    ? preset.textColor
                    : s.category!.colorFor(isDark: isDark),
                backgroundColor: highlightBg,
              ),
            ),
          );
        }
      } else {
        spans.add(
          TextSpan(
            text: run.text,
            recognizer: recognizer,
            style: TextStyle(
              color: run.isEndMarker
                  ? (isBookmarked ? AppColors.gold : preset.accentColor)
                  : preset.textColor,
              backgroundColor: highlightBg,
            ),
          ),
        );
      }
    }

    final richText = RichText(
      textDirection: TextDirection.rtl,
      textAlign: widget.centerLine ? TextAlign.center : TextAlign.start,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'KfgqpcHafs',
          fontSize: widget.fontSize,
          wordSpacing: widget.wordSpacing,
          height: 1.32,
          color: preset.textColor,
        ),
        children: spans,
      ),
    );

    if (widget.scaleDownIfOverflow) {
      return Align(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: richText,
        ),
      );
    }

    return Align(
      alignment: widget.centerLine
          ? Alignment.center
          : AlignmentDirectional.centerStart,
      child: richText,
    );
  }
}

/// شريط عنوان السورة المدمج في خانة سطر واحد مطابق لتخطيط مصحف المدينة
class _MadinahSurahHeaderLine extends StatelessWidget {
  const _MadinahSurahHeaderLine({
    required this.surah,
    required this.preset,
    required this.slotHeight,
  });

  final QuranSurah surah;
  final MushafThemePreset preset;
  final double slotHeight;

  @override
  Widget build(BuildContext context) {
    final borderAccent = preset == MushafThemePreset.dark
        ? preset.accentColor.withValues(alpha: 0.52)
        : AppColors.gold.withValues(alpha: 0.72);
    final innerHeight = math.max(24.0, slotHeight - 4.0);

    return Center(
      child: Container(
        width: double.infinity,
        height: innerHeight,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: preset.surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderAccent, width: 1.15),
        ),
        child: Row(
          children: [
            _HeaderRosetteDot(color: borderAccent),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    surah.nameAr,
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'KfgqpcHafs',
                      fontSize: (innerHeight * 0.56).clamp(15.0, 24.0),
                      height: 1.35,
                      color: preset.textColor,
                    ),
                  ),
                ),
              ),
            ),
            _HeaderRosetteDot(color: borderAccent),
          ],
        ),
      ),
    );
  }
}

class _HeaderRosetteDot extends StatelessWidget {
  const _HeaderRosetteDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 1.2,
          color: color.withValues(alpha: 0.65),
        ),
        const SizedBox(width: 5),
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 1.1),
              color: color.withValues(alpha: 0.28),
            ),
          ),
        ),
      ],
    );
  }
}

/// إطار زخرفي أنيق للصفحتين الأولى والثانية (الفاتحة وأول البقرة)
class _OpeningPageOrnamentFrame extends StatelessWidget {
  const _OpeningPageOrnamentFrame({
    required this.preset,
    required this.child,
  });

  final MushafThemePreset preset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final frameColor = preset == MushafThemePreset.dark
        ? preset.accentColor.withValues(alpha: 0.45)
        : AppColors.gold.withValues(alpha: 0.7);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: frameColor, width: 1.5),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: preset.surfaceColor.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: frameColor.withValues(alpha: 0.55),
            width: 0.9,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// تذييل رقم الصفحة الزخرفي الهادئ في أسفل صفحة المصحف الورقي
class _MadinahPageNumberBadge extends StatelessWidget {
  const _MadinahPageNumberBadge({
    required this.pageText,
    required this.preset,
  });

  final String pageText;
  final MushafThemePreset preset;

  @override
  Widget build(BuildContext context) {
    final accent = preset.accentColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 1.0,
          color: accent.withValues(alpha: 0.38),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          decoration: BoxDecoration(
            color: preset.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accent.withValues(alpha: 0.42),
              width: 1.0,
            ),
          ),
          child: Text(
            pageText,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: preset.textColor,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 24,
          height: 1.0,
          color: accent.withValues(alpha: 0.38),
        ),
      ],
    );
  }
}
