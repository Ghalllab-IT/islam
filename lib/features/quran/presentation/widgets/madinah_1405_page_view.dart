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
import 'package:islam/features/quran/presentation/widgets/madinah_download_manager_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_paper_page_view.dart';

/// عارض صفحة مصحف المدينة النبوية الأصلي (طبعة مجمع الملك فهد 1405هـ — 604 صفحات × 15 سطراً)
/// - صفحة نظيفة بدون إطار جانبي لأقصى وضوح وحجم للخط العثماني
/// - تلوين الحبر الأصلي تلقائياً ليطابق الثيم (ورقي دافئ / نهاري أبيض / ليلي OLED)
/// - تظليل دقيق للآية المحددة أو المقروءة صوتياً عبر أسطر متعددة (Polygon Overlay)
/// - تكبير باللمس حتى 3× عمودياً + صفحة عريضة بتمرير عمودي سلس أفقياً
/// - تحوّل تلقائي سلس إلى النص المدمج مع شريط هادئ عند عدم توفر الإنترنت قبل التحميل
class Madinah1405PageView extends ConsumerStatefulWidget {
  const Madinah1405PageView({
    super.key,
    required this.dataset,
    required this.pageNumber,
    required this.scrollController,
    required this.themePreset,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onCanvasTap,
    required this.onAyahLongPress,
    required this.onZoomChanged,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final ScrollController scrollController;
  final MushafThemePreset themePreset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final VoidCallback onCanvasTap;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final ValueChanged<bool> onZoomChanged;

  @override
  ConsumerState<Madinah1405PageView> createState() =>
      _Madinah1405PageViewState();
}

class _Madinah1405PageViewState extends ConsumerState<Madinah1405PageView> {
  final TransformationController _txController = TransformationController();
  File? _pageFile;
  bool _isZoomed = false;
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    _txController.addListener(_onTransformChanged);
    _requestPage();
  }

  @override
  void didUpdateWidget(covariant Madinah1405PageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _resetZoom();
      _pageFile = null;
      _requestPage();
    }
  }

  @override
  void dispose() {
    _txController.removeListener(_onTransformChanged);
    _txController.dispose();
    super.dispose();
  }

  void _requestPage({bool forceRetry = false}) {
    final notifier = ref.read(madinahMushafProvider.notifier);
    final mem = notifier.cachedFileFor(widget.pageNumber);
    if (mem != null && mem.existsSync()) {
      _pageFile = mem;
    }
    unawaited(
      notifier
          .ensurePageAndPrefetch(widget.pageNumber, forceRetry: forceRetry)
          .then((file) {
        if (!mounted) return;
        if (file != null && file.path != _pageFile?.path) {
          setState(() => _pageFile = file);
        }
      }),
    );
  }

  void _onTransformChanged() {
    final scale = _txController.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.04;
    if (zoomed != _isZoomed) {
      setState(() => _isZoomed = zoomed);
      widget.onZoomChanged(zoomed);
    }
  }

  void _resetZoom() {
    _txController.value = Matrix4.identity();
    if (_isZoomed) {
      _isZoomed = false;
      widget.onZoomChanged(false);
    }
  }

  void _handleDoubleTap() {
    if (_isZoomed) {
      _resetZoom();
      return;
    }
    final pos = _doubleTapDetails?.localPosition;
    const double targetScale = 2.1;
    if (pos != null) {
      _txController.value = Matrix4.identity()
        ..translateByDouble(-pos.dx * (targetScale - 1), -pos.dy * (targetScale - 1), 0, 1)
        ..scaleByDouble(targetScale, targetScale, 1, 1);
    } else {
      _txController.value = Matrix4.identity()
        ..scaleByDouble(targetScale, targetScale, 1, 1);
    }
  }

  void _handleLongPressOnPage(
    Offset localPosition,
    Size pageSize,
    MadinahPolygonIndex? polygonIndex,
  ) {
    if (polygonIndex == null ||
        pageSize.width <= 0 ||
        pageSize.height <= 0) {
      return;
    }
    final norm = Offset(
      (localPosition.dx / pageSize.width).clamp(0.0, 1.0),
      (localPosition.dy / pageSize.height).clamp(0.0, 1.0),
    );
    final hit = polygonIndex.hitTest(widget.pageNumber, norm);
    if (hit == null) return;
    final ayah = widget.dataset.ayahByKey(hit.surahNumber, hit.ayahNumber);
    if (ayah == null) return;
    HapticFeedback.mediumImpact();
    widget.onAyahLongPress(ayah);
  }

