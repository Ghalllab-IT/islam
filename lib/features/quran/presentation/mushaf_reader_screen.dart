import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/ayah_detail_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_paper_page_view.dart';
import 'package:islam/features/quran/presentation/widgets/surah_header_ornament.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// قارئ المصحف الشريف المتكامل:
/// - نمط صفحات مصحف المدينة الورقي (604 صفحة × 15 سطراً) مع تكبير باللمس حتى 3×
/// - وضع الخط المكبّر المريح + نمط القراءة المتصلة بالسورة
/// - دعم كامل للقراءة بالوضع الأفقي والعمودي (تلقائياً وبزر تدوير فوري)
/// - النزول التلقائي (Auto-Scroll) مع التحكم السلس بالسرعة
/// - 3 أوضاع قراءة (ورقي دافئ / نهاري / ليلي) + التحكم بحجم الخط
/// - وضع مراجعة الحفظ (إخفاء الآيات وإظهارها باللمس)
/// - وضع القراءة الخاشعة + منع انطفاء الشاشة تلقائياً
class MushafReaderScreen extends ConsumerStatefulWidget {
  const MushafReaderScreen({
    super.key,
    this.initialPage = 1,
    this.initialSurah,
    this.khatmahWirdEndPage,
  });

  final int initialPage;
  final int? initialSurah;
  final int? khatmahWirdEndPage;

