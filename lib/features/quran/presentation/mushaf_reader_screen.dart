import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/tajweed_parser.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/ayah_detail_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_paper_page_view.dart';
import 'package:islam/features/quran/presentation/widgets/mushaf_bottom_dock.dart';
import 'package:islam/features/quran/presentation/widgets/reciter_manager_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/surah_header_ornament.dart';
import 'package:islam/features/quran/presentation/widgets/tajweed_lined_page_view.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// قارئ المصحف الشريف المتكامل:
/// - نمط صفحات مصحف المدينة الورقي (604 صفحة × 15 سطراً) مع تكبير باللمس حتى 3× وألوان التجويد
/// - وضع «مصحف التجويد المخطّط المكبّر» بخط واضح وفواصل أفقية ومفتاح ألوان تفاعلي
/// - وضع الخط المكبّر المريح + نمط القراءة المتصلة بالسورة
/// - قائمة سفلية تظهر بلمسة واحدة: التمرير التلقائي + القراء الـ 21 (بث وتحميل) + التجويد + البحث + التسميع الصوتي
/// - إمكانية تحريك الصفحة يدوياً أثناء التمرير التلقائي، وإيقاف التمرير/استئنافه بلمسة واحدة على الشاشة
/// - ضغط مطوّل على أي آية للتفسير (9 تفاسير) والتلاوة من هنا والحفظ والمشاركة
class MushafReaderScreen extends ConsumerStatefulWidget {
  const MushafReaderScreen({
    super.key,
    this.initialPage = 1,
    this.initialSurah,
    this.initialAyah,
    this.khatmahWirdEndPage,
  });

  final int initialPage;
  final int? initialSurah;
  final int? initialAyah;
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
  bool _showBottomDock = false;
  bool _isPageZoomed = false;

  // حالة التمرير التلقائي التفاعلي (يدعم التوقف المؤقت بلمسة + التحريك اليدوي أثناء التمرير)
  bool _autoScrolling = false;
  bool _autoScrollPaused = false;
  bool _userDraggingScroll = false;
  int _paperAutoScrollTicks = 0;
  Timer? _autoScrollTimer;
  Timer? _resumeAfterDragTimer;