  @override
  Widget build(BuildContext context) {
    final mushafState = ref.watch(madinahMushafProvider);
    final polygonIndex = ref.watch(madinahPolygonIndexProvider).asData?.value;
    final preset = widget.themePreset;

    // إعادة فحص الملف إذا اكتمل تحميله في الخلفية (مثلاً عبر مدير التحميل الكامل)
    if (_pageFile == null && mushafState.cachedPages.contains(widget.pageNumber)) {
      final mem =
          ref.read(madinahMushafProvider.notifier).cachedFileFor(widget.pageNumber);
      if (mem != null && mem.existsSync()) {
        _pageFile = mem;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _requestPage();
        });
      }
    }

    final file = _pageFile;
    final isLoading = mushafState.loadingPages.contains(widget.pageNumber);
    final isFailed = mushafState.failedPages.contains(widget.pageNumber);

    // عند عدم توفر الصورة بعد (أول تشغيل بدون إنترنت أو أثناء التحميل الخفيف):
    // عرض المصحف النصّي المدمج فوراً بدون شاشة فارغة + شريط هادئ أعلى الصفحة
    if (file == null || !file.existsSync()) {
      final fallbackLayout = widget.dataset.layoutForPage(widget.pageNumber);
      return Column(
        children: [
          if (isLoading)
            LinearProgressIndicator(
              minHeight: 2.5,
              backgroundColor: preset.accentColor.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(preset.accentColor),
            ),
          if (isFailed && !mushafState.offlineBannerDismissed)
            _OfflineFallbackBanner(
              preset: preset,
              onRetry: () {
                ref
                    .read(madinahMushafProvider.notifier)
                    .retryFailedPages(widget.pageNumber);
                _requestPage(forceRetry: true);
              },
              onOpenManager: () => showMadinahDownloadManagerSheet(context),
              onDismiss: () => ref
                  .read(madinahMushafProvider.notifier)
                  .dismissOfflineBanner(),
            ),
          Expanded(
            child: fallbackLayout != null
                ? MadinahPaperPageView(
                    dataset: widget.dataset,
                    layout: fallbackLayout,
                    scrollController: widget.scrollController,
                    themePreset: preset,
                    useArabicDigits: widget.useArabicDigits,
                    bookmarks: widget.bookmarks,
                    highlightedKey: widget.highlightedKey,
                    useLongPressForAyah: true,
                    onCanvasTap: widget.onCanvasTap,
                    onAyahTap: widget.onAyahLongPress,
                    onZoomChanged: widget.onZoomChanged,
                  )
                : Center(
                    child: CircularProgressIndicator(color: preset.accentColor),
                  ),
          ),
        ],
      );
    }

    final pageAyahs = widget.dataset.ayahsOnPage(widget.pageNumber);
    final firstAyah = pageAyahs.isNotEmpty ? pageAyahs.first : null;
    final surahName = firstAyah != null
        ? widget.dataset.surahByNumber(firstAyah.surahNumber).nameAr
        : '';
    final juzNum = firstAyah?.juz ?? 1;
    final pageNumLabel = ArabicFormatters.formatInt(
      widget.pageNumber,
      useArabicDigits: widget.useArabicDigits,
    );
    final juzLabel =
        'الجزء ${ArabicFormatters.formatInt(juzNum, useArabicDigits: widget.useArabicDigits)}';
    final hasPageBookmark = widget.bookmarks.any(
      (b) => b.page == widget.pageNumber,
    );

    final highlightedPoly = polygonIndex?.polygonForKey(
      widget.pageNumber,
      widget.highlightedKey,
    );
    final bookmarkedPolys = <MadinahAyahPolygon>[
      if (polygonIndex != null)
        for (final b in widget.bookmarks)
          if (b.page == widget.pageNumber)
            if (polygonIndex.polygonForAyah(
                  widget.pageNumber,
                  b.surahNumber,
                  b.ayahNumber,
                ) !=
                null)
              polygonIndex.polygonForAyah(
                widget.pageNumber,
                b.surahNumber,
                b.ayahNumber,
              )!,
    ];

    Widget buildPageCanvas() {
      return AspectRatio(
        aspectRatio:
            polygonIndex?.aspectRatio ?? MadinahPolygonIndex.defaultAspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pageSize = Size(constraints.maxWidth, constraints.maxHeight);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onCanvasTap,
              onDoubleTapDown: (d) => _doubleTapDetails = d,
              onDoubleTap: _handleDoubleTap,
              onLongPressStart: (details) => _handleLongPressOnPage(
                details.localPosition,
                pageSize,
                polygonIndex,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // طبقة تظليل الآيات (المحددة / الصوتية / المحفوظة) خلف الخط الشفاف
                  if (highlightedPoly != null || bookmarkedPolys.isNotEmpty)
                    CustomPaint(
                      painter: _MadinahPolygonHighlightPainter(
                        highlighted: highlightedPoly,
                        bookmarked: bookmarkedPolys,
                        preset: preset,
                      ),
                    ),
                  // صفحة مصحف المدينة 1405هـ الشفافة مع تلوين الحبر مباشرة على الـ GPU ليطابق الثيم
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
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight;

        // الوضع الأفقي: صفحة واحدة عريضة مكبّرة تملأ العرض مع تمرير عمودي سلس
        if (isLandscape) {
          return SingleChildScrollView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            child: Column(
              children: [
                _BorderlessPageHeader(
                  surahName: surahName,
                  juzLabel: juzLabel,
                  hasBookmark: hasPageBookmark,
                  preset: preset,
                ),
                const SizedBox(height: 4),
                buildPageCanvas(),
                const SizedBox(height: 6),
                _BorderlessPageFooter(
                  pageNumLabel: pageNumLabel,
                  preset: preset,
                ),
              ],
            ),
          );
        }

        // الوضع العمودي: صفحة نظيفة بلا إطار جانبي مع تكبير باللمس حتى 3×
        return InteractiveViewer(
          transformationController: _txController,
          minScale: 1.0,
          maxScale: 3.0,
          panEnabled: _isZoomed,
          scaleEnabled: true,
          clipBehavior: Clip.none,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
            child: Column(
              children: [
                _BorderlessPageHeader(
                  surahName: surahName,
                  juzLabel: juzLabel,
                  hasBookmark: hasPageBookmark,
                  preset: preset,
                ),
                Expanded(
                  child: Center(
                    child: buildPageCanvas(),
                  ),
                ),
                _BorderlessPageFooter(
                  pageNumLabel: pageNumLabel,
                  preset: preset,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BorderlessPageHeader extends StatelessWidget {
  const _BorderlessPageHeader({
    required this.surahName,
    required this.juzLabel,
    required this.hasBookmark,
    required this.preset,
  });

  final String surahName;
  final String juzLabel;
  final bool hasBookmark;
  final MushafThemePreset preset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    surahName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'KfgqpcHafs',
                      fontSize: 13.5,
                      color: preset.mutedTextColor,
                    ),
                  ),
                ),
                if (hasBookmark) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.bookmark_rounded,
                    size: 14,
                    color: AppColors.gold,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            juzLabel,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: preset.mutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _BorderlessPageFooter extends StatelessWidget {
  const _BorderlessPageFooter({
    required this.pageNumLabel,
    required this.preset,
  });

  final String pageNumLabel;
  final MushafThemePreset preset;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(top: 2, bottom: bottomInset + 6),
      child: Text(
        '— $pageNumLabel —',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: preset.mutedTextColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _OfflineFallbackBanner extends StatelessWidget {
  const _OfflineFallbackBanner({
    required this.preset,
    required this.onRetry,
    required this.onOpenManager,
    required this.onDismiss,
  });

  final MushafThemePreset preset;
  final VoidCallback onRetry;
  final VoidCallback onOpenManager;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: preset.surfaceColor,
        border: Border(
          bottom: BorderSide(color: preset.borderColor),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 16,
            color: preset.accentColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'عرض النص المدمج مؤقتاً لعدم توفر الإنترنت — يمكنك تحميل مصحف المدينة لاحقاً',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: preset.textColor,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              foregroundColor: preset.accentColor,
            ),
            onPressed: onRetry,
            child: const Text('إعادة', style: TextStyle(fontSize: 11.5)),
          ),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            tooltip: 'إدارة التحميل',
            onPressed: onOpenManager,
            icon: Icon(
              Icons.download_for_offline_outlined,
              size: 18,
              color: preset.accentColor,
            ),
          ),
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 26, height: 28),
            padding: EdgeInsets.zero,
            tooltip: 'إخفاء',
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: preset.mutedTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MadinahPolygonHighlightPainter extends CustomPainter {
  const _MadinahPolygonHighlightPainter({
    required this.highlighted,
    required this.bookmarked,
    required this.preset,
  });

  final MadinahAyahPolygon? highlighted;
  final List<MadinahAyahPolygon> bookmarked;
  final MushafThemePreset preset;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = preset == MushafThemePreset.dark;

    if (bookmarked.isNotEmpty) {
      final bmPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = AppColors.gold.withValues(alpha: isDark ? 0.14 : 0.12);
      for (final poly in bookmarked) {
        if (highlighted != null && poly.key == highlighted!.key) continue;
        final path = MadinahPolygonIndex.buildScaledPath(poly.subpaths, size);
        canvas.drawPath(path, bmPaint);
      }
    }

    if (highlighted != null) {
      final path =
          MadinahPolygonIndex.buildScaledPath(highlighted!.subpaths, size);
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = isDark
            ? AppColors.gold.withValues(alpha: 0.28)
            : AppColors.emerald.withValues(alpha: 0.18);
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = isDark
            ? AppColors.gold.withValues(alpha: 0.55)
            : AppColors.emerald.withValues(alpha: 0.42);
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MadinahPolygonHighlightPainter oldDelegate) {
    return oldDelegate.highlighted?.key != highlighted?.key ||
        oldDelegate.bookmarked.length != bookmarked.length ||
        oldDelegate.preset != preset;
  }
}
