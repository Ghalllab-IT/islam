import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/madinah_1405_models.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/madinah_mushaf_provider.dart';

/// عرض التمرير العمودي المتواصل لصفحات مصحف المدينة النبوية الـ 604
/// يُفعّل تلقائياً عند الضغط على «تمرير تلقائي» داخل مصحف المدينة لضمان انسيابية 120Hz بلا توقف
class Madinah1405ContinuousView extends ConsumerStatefulWidget {
  const Madinah1405ContinuousView({
    super.key,
    required this.dataset,
    required this.scrollController,
    required this.initialPage,
    required this.themePreset,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onCanvasTap,
    required this.onAyahLongPress,
    required this.onVisiblePageChanged,
  });

  final QuranDataset dataset;
  final ScrollController scrollController;
  final int initialPage;
  final MushafThemePreset themePreset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final VoidCallback onCanvasTap;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final ValueChanged<int> onVisiblePageChanged;

  /// حساب الارتفاع الثابت لكل صفحة في القائمة المتواصلة لتمكين القفز الفوري بدقة O(1)
  static double itemExtentForWidth(double viewportWidth) {
    final pageWidth = (viewportWidth - 12).clamp(240.0, 900.0);
    final pageHeight = pageWidth / MadinahPolygonIndex.defaultAspectRatio;
    return pageHeight + 56.0; // الهيدر + الفوتر + الفاصل اللطيف
  }

  @override
  ConsumerState<Madinah1405ContinuousView> createState() =>
      _Madinah1405ContinuousViewState();
}

class _Madinah1405ContinuousViewState
    extends ConsumerState<Madinah1405ContinuousView> {
  bool _didInitialJump = false;
  int _lastReportedPage = -1;
  double _currentItemExtent = 600;

  @override
  void initState() {
    super.initState();
    _lastReportedPage = widget.initialPage;
    widget.scrollController.addListener(_handleScrollPosition);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_handleScrollPosition);
    super.dispose();
  }

  void _handleScrollPosition() {
    if (!widget.scrollController.hasClients || _currentItemExtent <= 0) return;
    final offset = widget.scrollController.offset;
    final idx = ((offset + _currentItemExtent * 0.35) / _currentItemExtent)
        .floor()
        .clamp(0, QuranDataset.totalPages - 1);
    final page = idx + 1;
    if (page != _lastReportedPage) {
      _lastReportedPage = page;
      widget.onVisiblePageChanged(page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final polygonIndex = ref.watch(madinahPolygonIndexProvider).asData?.value;

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemExtent =
            Madinah1405ContinuousView.itemExtentForWidth(constraints.maxWidth);
        _currentItemExtent = itemExtent;

        if (!_didInitialJump) {
          _didInitialJump = true;
          final targetOffset =
              ((widget.initialPage - 1).clamp(0, QuranDataset.totalPages - 1)) *
                  itemExtent;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !widget.scrollController.hasClients) return;
            final max = widget.scrollController.position.maxScrollExtent;
            widget.scrollController.jumpTo(targetOffset.clamp(0.0, max));
          });
        }

        return ListView.builder(
          controller: widget.scrollController,
          itemCount: QuranDataset.totalPages,
          itemExtent: itemExtent,
          cacheExtent: itemExtent * 1.5,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          itemBuilder: (context, index) {
            final page = index + 1;
            return _ContinuousMadinahPageTile(
              key: ValueKey('madinah_cont_$page'),
              dataset: widget.dataset,
              pageNumber: page,
              polygonIndex: polygonIndex,
              preset: widget.themePreset,
              useArabicDigits: widget.useArabicDigits,
              bookmarks: widget.bookmarks,
              highlightedKey: widget.highlightedKey,
              onCanvasTap: widget.onCanvasTap,
              onAyahLongPress: widget.onAyahLongPress,
            );
          },
        );
      },
    );
  }
}