  @override
  ConsumerState<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends ConsumerState<MushafReaderScreen> {
  late PageController _pageController;
  final ScrollController _continuousScrollController = ScrollController();
  final Map<int, ScrollController> _pagedScrollControllers = {};

  late int _currentPage;
  late int _currentSurah;
  bool _immersive = false;
  bool _isPageZoomed = false;
  bool _autoScrolling = false;
  int _paperAutoScrollTicks = 0;
  Timer? _autoScrollTimer;
  final Set<String> _revealedHifzAyahs = <String>{};
  String? _highlightedAyahKey;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, QuranDataset.totalPages);
    _currentSurah = (widget.initialSurah ?? 1).clamp(1, QuranDataset.totalSurahs);
    _pageController = PageController(initialPage: _currentPage - 1);
    // إتاحة تدوير الشاشة أفقياً وعمودياً داخل قارئ المصحف
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]).catchError((_) {}),
    );
    _applyWakelock();
  }

  Future<void> _toggleOrientation(Orientation current) async {
    try {
      if (current == Orientation.portrait) {
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    } catch (_) {}
  }

  Future<void> _applyWakelock() async {
    try {
      final keepAwake = ref.read(quranReaderSettingsProvider).keepScreenAwake;
      if (keepAwake) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _pageController.dispose();
    _continuousScrollController.dispose();
    for (final c in _pagedScrollControllers.values) {
      c.dispose();
    }
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]).catchError((_) {}),
    );
    unawaited(WakelockPlus.disable().catchError((_) {}));
    super.dispose();
  }

  ScrollController _controllerForPage(int page) {
    return _pagedScrollControllers.putIfAbsent(page, ScrollController.new);
  }

  void _toggleAutoScroll() {
    if (_autoScrolling) {
      _stopAutoScroll();
    } else {
      _startAutoScroll();
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    _paperAutoScrollTicks = 0;
    setState(() => _autoScrolling = true);

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 35), (_) {
      if (!mounted) {
        _stopAutoScroll();
        return;
      }
      final readerSettings = ref.read(quranReaderSettingsProvider);
      final stepPx = readerSettings.autoScrollSpeed * 0.95;

      final controller =
          readerSettings.readingMode == MushafReadingMode.continuousSurah
              ? _continuousScrollController
              : _controllerForPage(_currentPage);

      if (!controller.hasClients) {
        // في وضع المصحف الورقي العمودي (15 سطراً كاملة في الشاشة): تقليب الصفحات تلقائياً ببطء مريح
        if (readerSettings.readingMode == MushafReadingMode.paged604 &&
            readerSettings.usePaperMushafLayout &&
            !_isPageZoomed) {
          _paperAutoScrollTicks++;
          final ticksPerPage =
              (18000 / (35 * readerSettings.autoScrollSpeed)).round().clamp(120, 1200);
          if (_paperAutoScrollTicks >= ticksPerPage) {
            _paperAutoScrollTicks = 0;
            if (_currentPage < QuranDataset.totalPages &&
                _pageController.hasClients) {
              _pageController.nextPage(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
              );
            } else {
              _stopAutoScroll();
            }
          }
        }
        return;
      }
      final maxExtent = controller.position.maxScrollExtent;
      final nextOffset = controller.offset + stepPx;

      if (nextOffset >= maxExtent) {
        if (readerSettings.readingMode == MushafReadingMode.paged604 &&
            _currentPage < QuranDataset.totalPages) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
          );
        } else {
          _stopAutoScroll();
        }
      } else {
        controller.jumpTo(nextOffset);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _paperAutoScrollTicks = 0;
    if (mounted && _autoScrolling) {
      setState(() => _autoScrolling = false);
    }
  }

  void _recordLastRead(QuranDataset dataset, {int? surahNum, int? pageNum}) {
    final p = (pageNum ?? _currentPage).clamp(1, QuranDataset.totalPages);
    final pageAyahs = dataset.ayahsOnPage(p);
    final firstAyah = pageAyahs.isNotEmpty ? pageAyahs.first : null;
    final resolvedSurahNum = surahNum ?? firstAyah?.surahNumber ?? _currentSurah;
    final surah = dataset.surahByNumber(resolvedSurahNum);
    final ayahNum = firstAyah?.ayahNumber ?? 1;

    ref.read(lastReadProvider.notifier).updatePosition(
          surahNumber: surah.number,
          ayahNumber: ayahNum,
          page: p,
          surahNameAr: surah.nameAr,
        );
  }

  void _openAyahSheet(QuranDataset dataset, QuranAyah ayah) {
    _stopAutoScroll();
    final surah = dataset.surahByNumber(ayah.surahNumber);
    setState(() => _highlightedAyahKey = ayah.key);
    ref.read(lastReadProvider.notifier).updatePosition(
          surahNumber: surah.number,
          ayahNumber: ayah.ayahNumber,
          page: ayah.page,
          surahNameAr: surah.nameAr,
        );
    showAyahDetailSheet(context: context, surah: surah, ayah: ayah).then((_) {
      if (mounted) setState(() => _highlightedAyahKey = null);
    });
  }

  void _showReaderSettingsSheet(QuranDataset dataset) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final rs = ref.watch(quranReaderSettingsProvider);
          final notifier = ref.read(quranReaderSettingsProvider.notifier);
          final isPaperActive =
              rs.readingMode == MushafReadingMode.paged604 &&
              rs.usePaperMushafLayout &&
              !rs.hifzPeekMode;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'إعدادات قراءة المصحف',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),

                  // نمط العرض (604 صفحة مقابل السورة المتصلة)
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MushafReadingMode>(
                      segments: [
                        ButtonSegment(
                          value: MushafReadingMode.paged604,
                          label: Text(l10n.readingModePaged),
                          icon: const Icon(Icons.menu_book_rounded, size: 17),
                        ),
                        ButtonSegment(
                          value: MushafReadingMode.continuousSurah,
                          label: Text(l10n.readingModeContinuous),
                          icon: const Icon(Icons.view_stream_rounded, size: 17),
                        ),
                      ],
                      selected: {rs.readingMode},
                      onSelectionChanged: (v) {
                        _stopAutoScroll();
                        setState(() => _isPageZoomed = false);
                        notifier.setReadingMode(v.first);
                        if (v.first == MushafReadingMode.continuousSurah) {
                          final ayahs = dataset.ayahsOnPage(_currentPage);
                          if (ayahs.isNotEmpty) {
                            setState(
                              () => _currentSurah = ayahs.first.surahNumber,
                            );
                          }
                        } else {
                          final targetPage =
                              dataset.surahByNumber(_currentSurah).firstPage;
                          setState(() => _currentPage = targetPage);
                          if (_pageController.hasClients) {
                            _pageController.jumpToPage(targetPage - 1);
                          }
                        }
                      },
                    ),
                  ),

                  // اختيار شكل الصفحة داخل وضع الـ 604 صفحة (ورقي 15 سطراً مقابل خط مكبّر مريح)
                  if (rs.readingMode == MushafReadingMode.paged604) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: true,
                            label: Text('ورقي (١٥ سطراً)'),
                            icon: Icon(Icons.auto_stories_rounded, size: 17),
                          ),
                          ButtonSegment(
                            value: false,
                            label: Text('خط مكبّر مريح'),
                            icon: Icon(Icons.format_size_rounded, size: 17),
                          ),
                        ],
                        selected: {rs.usePaperMushafLayout},
                        onSelectionChanged: (v) {
                          _stopAutoScroll();
                          setState(() => _isPageZoomed = false);
                          notifier.setUsePaperMushafLayout(v.first);
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // وضع الألوان القرائية (ورقي دافئ / نهاري / ليلي)
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MushafThemePreset>(
                      segments: [
                        ButtonSegment(
                          value: MushafThemePreset.sepia,
                          label: Text(l10n.mushafThemeSepia),
                        ),
                        ButtonSegment(
                          value: MushafThemePreset.light,
                          label: Text(l10n.mushafThemeLight),
                        ),
                        ButtonSegment(
                          value: MushafThemePreset.dark,
                          label: Text(l10n.mushafThemeDark),
                        ),
                      ],
                      selected: {rs.themePreset},
                      onSelectionChanged: (v) =>
                          notifier.setThemePreset(v.first),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // تلميح التكبير باللمس في الوضع الورقي، أو شريط حجم الخط في الوضع المكبّر/المتصل
                  if (isPaperActive)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: rs.themePreset.accentColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.pinch_rounded,
                            size: 20,
                            color: rs.themePreset.accentColor,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'يمكنك التكبير بإصبعين على الصفحة الورقية حتى ٣× مع الحفاظ على الأسطر الـ ١٥، أو التبديل إلى «خط مكبّر مريح» للتحكم بحجم الخط.',
                              style: TextStyle(fontSize: 12.5, height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Text(
                          l10n.fontSizeLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          '${rs.fontSize.round()}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    Slider(
                      value: rs.fontSize,
                      min: 18,
                      max: 38,
                      divisions: 20,
                      onChanged: notifier.setFontSize,
                    ),
                  ],

                  const Divider(),

                  // وضع مراجعة الحفظ (إخفاء الآيات وإظهارها باللمس)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.hifzModeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(l10n.hifzModeHint),
                    value: rs.hifzPeekMode,
                    onChanged: (_) {
                      _revealedHifzAyahs.clear();
                      setState(() => _isPageZoomed = false);
                      notifier.toggleHifzPeekMode();
                    },
                  ),

                  // إبقاء الشاشة مضاءة أثناء القراءة
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'إبقاء الشاشة مضاءة أثناء القراءة',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    value: rs.keepScreenAwake,
                    onChanged: (val) async {
                      await notifier.setKeepScreenAwake(val);
                      await _applyWakelock();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final datasetAsync = ref.watch(quranDatasetProvider);
    final rs = ref.watch(quranReaderSettingsProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final bookmarks = ref.watch(bookmarksProvider);
    final preset = rs.themePreset;

    return datasetAsync.when(
      loading: () => Scaffold(
        backgroundColor: preset.backgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: preset.accentColor),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.quranTitle)),
        body: Center(child: Text('تعذّر تحميل المصحف: $err')),
      ),
      data: (dataset) {
        // تحديد السورة والجزء الحاليين لشريط العنوان
        final currentAyahs = rs.readingMode == MushafReadingMode.paged604
            ? dataset.ayahsOnPage(_currentPage)
            : dataset.surahByNumber(_currentSurah).ayahs;
        final activeSurah = currentAyahs.isNotEmpty
            ? dataset.surahByNumber(currentAyahs.first.surahNumber)
            : dataset.surahByNumber(_currentSurah);
        final activeJuz = currentAyahs.isNotEmpty ? currentAyahs.first.juz : 1;

        final pageLabel = l10n.pageNumber(
          ArabicFormatters.formatInt(
            _currentPage,
            useArabicDigits: useArabicDigits,
          ),
        );
        final juzLabel = l10n.juzNumber(
          ArabicFormatters.formatInt(
            activeJuz,
            useArabicDigits: useArabicDigits,
          ),
        );

        final reachedWirdEnd = widget.khatmahWirdEndPage != null &&
            _currentPage >= widget.khatmahWirdEndPage!;
        final screenSize = MediaQuery.sizeOf(context);
        final isLandscape = screenSize.width > screenSize.height;
        final orientation =
            isLandscape ? Orientation.landscape : Orientation.portrait;

        return Scaffold(
          backgroundColor: preset.backgroundColor,
          appBar: _immersive
              ? null
              : AppBar(
                  toolbarHeight: isLandscape ? 48 : 58,
                  titleSpacing: 12,
                  centerTitle: false,
                  backgroundColor: preset.surfaceColor,
                  foregroundColor: preset.textColor,
                  title: isLandscape
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                activeSurah.nameAr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'KfgqpcHafs',
                                  fontSize: 17.5,
                                  color: preset.textColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                rs.readingMode == MushafReadingMode.paged604
                                    ? '$juzLabel • $pageLabel'
                                    : '$juzLabel • ${l10n.readingModeContinuous}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: preset.accentColor,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeSurah.nameAr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'KfgqpcHafs',
                                fontSize: 17,
                                height: 1.3,
                                color: preset.textColor,
                              ),
                            ),
                            Text(
                              rs.readingMode == MushafReadingMode.paged604
                                  ? '$juzLabel • $pageLabel'
                                  : '$juzLabel • ${l10n.readingModeContinuous}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: preset.accentColor,
                              ),
                            ),
                          ],
                        ),
                  actions: [
                    if (rs.readingMode == MushafReadingMode.paged604 &&
                        !rs.hifzPeekMode)
                      IconButton(
                        constraints: const BoxConstraints.tightFor(
                          width: 38,
                          height: 40,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: rs.usePaperMushafLayout
                            ? 'التبديل إلى الخط المكبّر المريح'
                            : 'العودة إلى المصحف الورقي (١٥ سطراً)',
                        onPressed: () {
                          _stopAutoScroll();
                          setState(() => _isPageZoomed = false);
                          ref
                              .read(quranReaderSettingsProvider.notifier)
                              .setUsePaperMushafLayout(
                                !rs.usePaperMushafLayout,
                              );
                        },
                        icon: Icon(
                          rs.usePaperMushafLayout
                              ? Icons.format_size_rounded
                              : Icons.auto_stories_rounded,
                          size: 20,
                          color: rs.usePaperMushafLayout
                              ? null
                              : preset.accentColor,
                        ),
                      ),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 38,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: isLandscape
                          ? 'الوضع العمودي'
                          : 'القراءة بالوضع الأفقي',
                      onPressed: () => _toggleOrientation(orientation),
                      icon: Icon(
                        isLandscape
                            ? Icons.stay_current_portrait_rounded
                            : Icons.stay_current_landscape_rounded,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 38,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: l10n.hifzModeLabel,
                      onPressed: () {
                        _revealedHifzAyahs.clear();
                        setState(() => _isPageZoomed = false);
                        ref
                            .read(quranReaderSettingsProvider.notifier)
                            .toggleHifzPeekMode();
                      },
                      icon: Icon(
                        rs.hifzPeekMode
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_outlined,
                        size: 20,
                        color: rs.hifzPeekMode ? AppColors.gold : null,
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 38,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: l10n.autoScrollLabel,
                      onPressed: _toggleAutoScroll,
                      icon: Icon(
                        _autoScrolling
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_outline_rounded,
                        size: 20,
                        color: _autoScrolling ? preset.accentColor : null,
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 38,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'إعدادات القراءة',
                      onPressed: () => _showReaderSettingsSheet(dataset),
                      icon: const Icon(Icons.tune_rounded, size: 20),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
          body: Stack(
            children: [
              // جسم المصحف الرئيسي
              SafeArea(
                top: _immersive,
                bottom: false,
                child: Column(
                  children: [
                    // شريط متابعة ورد الختمة إن فُتح القارئ من شاشة الختمة
                    if (!_immersive && widget.khatmahWirdEndPage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        color: preset.accentColor.withValues(alpha: 0.14),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_stories_rounded,
                              size: 16,
                              color: preset.accentColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                reachedWirdEnd
                                    ? 'أحسنت! وصلت لنهاية ورد اليوم (صفحة ${widget.khatmahWirdEndPage})'
                                    : 'ورد اليوم ينتهي عند صفحة ${widget.khatmahWirdEndPage}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: preset.accentColor,
                                ),
                              ),
                            ),
                            if (reachedWirdEnd)
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(khatmahProvider.notifier)
                                      .completeTodayWird();
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'بارك الله فيك! تم تسجيل إتمام ورد اليوم',
                                      ),
                                    ),
                                  );
                                  Navigator.of(context).pop();
                                },
                                child: Text(l10n.khatmahMarkDone),
                              ),
                          ],
                        ),
                      ),

                    // شريط وضع مراجعة الحفظ التوضيحي
                    if (!_immersive && rs.hifzPeekMode)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        color: AppColors.gold.withValues(alpha: 0.16),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.school_outlined,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${l10n.hifzModeLabel}: ${l10n.hifzModeHint} (الضغط المطوّل للتفسير)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: preset.textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // عرض الصفحات (604) أو السورة المتصلة
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onDoubleTap: () =>
                            setState(() => _immersive = !_immersive),
                        child: rs.readingMode == MushafReadingMode.paged604
                            ? PageView.builder(
                                controller: _pageController,
                                physics: _isPageZoomed
                                    ? const NeverScrollableScrollPhysics()
                                    : null,
                                itemCount: QuranDataset.totalPages,
                                onPageChanged: (index) {
                                  final nextPage = index + 1;
                                  setState(() {
                                    _isPageZoomed = false;
                                    _paperAutoScrollTicks = 0;
                                    _currentPage = nextPage;
                                    final list = dataset.ayahsOnPage(nextPage);
                                    if (list.isNotEmpty) {
                                      _currentSurah = list.first.surahNumber;
                                    }
                                  });
                                  _recordLastRead(dataset, pageNum: nextPage);
                                },
                                itemBuilder: (context, index) {
                                  final page = index + 1;
                                  final pageLayout = dataset.layoutForPage(page);
                                  if (rs.usePaperMushafLayout &&
                                      !rs.hifzPeekMode &&
                                      pageLayout != null) {
                                    return MadinahPaperPageView(
                                      dataset: dataset,
                                      layout: pageLayout,
                                      scrollController:
                                          _controllerForPage(page),
                                      themePreset: preset,
                                      useArabicDigits: useArabicDigits,
                                      bookmarks: bookmarks,
                                      highlightedKey: _highlightedAyahKey,
                                      onAyahTap: (ayah) =>
                                          _openAyahSheet(dataset, ayah),
                                      onZoomChanged: (zoomed) {
                                        if (mounted &&
                                            _isPageZoomed != zoomed) {
                                          setState(
                                            () => _isPageZoomed = zoomed,
                                          );
                                        }
                                      },
                                    );
                                  }
                                  return _MushafSinglePageView(
                                    dataset: dataset,
                                    pageNumber: page,
                                    scrollController: _controllerForPage(page),
                                    readerSettings: rs,
                                    useArabicDigits: useArabicDigits,
                                    bookmarks: bookmarks,
                                    highlightedKey: _highlightedAyahKey,
                                    revealedHifzKeys: _revealedHifzAyahs,
                                    onRevealHifz: (key) => setState(
                                      () => _revealedHifzAyahs.add(key),
                                    ),
                                    onAyahTap: (ayah) =>
                                        _openAyahSheet(dataset, ayah),
                                  );
                                },
                              )
                            : _ContinuousSurahView(
                                dataset: dataset,
                                surah: dataset.surahByNumber(_currentSurah),
                                scrollController: _continuousScrollController,
                                readerSettings: rs,
                                useArabicDigits: useArabicDigits,
                                bookmarks: bookmarks,
                                highlightedKey: _highlightedAyahKey,
                                revealedHifzKeys: _revealedHifzAyahs,
                                onRevealHifz: (key) => setState(
                                  () => _revealedHifzAyahs.add(key),
                                ),
                                onAyahTap: (ayah) =>
                                    _openAyahSheet(dataset, ayah),
                                onNavigateSurah: (nextSurahNum) {
                                  _stopAutoScroll();
                                  final nextSurah =
                                      dataset.surahByNumber(nextSurahNum);
                                  setState(() {
                                    _currentSurah = nextSurah.number;
                                    _currentPage = nextSurah.firstPage;
                                  });
                                  if (_continuousScrollController.hasClients) {
                                    _continuousScrollController.jumpTo(0);
                                  }
                                  _recordLastRead(
                                    dataset,
                                    surahNum: nextSurah.number,
                                    pageNum: nextSurah.firstPage,
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              // زر الخروج من وضع القراءة الخاشعة (Immersive)
              if (_immersive)
                PositionedDirectional(
                  top: MediaQuery.paddingOf(context).top + 8,
                  end: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'exit_immersive',
                    backgroundColor: preset.surfaceColor.withValues(alpha: 0.9),
                    foregroundColor: preset.textColor,
                    onPressed: () => setState(() => _immersive = false),
                    child: const Icon(Icons.fullscreen_exit_rounded),
                  ),
                ),

              // شريط التحكم العائم للنزول التلقائي (سرعة النزول + إيقاف/تشغيل)
              if (_autoScrolling)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: MediaQuery.paddingOf(context).bottom + 14,
                  child: Material(
                    elevation: 6,
                    color: preset.surfaceColor,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: preset.borderColor),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _stopAutoScroll,
                            icon: Icon(
                              Icons.pause_circle_filled_rounded,
                              color: preset.accentColor,
                              size: 30,
                            ),
                          ),
                          Text(
                            '${l10n.autoScrollSpeed} ${rs.autoScrollSpeed.toStringAsFixed(1)}×',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: preset.textColor,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: rs.autoScrollSpeed,
                              min: 0.5,
                              max: 3.0,
                              divisions: 10,
                              activeColor: preset.accentColor,
                              onChanged: (val) => ref
                                  .read(quranReaderSettingsProvider.notifier)
                                  .setAutoScrollSpeed(val),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// عرض صفحة واحدة من صفحات مصحف المدينة الـ 604
class _MushafSinglePageView extends StatelessWidget {
  const _MushafSinglePageView({
    required this.dataset,
    required this.pageNumber,
    required this.scrollController,
    required this.readerSettings,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.revealedHifzKeys,
    required this.onRevealHifz,
    required this.onAyahTap,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahTap;

  @override
  Widget build(BuildContext context) {
    final preset = readerSettings.themePreset;
    final ayahs = dataset.ayahsOnPage(pageNumber);

    // تجميع آيات الصفحة حسب السورة لعرض ترويسة السورة عند بداية كل سورة جديدة
    final sections = <({QuranSurah surah, List<QuranAyah> ayahs, bool isStart})>[];
    for (final ayah in ayahs) {
      if (sections.isEmpty || sections.last.surah.number != ayah.surahNumber) {
        sections.add((
          surah: dataset.surahByNumber(ayah.surahNumber),
          ayahs: [ayah],
          isStart: ayah.ayahNumber == 1,
        ));
      } else {
        sections.last.ayahs.add(ayah);
      }
    }

    final pageStr = ArabicFormatters.formatInt(
      pageNumber,
      useArabicDigits: useArabicDigits,
    );

    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return SingleChildScrollView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        isLandscape ? 28 : 16,
        12,
        isLandscape ? 28 : 16,
        88,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              isLandscape ? 24 : 14,
              14,
              isLandscape ? 24 : 14,
              18,
            ),
            decoration: BoxDecoration(
              color: preset.backgroundColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: preset.borderColor,
                width: 1.3,
              ),
            ),
            child: Column(
              children: [
                for (final section in sections) ...[
                  if (section.isStart)
                    SurahHeaderOrnament(
                      surah: section.surah,
                      themePreset: preset,
                      useArabicDigits: useArabicDigits,
                      fontSize: readerSettings.fontSize,
                    ),
                  if (readerSettings.hifzPeekMode)
                    _HifzAyahList(
                      ayahs: section.ayahs,
                      readerSettings: readerSettings,
                      revealedKeys: revealedHifzKeys,
                      onReveal: onRevealHifz,
                      onLongPress: onAyahTap,
                    )
                  else
                    _FlowingAyahParagraph(
                      ayahs: section.ayahs,
                      readerSettings: readerSettings,
                      bookmarks: bookmarks,
                      highlightedKey: highlightedKey,
                      onAyahTap: onAyahTap,
                    ),
                ],
                const SizedBox(height: 16),
                // تذييل رقم الصفحة الزخرفي
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                  decoration: BoxDecoration(
                    color: preset.surfaceColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: preset.borderColor),
                  ),
                  child: Text(
                    '— $pageStr —',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: preset.accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// عرض السورة كاملة بشكل متصل (مثالي للنزول التلقائي وكبار السن)
class _ContinuousSurahView extends StatelessWidget {
  const _ContinuousSurahView({
    required this.dataset,
    required this.surah,
    required this.scrollController,
    required this.readerSettings,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.revealedHifzKeys,
    required this.onRevealHifz,
    required this.onAyahTap,
    required this.onNavigateSurah,
  });

  final QuranDataset dataset;
  final QuranSurah surah;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahTap;
  final ValueChanged<int> onNavigateSurah;

  @override
  Widget build(BuildContext context) {
    final preset = readerSettings.themePreset;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return SingleChildScrollView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(
        isLandscape ? 28 : 16,
        12,
        isLandscape ? 28 : 16,
        96,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            children: [
              SurahHeaderOrnament(
                surah: surah,
                themePreset: preset,
                useArabicDigits: useArabicDigits,
                fontSize: readerSettings.fontSize,
              ),
              if (readerSettings.hifzPeekMode)
                _HifzAyahList(
                  ayahs: surah.ayahs,
                  readerSettings: readerSettings,
                  revealedKeys: revealedHifzKeys,
                  onReveal: onRevealHifz,
                  onLongPress: onAyahTap,
                )
              else
                _FlowingAyahParagraph(
                  ayahs: surah.ayahs,
                  readerSettings: readerSettings,
                  bookmarks: bookmarks,
                  highlightedKey: highlightedKey,
                  onAyahTap: onAyahTap,
                ),
              const SizedBox(height: 22),
              Row(
                children: [
                  if (surah.number > 1)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onNavigateSurah(surah.number - 1),
                        icon: const Icon(Icons.chevron_left_rounded),
                        label: Text(
                          dataset.surahByNumber(surah.number - 1).nameAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  if (surah.number > 1 && surah.number < QuranDataset.totalSurahs)
                    const SizedBox(width: 10),
                  if (surah.number < QuranDataset.totalSurahs)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onNavigateSurah(surah.number + 1),
                        icon: const Icon(Icons.chevron_right_rounded),
                        label: Text(
                          dataset.surahByNumber(surah.number + 1).nameAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// فقرة آيات عثمانية متصلة قابلة للنقر على كل آية منفردة لفتح التفسير والمشاركة
class _FlowingAyahParagraph extends StatefulWidget {
  const _FlowingAyahParagraph({
    required this.ayahs,
    required this.readerSettings,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onAyahTap,
  });

  final List<QuranAyah> ayahs;
  final QuranReaderSettings readerSettings;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final ValueChanged<QuranAyah> onAyahTap;

  @override
  State<_FlowingAyahParagraph> createState() => _FlowingAyahParagraphState();
}

class _FlowingAyahParagraphState extends State<_FlowingAyahParagraph> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _FlowingAyahParagraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ayahs != widget.ayahs) {
      _rebuildRecognizers();
    }
  }

  void _rebuildRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    for (final ayah in widget.ayahs) {
      _recognizers.add(
        TapGestureRecognizer()..onTap = () => widget.onAyahTap(ayah),
      );
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.readerSettings.themePreset;
    final bookmarkedKeys = widget.bookmarks.map((b) => b.key).toSet();

    return RichText(
      textAlign: TextAlign.justify,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'KfgqpcHafs',
          fontFamilyFallback: const ['AmiriQuran'],
          fontSize: widget.readerSettings.fontSize,
          height: 2.15,
          color: preset.textColor,
        ),
        children: [
          for (int i = 0; i < widget.ayahs.length; i++) ...[
            TextSpan(
              text: widget.ayahs[i].uthmaniText,
              recognizer: _recognizers[i],
              style: TextStyle(
                backgroundColor: widget.highlightedKey == widget.ayahs[i].key
                    ? preset.accentColor.withValues(alpha: 0.22)
                    : (bookmarkedKeys.contains(widget.ayahs[i].key)
                        ? AppColors.gold.withValues(alpha: 0.16)
                        : null),
              ),
            ),
            TextSpan(
              text:
                  '${widget.ayahs[i].hasSajdah ? ' ۩' : ''} ${ArabicFormatters.formatInt(widget.ayahs[i].ayahNumber, useArabicDigits: true)} ',
              recognizer: _recognizers[i],
              style: TextStyle(
                fontFamily: 'KfgqpcHafs',
                fontFamilyFallback: const ['AmiriQuran'],
                fontSize: widget.readerSettings.fontSize,
                color: bookmarkedKeys.contains(widget.ayahs[i].key)
                    ? AppColors.gold
                    : preset.accentColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// وضع مراجعة الحفظ: إخفاء نص الآيات وإظهار كل آية عند لمسها لاختبار الحفظ
class _HifzAyahList extends StatelessWidget {
  const _HifzAyahList({
    required this.ayahs,
    required this.readerSettings,
    required this.revealedKeys,
    required this.onReveal,
    required this.onLongPress,
  });

  final List<QuranAyah> ayahs;
  final QuranReaderSettings readerSettings;
  final Set<String> revealedKeys;
  final ValueChanged<String> onReveal;
  final ValueChanged<QuranAyah> onLongPress;

  @override
  Widget build(BuildContext context) {
    final preset = readerSettings.themePreset;
    return Column(
      children: [
        for (final ayah in ayahs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => onReveal(ayah.key),
              onLongPress: () => onLongPress(ayah),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: revealedKeys.contains(ayah.key)
                      ? preset.surfaceColor.withValues(alpha: 0.45)
                      : preset.surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: preset.borderColor),
                ),
                child: revealedKeys.contains(ayah.key)
                    ? Text(
                        '${ayah.uthmaniText} ${ArabicFormatters.formatInt(ayah.ayahNumber, useArabicDigits: true)}',
                        textAlign: TextAlign.justify,
                        style: TextStyle(
                          fontFamily: 'KfgqpcHafs',
                          fontFamilyFallback: const ['AmiriQuran'],
                          fontSize: readerSettings.fontSize,
                          height: 2.0,
                          color: preset.textColor,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            size: 18,
                            color: preset.accentColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'اضغط لإظهار الآية${formatAyahOrnament(ayah.ayahNumber)}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: preset.accentColor,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