  final Set<String> _revealedHifzAyahs = <String>{};
  String? _highlightedAyahKey;
  bool _resolvedInitialAyah = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, QuranDataset.totalPages);
    _currentSurah = (widget.initialSurah ?? 1).clamp(1, QuranDataset.totalSurahs);
    if (widget.initialSurah != null && widget.initialAyah != null) {
      _highlightedAyahKey = '${widget.initialSurah}:${widget.initialAyah}';
    }
    _pageController = PageController(initialPage: _currentPage - 1);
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

  @override
  void didUpdateWidget(covariant MushafReaderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPage != widget.initialPage ||
        oldWidget.initialSurah != widget.initialSurah ||
        oldWidget.initialAyah != widget.initialAyah) {
      final nextPage = widget.initialPage.clamp(1, QuranDataset.totalPages);
      setState(() {
        _currentPage = nextPage;
        if (widget.initialSurah != null) {
          _currentSurah = widget.initialSurah!.clamp(1, QuranDataset.totalSurahs);
        }
        if (widget.initialSurah != null && widget.initialAyah != null) {
          _highlightedAyahKey = '${widget.initialSurah}:${widget.initialAyah}';
        }
        _resolvedInitialAyah = false;
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(nextPage - 1);
      }
    }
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
    _resumeAfterDragTimer?.cancel();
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
    _resumeAfterDragTimer?.cancel();
    _paperAutoScrollTicks = 0;
    setState(() {
      _autoScrolling = true;
      _autoScrollPaused = false;
      _userDraggingScroll = false;
      _showBottomDock = false;
    });

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 35), (_) {
      if (!mounted) {
        _stopAutoScroll();
        return;
      }
      if (_autoScrollPaused || _userDraggingScroll) {
        return;
      }

      final readerSettings = ref.read(quranReaderSettingsProvider);
      final stepPx = readerSettings.autoScrollSpeed * 0.95;

      final controller =
          readerSettings.readingMode == MushafReadingMode.continuousSurah
              ? _continuousScrollController
              : _controllerForPage(_currentPage);

      if (!controller.hasClients ||
          controller.position.maxScrollExtent <= 0.5) {
        // في وضع المصحف الورقي العمودي (15 سطراً بدون تمرير داخلي): تقليب الصفحات تلقائياً ببطء مريح
        if (readerSettings.readingMode == MushafReadingMode.paged604 &&
            readerSettings.usePaperMushafLayout &&
            !readerSettings.tajweedLinedMode &&
            !_isPageZoomed) {
          _paperAutoScrollTicks++;
          final ticksPerPage = (18000 / (35 * readerSettings.autoScrollSpeed))
              .round()
              .clamp(120, 1200);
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
    _resumeAfterDragTimer?.cancel();
    _resumeAfterDragTimer = null;
    _paperAutoScrollTicks = 0;
    _userDraggingScroll = false;
    if (mounted && (_autoScrolling || _autoScrollPaused)) {
      setState(() {
        _autoScrolling = false;
        _autoScrollPaused = false;
      });
    }
  }

  /// التعامل مع تحريك الصفحة باليد أثناء التمرير التلقائي دون إيقافه:
  /// يتوقف المحرك لحظياً أثناء لمس المستخدم ثم يواصل بسلاسة من الموضع الجديد
  bool _handleScrollNotification(ScrollNotification notification) {
    if (!_autoScrolling) return false;

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _resumeAfterDragTimer?.cancel();
      _userDraggingScroll = true;
      _paperAutoScrollTicks = 0;
    } else if (notification is UserScrollNotification) {
      if (notification.direction != ScrollDirection.idle) {
        _resumeAfterDragTimer?.cancel();
        _userDraggingScroll = true;
        _paperAutoScrollTicks = 0;
      } else {
        _scheduleResumeAfterDrag();
      }
    } else if (notification is ScrollEndNotification && _userDraggingScroll) {
      _scheduleResumeAfterDrag();
    }
    return false;
  }

  void _scheduleResumeAfterDrag() {
    _resumeAfterDragTimer?.cancel();
    _resumeAfterDragTimer = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      _userDraggingScroll = false;
    });
  }

  /// اللمسة الواحدة على جسم المصحف:
  /// - أثناء التمرير التلقائي: إيقاف مؤقت بلمسة واستئناف باللمسة التالية
  /// - في القراءة العادية: إظهار/إخفاء القائمة السفلية السريعة
  void _handleCanvasSingleTap() {
    if (_autoScrolling) {
      setState(() => _autoScrollPaused = !_autoScrollPaused);
      return;
    }
    setState(() => _showBottomDock = !_showBottomDock);
  }

  void _jumpToExactAyah(
    QuranDataset dataset, {
    required int page,
    required int surahNumber,
    int? ayahNumber,
  }) {
    final safePage = page.clamp(1, QuranDataset.totalPages);
    final safeSurah = surahNumber.clamp(1, QuranDataset.totalSurahs);
    final key = ayahNumber != null ? '$safeSurah:$ayahNumber' : null;
    final rs = ref.read(quranReaderSettingsProvider);

    setState(() {
      _currentPage = safePage;
      _currentSurah = safeSurah;
      _highlightedAyahKey = key;
      _isPageZoomed = false;
      _showBottomDock = false;
    });

    if (rs.readingMode == MushafReadingMode.paged604 &&
        _pageController.hasClients) {
      _pageController.jumpToPage(safePage - 1);
    }

    final surah = dataset.surahByNumber(safeSurah);
    ref.read(lastReadProvider.notifier).updatePosition(
          surahNumber: safeSurah,
          ayahNumber: ayahNumber ?? 1,
          page: safePage,
          surahNameAr: surah.nameAr,
        );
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
    setState(() {
      _highlightedAyahKey = ayah.key;
      _showBottomDock = false;
    });
    ref.read(lastReadProvider.notifier).updatePosition(
          surahNumber: surah.number,
          ayahNumber: ayah.ayahNumber,
          page: ayah.page,
          surahNameAr: surah.nameAr,
        );
    showAyahDetailSheet(
      context: context,
      surah: surah,
      ayah: ayah,
      onPlayFromAyah: () {
        unawaited(
          ref.read(quranAudioProvider.notifier).playFrom(
                dataset: dataset,
                surahNumber: surah.number,
                ayahNumber: ayah.ayahNumber,
              ),
        );
        if (mounted) setState(() => _showBottomDock = true);
      },
    ).then((_) {
      if (!mounted) return;
      final playingKey = ref.read(quranAudioProvider).activeAyahKey;
      setState(() => _highlightedAyahKey = playingKey);
    });
  }

  void _showInMushafSearchSheet(QuranDataset dataset) {
    final useArabicDigits = ref.read(settingsProvider).useArabicDigits;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => _InMushafQuickSearchSheet(
        dataset: dataset,
        useArabicDigits: useArabicDigits,
        onSelectPage: (page) {
          Navigator.of(ctx).pop();
          final ayahs = dataset.ayahsOnPage(page);
          _jumpToExactAyah(
            dataset,
            page: page,
            surahNumber: ayahs.isNotEmpty ? ayahs.first.surahNumber : 1,
            ayahNumber: ayahs.isNotEmpty ? ayahs.first.ayahNumber : 1,
          );
        },
        onSelectAyah: (surah, ayah) {
          Navigator.of(ctx).pop();
          _jumpToExactAyah(
            dataset,
            page: ayah.page,
            surahNumber: surah.number,
            ayahNumber: ayah.ayahNumber,
          );
        },
      ),
    );
  }

  void _showReaderSettingsSheet(QuranDataset dataset) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final rs = ref.watch(quranReaderSettingsProvider);
          final notifier = ref.read(quranReaderSettingsProvider.notifier);
          final isPaperActive =
              rs.readingMode == MushafReadingMode.paged604 &&
              rs.usePaperMushafLayout &&
              !rs.tajweedLinedMode &&
              !rs.hifzPeekMode;

          final pageStyleValue = rs.tajweedLinedMode
              ? 'tajweed_lined'
              : (rs.usePaperMushafLayout ? 'paper' : 'large');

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
                  const SizedBox(height: 14),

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
                          // عند العودة لوضع الصفحات: الذهاب لصفحة الآية المظللة إن وجدت
                          int targetPage =
                              dataset.surahByNumber(_currentSurah).firstPage;
                          if (_highlightedAyahKey != null) {
                            final parts = _highlightedAyahKey!.split(':');
                            if (parts.length == 2) {
                              final s = int.tryParse(parts[0]);
                              final a = int.tryParse(parts[1]);
                              if (s != null && a != null) {
                                final exact = dataset.ayahByKey(s, a);
                                if (exact != null) targetPage = exact.page;
                              }
                            }
                          }
                          setState(() => _currentPage = targetPage);
                          if (_pageController.hasClients) {
                            _pageController.jumpToPage(targetPage - 1);
                          }
                        }
                      },
                    ),
                  ),

                  // اختيار شكل الصفحة داخل وضع الـ 604 صفحة (3 أنماط متكاملة)
                  if (rs.readingMode == MushafReadingMode.paged604) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'paper',
                            label: Text('ورقي ١٥ سطراً'),
                            icon: Icon(Icons.auto_stories_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: 'large',
                            label: Text('خط مكبّر'),
                            icon: Icon(Icons.format_size_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: 'tajweed_lined',
                            label: Text('تجويد مخطّط'),
                            icon: Icon(Icons.palette_rounded, size: 16),
                          ),
                        ],
                        selected: {pageStyleValue},
                        onSelectionChanged: (v) async {
                          _stopAutoScroll();
                          setState(() => _isPageZoomed = false);
                          final choice = v.first;
                          if (choice == 'tajweed_lined') {
                            await notifier.setTajweedLinedMode(true);
                          } else if (choice == 'paper') {
                            await notifier.setTajweedLinedMode(false);
                            await notifier.setUsePaperMushafLayout(true);
                          } else {
                            await notifier.setTajweedLinedMode(false);
                            await notifier.setUsePaperMushafLayout(false);
                          }
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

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
                  const SizedBox(height: 14),

                  // تلميح التكبير أو شريط حجم الخط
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
                              'كبّر بإصبعين حتى ٣× على الصفحة الورقية، والمس الشاشة مرة واحدة للقائمة السفلية أو اضغط مطوّلاً على أي آية للتفسير والتلاوة.',
                              style: TextStyle(fontSize: 12.2, height: 1.5),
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
                      value: rs.fontSize.clamp(18.0, 42.0),
                      min: 18,
                      max: 42,
                      divisions: 24,
                      onChanged: notifier.setFontSize,
                    ),
                  ],

                  const Divider(),

                  // تلوين أحكام التجويد (يعمل في جميع أوضاع القراءة)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'تلوين أحكام التجويد',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'المدود، القلقلة، الغنّة والإخفاء والإدغام والحروف غير المنطوقة',
                    ),
                    value: rs.tajweedColorsEnabled || rs.tajweedLinedMode,
                    onChanged: (val) async {
                      if (!val && rs.tajweedLinedMode) {
                        await notifier.setTajweedLinedMode(false);
                      }
                      await notifier.setTajweedColorsEnabled(val);
                    },
                  ),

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

                  const SizedBox(height: 8),
                  // أزرار وصول سريع للقراء وكتاب التجويد والتسميع الصوتي
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          showReciterManagerSheet(
                            context: this.context,
                            dataset: dataset,
                            currentSurahNumber: _currentSurah,
                          );
                        },
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: const Text('القراء (٢١)'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          this.context.push('/tajweed-book');
                        },
                        icon: const Icon(Icons.school_rounded, size: 18),
                        label: const Text('كتاب التجويد'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          this.context.push(
                            '/hifz-recitation?page=$_currentPage&surah=$_currentSurah',
                          );
                        },
                        icon: const Icon(Icons.mic_rounded, size: 18),
                        label: const Text('التسميع الصوتي'),
                      ),
                    ],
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
    final audioState = ref.watch(quranAudioProvider);
    final preset = rs.themePreset;

    // تحميل مصفوفة أحكام التجويد محلياً فقط عند تفعيل ألوان التجويد أو الوضع المخطّط
    final needTajweed = rs.tajweedColorsEnabled || rs.tajweedLinedMode;
    final tajweedMatrix = needTajweed
        ? ref.watch(quranTajweedMatrixProvider).asData?.value
        : null;

    // مزامنة التلاوة الصوتية مع تظليل الآية وتقليب الصفحة تلقائياً
    ref.listen<QuranAudioState>(quranAudioProvider, (prev, next) {
      final dataset = ref.read(quranDatasetProvider).asData?.value;
      if (dataset == null) return;
      final nextKey = next.activeAyahKey;
      if (nextKey != null && nextKey != prev?.activeAyahKey) {
        final s = next.currentSurah;
        final a = next.currentAyah;
        if (s != null && a != null) {
          final ayah = dataset.ayahByKey(s, a);
          if (ayah != null) {
            setState(() {
              _highlightedAyahKey = nextKey;
              _currentSurah = s;
            });
            if (rs.readingMode == MushafReadingMode.paged604 &&
                ayah.page != _currentPage &&
                _pageController.hasClients) {
              setState(() => _currentPage = ayah.page);
              _pageController.animateToPage(
                ayah.page - 1,
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
              );
            }
          }
        }
      } else if (next.currentSurah != null &&
          next.currentAyah == null &&
          next.currentSurah != prev?.currentSurah) {
        // قارئ سورة كاملة (إسلام صبحي / محمد اللحيدان)
        final targetSurah = dataset.surahByNumber(next.currentSurah!);
        if (rs.readingMode == MushafReadingMode.continuousSurah) {
          setState(() => _currentSurah = targetSurah.number);
        }
      }
    });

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
        // التحقق الدقيق من تطابق الصفحة مع الآية المطلوبة في البحث (خاصة عند تمرير surah+ayah)
        if (!_resolvedInitialAyah &&
            widget.initialSurah != null &&
            widget.initialAyah != null) {
          _resolvedInitialAyah = true;
          final exact = dataset.ayahByKey(
            widget.initialSurah!,
            widget.initialAyah!,
          );
          if (exact != null && exact.page != _currentPage) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _jumpToExactAyah(
                dataset,
                page: exact.page,
                surahNumber: exact.surahNumber,
                ayahNumber: exact.ayahNumber,
              );
            });
          }
        }

        // تحديد السورة والجزء الحاليين لشريط العنوان
        final currentAyahs = rs.readingMode == MushafReadingMode.paged604
            ? dataset.ayahsOnPage(_currentPage)
            : dataset.surahByNumber(_currentSurah).ayahs;
        final activeSurah = currentAyahs.isNotEmpty
            ? dataset.surahByNumber(currentAyahs.first.surahNumber)
            : dataset.surahByNumber(_currentSurah);
        final activeFirstAyah =
            currentAyahs.isNotEmpty ? currentAyahs.first.ayahNumber : 1;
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
          backgroundColor: rs.tajweedLinedMode &&
                  preset == MushafThemePreset.dark &&
                  rs.readingMode == MushafReadingMode.paged604
              ? const Color(0xFF000000)
              : preset.backgroundColor,
          appBar: _immersive
              ? null
              : AppBar(
                  toolbarHeight: isLandscape ? 48 : 56,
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
                    // بحث سريع داخل المصحف (صفحة / سورة / آية)
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'بحث سريع في المصحف',
                      onPressed: () => _showInMushafSearchSheet(dataset),
                      icon: const Icon(Icons.search_rounded, size: 20),
                    ),
                    // تبديل سريع لألوان التجويد
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: rs.tajweedColorsEnabled
                          ? 'إيقاف ألوان التجويد'
                          : 'تفعيل ألوان التجويد',
                      onPressed: () => ref
                          .read(quranReaderSettingsProvider.notifier)
                          .setTajweedColorsEnabled(!rs.tajweedColorsEnabled),
                      icon: Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: (rs.tajweedColorsEnabled || rs.tajweedLinedMode)
                            ? preset.accentColor
                            : null,
                      ),
                    ),
                    // تدوير أفقي/عمودي
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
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
                    // إظهار القائمة السفلية (التلاوة + التمرير التلقائي + التجويد)
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'أدوات المصحف والقراء',
                      onPressed: () =>
                          setState(() => _showBottomDock = !_showBottomDock),
                      icon: Icon(
                        audioState.isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.headphones_rounded,
                        size: 20,
                        color: (audioState.isPlaying || _showBottomDock)
                            ? preset.accentColor
                            : null,
                      ),
                    ),
                    // إعدادات القراءة الشاملة
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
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
              // جسم المصحف الرئيسي مع التقاط اللمسة الواحدة والتحريك اليدوي أثناء التمرير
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
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _handleScrollNotification,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _handleCanvasSingleTap,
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

                                    // 1. وضع مصحف التجويد المخطّط المكبّر (المطابق لصورة المستخدم)
                                    if (rs.tajweedLinedMode &&
                                        !rs.hifzPeekMode) {
                                      return TajweedLinedPageView(
                                        dataset: dataset,
                                        pageNumber: page,
                                        tajweedMatrix: tajweedMatrix,
                                        scrollController:
                                            _controllerForPage(page),
                                        themePreset: preset,
                                        fontSize: rs.fontSize,
                                        bookmarks: bookmarks,
                                        highlightedKey: _highlightedAyahKey,
                                        onAyahLongPress: (ayah) =>
                                            _openAyahSheet(dataset, ayah),
                                      );
                                    }

                                    // 2. وضع المصحف الورقي (15 سطراً) مع خيار ألوان التجويد
                                    final pageLayout =
                                        dataset.layoutForPage(page);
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
                                        tajweedMatrix: rs.tajweedColorsEnabled
                                            ? tajweedMatrix
                                            : null,
                                        useLongPressForAyah: true,
                                        onCanvasTap: _handleCanvasSingleTap,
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

                                    // 3. وضع الخط المكبّر المريح أو مراجعة الحفظ
                                    return _MushafSinglePageView(
                                      dataset: dataset,
                                      pageNumber: page,
                                      scrollController:
                                          _controllerForPage(page),
                                      readerSettings: rs,
                                      tajweedMatrix: rs.tajweedColorsEnabled
                                          ? tajweedMatrix
                                          : null,
                                      useArabicDigits: useArabicDigits,
                                      bookmarks: bookmarks,
                                      highlightedKey: _highlightedAyahKey,
                                      revealedHifzKeys: _revealedHifzAyahs,
                                      onRevealHifz: (key) => setState(
                                        () => _revealedHifzAyahs.add(key),
                                      ),
                                      onAyahLongPress: (ayah) =>
                                          _openAyahSheet(dataset, ayah),
                                    );
                                  },
                                )
                              : _ContinuousSurahView(
                                  dataset: dataset,
                                  surah: dataset.surahByNumber(_currentSurah),
                                  scrollController: _continuousScrollController,
                                  readerSettings: rs,
                                  tajweedMatrix: rs.tajweedColorsEnabled
                                      ? tajweedMatrix
                                      : null,
                                  useArabicDigits: useArabicDigits,
                                  bookmarks: bookmarks,
                                  highlightedKey: _highlightedAyahKey,
                                  revealedHifzKeys: _revealedHifzAyahs,
                                  onRevealHifz: (key) => setState(
                                    () => _revealedHifzAyahs.add(key),
                                  ),
                                  onAyahLongPress: (ayah) =>
                                      _openAyahSheet(dataset, ayah),
                                  onNavigateSurah: (nextSurahNum) {
                                    _stopAutoScroll();
                                    final nextSurah =
                                        dataset.surahByNumber(nextSurahNum);
                                    setState(() {
                                      _currentSurah = nextSurah.number;
                                      _currentPage = nextSurah.firstPage;
                                      _highlightedAyahKey = null;
                                    });
                                    if (_continuousScrollController
                                        .hasClients) {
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

              // شريط التمرير التلقائي الذكي (يُوقف/يُستأنف بلمسة واحدة على الشاشة + تحريك حر للصفحة)
              if (_autoScrolling)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: MediaQuery.paddingOf(context).bottom + 12,
                  child: Material(
                    elevation: 6,
                    color: preset.surfaceColor.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: preset.borderColor),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip: _autoScrollPaused
                                    ? 'استئناف التمرير'
                                    : 'إيقاف مؤقت',
                                onPressed: () => setState(
                                  () => _autoScrollPaused = !_autoScrollPaused,
                                ),
                                icon: Icon(
                                  _autoScrollPaused
                                      ? Icons.play_circle_filled_rounded
                                      : Icons.pause_circle_filled_rounded,
                                  color: preset.accentColor,
                                  size: 30,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _autoScrollPaused
                                          ? 'متوقف مؤقتاً — المس الشاشة للاستئناف'
                                          : '${l10n.autoScrollSpeed} ${rs.autoScrollSpeed.toStringAsFixed(1)}× • حرّك الصفحة بحرية',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: preset.textColor,
                                      ),
                                    ),
                                    SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 3,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 7,
                                        ),
                                        overlayShape:
                                            SliderComponentShape.noOverlay,
                                      ),
                                      child: Slider(
                                        value: rs.autoScrollSpeed,
                                        min: 0.5,
                                        max: 3.0,
                                        divisions: 10,
                                        activeColor: preset.accentColor,
                                        onChanged: (val) => ref
                                            .read(
                                              quranReaderSettingsProvider
                                                  .notifier,
                                            )
                                            .setAutoScrollSpeed(val),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'إنهاء التمرير التلقائي',
                                onPressed: _stopAutoScroll,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: preset.mutedTextColor,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // القائمة السفلية التفاعلية (تظهر بلمسة واحدة على المصحف)
              if (_showBottomDock && !_autoScrolling)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MushafBottomDock(
                    preset: preset,
                    readerSettings: rs,
                    audioState: audioState,
                    autoScrolling: _autoScrolling,
                    autoScrollPaused: _autoScrollPaused,
                    onTogglePlayAudio: () {
                      unawaited(
                        ref.read(quranAudioProvider.notifier).togglePlayPause(
                              dataset: dataset,
                              fallbackSurah: activeSurah.number,
                              fallbackAyah: activeFirstAyah,
                            ),
                      );
                    },
                    onStopAudio: () =>
                        unawaited(ref.read(quranAudioProvider.notifier).stop()),
                    onOpenReciterSheet: () {
                      setState(() => _showBottomDock = false);
                      showReciterManagerSheet(
                        context: context,
                        dataset: dataset,
                        currentSurahNumber: activeSurah.number,
                      );
                    },
                    onCycleRepeat: () => unawaited(
                      ref.read(quranAudioProvider.notifier).cycleRepeatMode(),
                    ),
                    onToggleAutoScroll: _toggleAutoScroll,
                    onAutoScrollSpeedChanged: (val) => ref
                        .read(quranReaderSettingsProvider.notifier)
                        .setAutoScrollSpeed(val),
                    onToggleTajweedColors: () => ref
                        .read(quranReaderSettingsProvider.notifier)
                        .setTajweedColorsEnabled(!rs.tajweedColorsEnabled),
                    onToggleTajweedLined: () async {
                      final notifier =
                          ref.read(quranReaderSettingsProvider.notifier);
                      if (rs.readingMode != MushafReadingMode.paged604) {
                        await notifier
                            .setReadingMode(MushafReadingMode.paged604);
                      }
                      await notifier.setTajweedLinedMode(!rs.tajweedLinedMode);
                    },
                    onOpenSearch: () {
                      setState(() => _showBottomDock = false);
                      _showInMushafSearchSheet(dataset);
                    },
                    onOpenTajweedBook: () {
                      setState(() => _showBottomDock = false);
                      context.push('/tajweed-book');
                    },
                    onOpenVoiceHifz: () {
                      setState(() => _showBottomDock = false);
                      context.push(
                        '/hifz-recitation?page=$_currentPage&surah=${activeSurah.number}',
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// نافذة البحث السريع داخل المصحف (رقم صفحة ١-٦٠٤، اسم سورة، أو كلمات أي آية)
class _InMushafQuickSearchSheet extends ConsumerStatefulWidget {
  const _InMushafQuickSearchSheet({
    required this.dataset,
    required this.useArabicDigits,
    required this.onSelectPage,
    required this.onSelectAyah,
  });

  final QuranDataset dataset;
  final bool useArabicDigits;
  final ValueChanged<int> onSelectPage;
  final void Function(QuranSurah surah, QuranAyah ayah) onSelectAyah;

  @override
  ConsumerState<_InMushafQuickSearchSheet> createState() =>
      _InMushafQuickSearchSheetState();
}

class _InMushafQuickSearchSheetState
    extends ConsumerState<_InMushafQuickSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _parsePageNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final rune in trimmed.runes) {
      final ch = String.fromCharCode(rune);
      final idx = arabicDigits.indexOf(ch);
      if (idx != -1) {
        buf.write(idx);
      } else {
        buf.write(ch);
      }
    }
    final numVal = int.tryParse(buf.toString());
    if (numVal != null && numVal >= 1 && numVal <= QuranDataset.totalPages) {
      return numVal;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final repo = ref.watch(quranRepositoryProvider);

    final pageJump = _parsePageNumber(_query);
    final trimmed = _query.trim();
    final normQ = CitiesRepository.normalizeArabic(trimmed.toLowerCase());

    final matchingSurahs = trimmed.isEmpty
        ? const <QuranSurah>[]
        : widget.dataset.surahs
            .where((s) =>
                CitiesRepository.normalizeArabic(s.nameAr.toLowerCase())
                    .contains(normQ) ||
                s.nameEn.toLowerCase().contains(normQ))
            .take(8)
            .toList(growable: false);

    final ayahHits = trimmed.length >= 2 && pageJump == null
        ? repo.search(widget.dataset, trimmed, maxResults: 45)
        : const <QuranSearchHit>[];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'اكتب رقم صفحة (١-٦٠٤) أو اسم سورة أو كلمة من آية...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.clear_rounded),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (pageJump != null)
                  Card(
                    child: ListTile(
                      onTap: () => widget.onSelectPage(pageJump),
                      leading: Icon(Icons.menu_book_rounded, color: primary),
                      title: Text(
                        'الانتقال المباشر إلى صفحة ${ArabicFormatters.formatInt(pageJump, useArabicDigits: widget.useArabicDigits)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                if (matchingSurahs.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'السور (${matchingSurahs.length})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  for (final surah in matchingSurahs)
                    ListTile(
                      dense: true,
                      onTap: () => widget.onSelectAyah(surah, surah.ayahs.first),
                      leading: Icon(Icons.auto_stories_rounded, color: primary),
                      title: Text(
                        surah.nameAr,
                        style: const TextStyle(
                          fontFamily: 'KfgqpcHafs',
                          fontSize: 18,
                        ),
                      ),
                      trailing: Text(
                        'ص ${ArabicFormatters.formatInt(surah.firstPage, useArabicDigits: widget.useArabicDigits)}',
                        style: TextStyle(
                          color: primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Divider(),
                ],
                if (ayahHits.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'الآيات المطابقة (${ayahHits.length})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  for (final hit in ayahHits)
                    ListTile(
                      onTap: () => widget.onSelectAyah(hit.surah, hit.ayah),
                      title: Text(
                        hit.ayah.uthmaniText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'KfgqpcHafs',
                          fontSize: 18,
                          height: 1.7,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${hit.surah.nameAr} • آية ${ArabicFormatters.formatInt(hit.ayah.ayahNumber, useArabicDigits: widget.useArabicDigits)} • صفحة ${ArabicFormatters.formatInt(hit.ayah.page, useArabicDigits: widget.useArabicDigits)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
                if (trimmed.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Center(
                      child: Text(
                        'ابحث بأي كلمة قرآنية بدون تشكيل أو أدخل رقم الصفحة للانتقال الفوري.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ),
                  )
                else if (pageJump == null &&
                    matchingSurahs.isEmpty &&
                    ayahHits.isEmpty &&
                    trimmed.length >= 2)
                  const Padding(
                    padding: EdgeInsets.only(top: 28),
                    child: Center(child: Text('لا توجد نتائج مطابقة لبحثك.')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// عرض صفحة واحدة من صفحات مصحف المدينة الـ 604 (وضع الخط المكبّر المريح)
class _MushafSinglePageView extends StatefulWidget {
  const _MushafSinglePageView({
    required this.dataset,
    required this.pageNumber,
    required this.scrollController,
    required this.readerSettings,
    required this.tajweedMatrix,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.revealedHifzKeys,
    required this.onRevealHifz,
    required this.onAyahLongPress,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahLongPress;

  @override
  State<_MushafSinglePageView> createState() => _MushafSinglePageViewState();
}

class _MushafSinglePageViewState extends State<_MushafSinglePageView> {
  final GlobalKey _highlightedChunkKey = GlobalKey();
  String? _lastScrolledKey;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToHighlighted();
  }

  @override
  void didUpdateWidget(covariant _MushafSinglePageView oldWidget) {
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
      final ctx = _highlightedChunkKey.currentContext;
      if (ctx != null) {
        _lastScrolledKey = target;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.readerSettings.themePreset;
    final ayahs = widget.dataset.ayahsOnPage(widget.pageNumber);

    final sections =
        <({QuranSurah surah, List<QuranAyah> ayahs, bool isStart})>[];
    for (final ayah in ayahs) {
      if (sections.isEmpty || sections.last.surah.number != ayah.surahNumber) {
        sections.add((
          surah: widget.dataset.surahByNumber(ayah.surahNumber),
          ayahs: [ayah],
          isStart: ayah.ayahNumber == 1,
        ));
      } else {
        sections.last.ayahs.add(ayah);
      }
    }

    final pageStr = ArabicFormatters.formatInt(
      widget.pageNumber,
      useArabicDigits: widget.useArabicDigits,
    );

    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(
        isLandscape ? 28 : 16,
        12,
        isLandscape ? 28 : 16,
        104,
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
                      useArabicDigits: widget.useArabicDigits,
                      fontSize: widget.readerSettings.fontSize,
                    ),
                  if (widget.readerSettings.hifzPeekMode)
                    _HifzAyahList(
                      ayahs: section.ayahs,
                      readerSettings: widget.readerSettings,
                      revealedKeys: widget.revealedHifzKeys,
                      onReveal: widget.onRevealHifz,
                      onLongPress: widget.onAyahLongPress,
                    )
                  else
                    for (final chunk in _chunkAyahs(section.ayahs, 5))
                      SizedBox(
                        key: chunk.any((a) => a.key == widget.highlightedKey)
                            ? _highlightedChunkKey
                            : null,
                        width: double.infinity,
                        child: _FlowingAyahParagraph(
                          ayahs: chunk,
                          readerSettings: widget.readerSettings,
                          tajweedMatrix: widget.tajweedMatrix,
                          bookmarks: widget.bookmarks,
                          highlightedKey: widget.highlightedKey,
                          onAyahLongPress: widget.onAyahLongPress,
                        ),
                      ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 5,
                  ),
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

/// عرض السورة كاملة بشكل متصل مع التمرير التلقائي الدقيق لموضع الآية المبحوث عنها
class _ContinuousSurahView extends StatefulWidget {
  const _ContinuousSurahView({
    required this.dataset,
    required this.surah,
    required this.scrollController,
    required this.readerSettings,
    required this.tajweedMatrix,
    required this.useArabicDigits,
    required this.bookmarks,
    required this.highlightedKey,
    required this.revealedHifzKeys,
    required this.onRevealHifz,
    required this.onAyahLongPress,
    required this.onNavigateSurah,
  });

  final QuranDataset dataset;
  final QuranSurah surah;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final ValueChanged<int> onNavigateSurah;

  @override
  State<_ContinuousSurahView> createState() => _ContinuousSurahViewState();
}

class _ContinuousSurahViewState extends State<_ContinuousSurahView> {
  final GlobalKey _highlightedChunkKey = GlobalKey();
  String? _lastScrolledKey;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToHighlighted();
  }

  @override
  void didUpdateWidget(covariant _ContinuousSurahView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightedKey != widget.highlightedKey ||
        oldWidget.surah.number != widget.surah.number) {
      _scheduleScrollToHighlighted();
    }
  }

  void _scheduleScrollToHighlighted() {
    final target = widget.highlightedKey;
    if (target == null || target == _lastScrolledKey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _highlightedChunkKey.currentContext;
      if (ctx != null) {
        _lastScrolledKey = target;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.22,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.readerSettings.themePreset;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final chunks = _chunkAyahs(widget.surah.ayahs, 5);

    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(
        isLandscape ? 28 : 16,
        12,
        isLandscape ? 28 : 16,
        112,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            children: [
              SurahHeaderOrnament(
                surah: widget.surah,
                themePreset: preset,
                useArabicDigits: widget.useArabicDigits,
                fontSize: widget.readerSettings.fontSize,
              ),
              if (widget.readerSettings.hifzPeekMode)
                _HifzAyahList(
                  ayahs: widget.surah.ayahs,
                  readerSettings: widget.readerSettings,
                  revealedKeys: widget.revealedHifzKeys,
                  onReveal: widget.onRevealHifz,
                  onLongPress: widget.onAyahLongPress,
                )
              else
                for (final chunk in chunks)
                  SizedBox(
                    key: chunk.any((a) => a.key == widget.highlightedKey)
                        ? _highlightedChunkKey
                        : null,
                    width: double.infinity,
                    child: _FlowingAyahParagraph(
                      ayahs: chunk,
                      readerSettings: widget.readerSettings,
                      tajweedMatrix: widget.tajweedMatrix,
                      bookmarks: widget.bookmarks,
                      highlightedKey: widget.highlightedKey,
                      onAyahLongPress: widget.onAyahLongPress,
                    ),
                  ),
              const SizedBox(height: 22),
              Row(
                children: [
                  if (widget.surah.number > 1)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            widget.onNavigateSurah(widget.surah.number - 1),
                        icon: const Icon(Icons.chevron_left_rounded),
                        label: Text(
                          widget.dataset
                              .surahByNumber(widget.surah.number - 1)
                              .nameAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  if (widget.surah.number > 1 &&
                      widget.surah.number < QuranDataset.totalSurahs)
                    const SizedBox(width: 10),
                  if (widget.surah.number < QuranDataset.totalSurahs)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            widget.onNavigateSurah(widget.surah.number + 1),
                        icon: const Icon(Icons.chevron_right_rounded),
                        label: Text(
                          widget.dataset
                              .surahByNumber(widget.surah.number + 1)
                              .nameAr,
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

List<List<QuranAyah>> _chunkAyahs(List<QuranAyah> source, int size) {
  final result = <List<QuranAyah>>[];
  for (int i = 0; i < source.length; i += size) {
    final end = (i + size) > source.length ? source.length : i + size;
    result.add(source.sublist(i, end));
  }
  return result;
}

/// فقرة آيات عثمانية متصلة تدعم ألوان التجويد والضغط المطوّل لفتح التفسير والتلاوة
/// مع ترك اللمسة الواحدة حرة لإظهار القائمة السفلية أو إيقاف/استئناف التمرير التلقائي
class _FlowingAyahParagraph extends StatefulWidget {
  const _FlowingAyahParagraph({
    required this.ayahs,
    required this.readerSettings,
    required this.tajweedMatrix,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onAyahLongPress,
  });

  final List<QuranAyah> ayahs;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final ValueChanged<QuranAyah> onAyahLongPress;

  @override
  State<_FlowingAyahParagraph> createState() => _FlowingAyahParagraphState();
}

class _FlowingAyahParagraphState extends State<_FlowingAyahParagraph> {
  final List<LongPressGestureRecognizer> _recognizers = [];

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
        LongPressGestureRecognizer()
          ..onLongPress = () => widget.onAyahLongPress(ayah),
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
    final isDark = preset == MushafThemePreset.dark;
    final bookmarkedKeys = widget.bookmarks.map((b) => b.key).toSet();

    final spans = <InlineSpan>[];
    for (int i = 0; i < widget.ayahs.length; i++) {
      final ayah = widget.ayahs[i];
      final bg = widget.highlightedKey == ayah.key
          ? preset.accentColor.withValues(alpha: 0.24)
          : (bookmarkedKeys.contains(ayah.key)
              ? AppColors.gold.withValues(alpha: 0.16)
              : null);

      String? tajweedMarkup;
      final matrix = widget.tajweedMatrix;
      if (matrix != null &&
          ayah.surahNumber - 1 >= 0 &&
          ayah.surahNumber - 1 < matrix.length) {
        final sList = matrix[ayah.surahNumber - 1];
        if (ayah.ayahNumber - 1 >= 0 && ayah.ayahNumber - 1 < sList.length) {
          tajweedMarkup = sList[ayah.ayahNumber - 1];
        }
      }

      if (tajweedMarkup != null && tajweedMarkup.isNotEmpty) {
        spans.addAll(
          TajweedParser.buildSpans(
            TajweedParser.parse(tajweedMarkup),
            defaultColor: preset.textColor,
            isDark: isDark,
            backgroundColor: bg,
            recognizer: _recognizers[i],
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: ayah.uthmaniText,
            recognizer: _recognizers[i],
            style: TextStyle(backgroundColor: bg),
          ),
        );
      }

      spans.add(
        TextSpan(
          text:
              '${ayah.hasSajdah ? ' ۩' : ''} ${ArabicFormatters.formatInt(ayah.ayahNumber, useArabicDigits: true)} ',
          recognizer: _recognizers[i],
          style: TextStyle(
            fontFamily: 'KfgqpcHafs',
            fontFamilyFallback: const ['AmiriQuran'],
            fontSize: widget.readerSettings.fontSize,
            color: bookmarkedKeys.contains(ayah.key)
                ? AppColors.gold
                : preset.accentColor,
            backgroundColor: bg,
          ),
        ),
      );
    }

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
        children: spans,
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