class _ContinuousMadinahPageTile extends ConsumerStatefulWidget {
  const _ContinuousMadinahPageTile({
    super.key,
    required this.dataset,
    required this.pageNumber,
    required this.polygonIndex,
    required this.preset,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onCanvasTap,
    required this.onAyahLongPress,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final MadinahPolygonIndex? polygonIndex;
  final MushafThemePreset preset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final VoidCallback onCanvasTap;
  final ValueChanged<QuranAyah> onAyahLongPress;

  @override
  ConsumerState<_ContinuousMadinahPageTile> createState() =>
      _ContinuousMadinahPageTileState();
}

class _ContinuousMadinahPageTileState
    extends ConsumerState<_ContinuousMadinahPageTile> {
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final notifier = ref.read(madinahMushafProvider.notifier);
    final mem = notifier.cachedFileFor(widget.pageNumber);
    if (mem != null && mem.existsSync()) {
      _file = mem;
    }
    unawaited(
      notifier.ensurePageAndPrefetch(widget.pageNumber).then((f) {
        if (mounted && f != null && f.path != _file?.path) {
          setState(() => _file = f);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mushafState = ref.watch(madinahMushafProvider);
    if (_file == null && mushafState.cachedPages.contains(widget.pageNumber)) {
      final mem = ref
          .read(madinahMushafProvider.notifier)
          .cachedFileFor(widget.pageNumber);
      if (mem != null && mem.existsSync()) {
        _file = mem;
      }
    }

    final preset = widget.preset;
    final pageAyahs = widget.dataset.ayahsOnPage(widget.pageNumber);
    final first = pageAyahs.isNotEmpty ? pageAyahs.first : null;
    final surahName = first != null
        ? widget.dataset.surahByNumber(first.surahNumber).nameAr
        : '';
    final juzNum = first?.juz ?? 1;
    final pageStr = ArabicFormatters.formatInt(
      widget.pageNumber,
      useArabicDigits: widget.useArabicDigits,
    );
    final juzStr =
        'الجزء ${ArabicFormatters.formatInt(juzNum, useArabicDigits: widget.useArabicDigits)}';
    final highlightedPoly = widget.polygonIndex?.polygonForKey(
      widget.pageNumber,
      widget.highlightedKey,
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
          child: Row(
            children: [
              Text(
                surahName,
                style: TextStyle(
                  fontFamily: 'KfgqpcHafs',
                  fontSize: 13,
                  color: preset.mutedTextColor,
                ),
              ),
              const Spacer(),
              Text(
                '$juzStr • ص $pageStr',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: preset.mutedTextColor,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final pageSize = Size(constraints.maxWidth, constraints.maxHeight);
              final file = _file;
              if (file == null || !file.existsSync()) {
                // نص عثماني مدمج فوري عند عدم توفر الصورة أثناء التمرير بدون إنترنت
                final textBuffer = pageAyahs
                    .map((a) => '${a.uthmaniText} ﴿${a.ayahNumber}﴾')
                    .join(' ');
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onCanvasTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: pageSize.width - 20,
                        child: Text(
                          textBuffer,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.justify,
                          style: TextStyle(
                            fontFamily: 'KfgqpcHafs',
                            fontSize: 21,
                            height: 1.85,
                            color: preset.textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onCanvasTap,
                onLongPressStart: (details) {
                  final idx = widget.polygonIndex;
                  if (idx == null ||
                      pageSize.width <= 0 ||
                      pageSize.height <= 0) {
                    return;
                  }
                  final norm = Offset(
                    (details.localPosition.dx / pageSize.width).clamp(0.0, 1.0),
                    (details.localPosition.dy / pageSize.height).clamp(0.0, 1.0),
                  );
                  final hit = idx.hitTest(widget.pageNumber, norm);
                  if (hit == null) return;
                  final ayah = widget.dataset
                      .ayahByKey(hit.surahNumber, hit.ayahNumber);
                  if (ayah == null) return;
                  HapticFeedback.mediumImpact();
                  widget.onAyahLongPress(ayah);
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (highlightedPoly != null)
                      CustomPaint(
                        painter: _ContinuousHighlightPainter(
                          polygon: highlightedPoly,
                          preset: preset,
                        ),
                      ),
                    Image.file(
                      file,
                      fit: BoxFit.fill,
                      color: preset.textColor,
                      colorBlendMode: BlendMode.srcIn,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Divider(
          height: 16,
          indent: 36,
          endIndent: 36,
          color: preset.borderColor.withValues(alpha: 0.5),
        ),
      ],
    );
  }
}

class _ContinuousHighlightPainter extends CustomPainter {
  const _ContinuousHighlightPainter({
    required this.polygon,
    required this.preset,
  });

  final MadinahAyahPolygon polygon;
  final MushafThemePreset preset;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = preset == MushafThemePreset.dark;
    final path = MadinahPolygonIndex.buildScaledPath(polygon.subpaths, size);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = isDark
            ? AppColors.gold.withValues(alpha: 0.28)
            : AppColors.emerald.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _ContinuousHighlightPainter oldDelegate) {
    return oldDelegate.polygon.key != polygon.key ||
        oldDelegate.preset != preset;
  }
}
