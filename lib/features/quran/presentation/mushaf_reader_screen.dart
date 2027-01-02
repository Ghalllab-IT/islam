import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/tajweed_parser.dart';
import 'package:islam/features/quran/presentation/madinah_mushaf_provider.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/ayah_detail_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/gharib_word_popover.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_1405_continuous_view.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_1405_page_view.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_download_manager_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_paper_page_view.dart';
import 'package:islam/features/quran/presentation/widgets/mushaf_bottom_dock.dart';
import 'package:islam/features/quran/presentation/widgets/reciter_manager_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/surah_header_ornament.dart';
import 'package:islam/features/quran/presentation/widgets/tajweed_lined_page_view.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// قارئ المصحف الشريف المتكامل:
/// - مصحف المدينة النبوية الأصلي (طبعة 1405هـ — 604 صفحات مصوّرة عالية الدقة مع تظليل دقيق للآيات)
/// - وضع «مصحف التجويد الملوّن» المخطّط المكبّر بمفتاح ألوان تفاعلي
/// - وضع «المصحف النصّي المرن» القابل للتكبير والقراءة المتصلة بالسورة
/// - تفسير الكلمات الغريبة بلمسة واحدة (السراج في بيان غريب القرآن)
/// - قائمة سفلية تظهر بلمسة واحدة: التمرير التلقائي المتواصل لصفحات مصحف المدينة (VSync 120Hz) + القراء الـ 21 + البحث + التسميع الصوتي
/// - ضغط مطوّل على أي آية للتفسير (9 تفاسير) والتلاوة (آية فقط أو مستمر) والحفظ والمشاركة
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

class _MushafReaderScreenState extends ConsumerState<MushafReaderScreen>
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  final ScrollController _continuousScrollController = ScrollController();
  final ScrollController _madinahContinuousController = ScrollController();
  final Map<int, ScrollController> _pagedScrollControllers = {};

  late int _currentPage;
  late int _currentSurah;
  bool _immersive = false;
  bool _showBottomDock = false;
  bool _isPageZoomed = false;
  int _lastGharibTapMs = 0;
  int? _visibleContinuousAyahNumber;

  // محرك التمرير التلقائي المتزامن مع VSync الشاشة (60 / 90 / 120 هرتز) + اختفاء شريط السرعة بعد 5 ثوانٍ
  bool _autoScrolling = false;
  bool _autoScrollPaused = false;
  bool _autoScrollBarVisible = true;
  bool _userDraggingScroll = false;
  double _paperAutoScrollElapsedSec = 0.0;
  Ticker? _autoScrollTicker;
  Duration? _lastAutoScrollElapsed;
  Timer? _resumeAfterDragTimer;
  Timer? _autoHideSpeedBarTimer;

  bool _isMadinahContinuousActive(QuranReaderSettings rs) =>
      rs.isAuthenticMadinahActive &&
      rs.readingMode == MushafReadingMode.paged604 &&
      _autoScrolling;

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
    _autoScrollTicker = createTicker(_onAutoScrollTick);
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
    _autoScrollTicker?.dispose();
    _resumeAfterDragTimer?.cancel();
    _autoHideSpeedBarTimer?.cancel();
    _pageController.dispose();
    _continuousScrollController.dispose();
    _madinahContinuousController.dispose();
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

  void _scheduleAutoHideSpeedBar() {
    _autoHideSpeedBarTimer?.cancel();
    if (!_autoScrolling || _autoScrollPaused) return;
    _autoHideSpeedBarTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || !_autoScrolling || _autoScrollPaused) return;
      if (_autoScrollBarVisible) {
        setState(() => _autoScrollBarVisible = false);
      }
    });
  }

  void _revealSpeedBarTemporarily() {
    if (!_autoScrolling) return;
    setState(() => _autoScrollBarVisible = true);
    _scheduleAutoHideSpeedBar();
  }

  void _toggleAutoScrollPause() {
    if (!_autoScrolling) return;
    final nextPaused = !_autoScrollPaused;
    _lastAutoScrollElapsed = null;
    if (nextPaused) {
      _autoHideSpeedBarTimer?.cancel();
      setState(() {
        _autoScrollPaused = true;
        _autoScrollBarVisible = true;
      });
    } else {
      setState(() {
        _autoScrollPaused = false;
        _autoScrollBarVisible = true;
      });
      _scheduleAutoHideSpeedBar();
    }
  }

  void _startAutoScroll() {
    _resumeAfterDragTimer?.cancel();
    _autoHideSpeedBarTimer?.cancel();
    _paperAutoScrollElapsedSec = 0.0;
    _lastAutoScrollElapsed = null;
    setState(() {
      _autoScrolling = true;
      _autoScrollPaused = false;
      _autoScrollBarVisible = true;
      _userDraggingScroll = false;
      _showBottomDock = false;
      _isPageZoomed = false;
    });
    if (_autoScrollTicker != null && !_autoScrollTicker!.isActive) {
      _autoScrollTicker!.start();
    }
    _scheduleAutoHideSpeedBar();
  }

  void _onAutoScrollTick(Duration elapsed) {
    if (!mounted || !_autoScrolling) {
      _stopAutoScroll();
      return;
    }

    final prev = _lastAutoScrollElapsed;
    _lastAutoScrollElapsed = elapsed;
    if (prev == null) return;

    if (_autoScrollPaused || _userDraggingScroll) {
      return;
    }

    // حساب فرق الزمن بدقة الميكروثانية (مقيّد بـ 50ms لمنع أي قفزة بعد التوقف)
    final dt = ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    if (dt <= 0) return;

    final readerSettings = ref.read(quranReaderSettingsProvider);
    // سرعة ناعمة متزامنة 1:1 مع تردد الشاشة (60 / 90 / 120Hz)
    final stepPx = readerSettings.autoScrollSpeed * 36.0 * dt;

    final madinahContinuous = _isMadinahContinuousActive(readerSettings);
    final controller = madinahContinuous
        ? _madinahContinuousController
        : (readerSettings.readingMode == MushafReadingMode.continuousSurah
            ? _continuousScrollController
            : _controllerForPage(_currentPage));

    if (!controller.hasClients ||
        controller.position.maxScrollExtent <= 0.5) {
      // في وضع المصحف الورقي العمودي النصّي (بدون تمرير داخلي): تقليب الصفحات تلقائياً ببطء مريح
      if (!madinahContinuous &&
          readerSettings.readingMode == MushafReadingMode.paged604 &&
          readerSettings.usePaperMushafLayout &&
          !readerSettings.tajweedLinedMode &&
          !_isPageZoomed) {
        _paperAutoScrollElapsedSec += dt;
        final secondsPerPage =
            (18.0 / readerSettings.autoScrollSpeed).clamp(4.0, 42.0);
        if (_paperAutoScrollElapsedSec >= secondsPerPage) {
          _paperAutoScrollElapsedSec = 0.0;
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

    final position = controller.position;
    final maxExtent = position.maxScrollExtent;
    final nextOffset = position.pixels + stepPx;

    if (nextOffset >= maxExtent) {
      if (!madinahContinuous &&
          readerSettings.readingMode == MushafReadingMode.paged604 &&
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
  }

  void _stopAutoScroll() {
    if (_autoScrollTicker != null && _autoScrollTicker!.isActive) {
      _autoScrollTicker!.stop();
    }
    _lastAutoScrollElapsed = null;
    _resumeAfterDragTimer?.cancel();
    _resumeAfterDragTimer = null;
    _autoHideSpeedBarTimer?.cancel();
    _autoHideSpeedBarTimer = null;
    _paperAutoScrollElapsedSec = 0.0;
    _userDraggingScroll = false;
    final wasAutoScrolling = _autoScrolling;
    if (mounted && (_autoScrolling || _autoScrollPaused)) {
      setState(() {
        _autoScrolling = false;
        _autoScrollPaused = false;
        _autoScrollBarVisible = true;
      });
      if (wasAutoScrolling) {
        final targetPageIndex = (_currentPage - 1).clamp(
          0,
          QuranDataset.totalPages - 1,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(targetPageIndex);
          }
        });
      }
    }
  }

  /// التعامل مع تحريك الصفحة باليد أثناء التمرير التلقائي دون إيقافه:
  /// يتوقف المحرك لحظياً أثناء لمس المستخدم ثم يواصل بسلاسة من الموضع الجديد
  bool _handleScrollNotification(ScrollNotification notification) {
    if (!_autoScrolling || notification is ScrollUpdateNotification) {
      return false;
    }

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _resumeAfterDragTimer?.cancel();
      _userDraggingScroll = true;
      _paperAutoScrollElapsedSec = 0.0;
    } else if (notification is UserScrollNotification) {
      if (notification.direction != ScrollDirection.idle) {
        _resumeAfterDragTimer?.cancel();
        _userDraggingScroll = true;
        _paperAutoScrollElapsedSec = 0.0;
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
      _lastAutoScrollElapsed = null;
      _userDraggingScroll = false;
    });
  }

  /// اللمسة الواحدة على جسم المصحف:
  /// - أثناء التمرير التلقائي: إيقاف مؤقت وإظهار شريط التحكم بلمسة، واستئناف وإخفاء تلقائي بعد 5 ثوانٍ باللمسة التالية
  /// - في القراءة العادية: إظهار/إخفاء القائمة السفلية السريعة
  void _handleCanvasSingleTap() {
    if (DateTime.now().millisecondsSinceEpoch - _lastGharibTapMs < 260) {
      return;
    }
    if (_autoScrolling) {
      _toggleAutoScrollPause();
      return;
    }
    setState(() => _showBottomDock = !_showBottomDock);
  }

  void _openGharibPopover(
    QuranDataset dataset,
    QuranAyah ayah,
    GharibEntry entry,
    Offset? globalPos,
  ) {
    _lastGharibTapMs = DateTime.now().millisecondsSinceEpoch;
    _stopAutoScroll();
    final surah = dataset.surahByNumber(ayah.surahNumber);
    final preset = ref.read(quranReaderSettingsProvider).themePreset;
    showGharibWordPopover(
      context: context,
      tapGlobalPosition: globalPos,
      entry: entry,
      preset: preset,
      surah: surah,
      ayah: ayah,
      onOpenAyahTafsir: () => _openAyahSheet(dataset, ayah),
      onListenSingleAyah: () {
        unawaited(
          ref.read(quranAudioProvider.notifier).playSingleAyah(
                dataset: dataset,
                surahNumber: surah.number,
                ayahNumber: ayah.ayahNumber,
              ),
        );
        if (mounted) setState(() => _showBottomDock = true);
      },
    );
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
      _visibleContinuousAyahNumber = ayahNumber;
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
      onPlaySingleAyah: () {
        unawaited(
          ref.read(quranAudioProvider.notifier).playSingleAyah(
                dataset: dataset,
                surahNumber: surah.number,
                ayahNumber: ayah.ayahNumber,
              ),
        );
        if (mounted) setState(() => _showBottomDock = true);
      },
      onPlayFromAyah: () {
        unawaited(
          ref.read(quranAudioProvider.notifier).playFrom(
                dataset: dataset,
                surahNumber: surah.number,
                ayahNumber: ayah.ayahNumber,
                scope: QuranPlaybackScope.continuous,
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

  static const _kMadinahFullPromptKey = 'madinah_full_download_prompted_v1';

  Future<void> _maybePromptMadinahFullDownload() async {
    if (!mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_kMadinahFullPromptKey) == true) return;
    final mushafState = ref.read(madinahMushafProvider);
    if (mushafState.isComplete || mushafState.isBulkDownloading) return;

    await prefs.setBool(_kMadinahFullPromptKey, true);
    if (!mounted) return;

    final startFull = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.download_for_offline_rounded,
          color: AppColors.emerald,
          size: 32,
        ),
        title: const Text(
          'تحميل مصحف المدينة كاملاً؟',
          textAlign: TextAlign.center,
        ),
        content: const Text(
          'يمكنك تحميل صفحات مصحف المدينة النبوية الـ 604 دفعة واحدة الآن (~35.6 م.ب فقط) للقراءة السريعة بدون إنترنت وبقابلية الاستئناف عند الانقطاع، أو التصفح فوراً صفحة بصفحة.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('قراءة فورية صفحة بصفحة'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('تحميل الكامل (35.6 م.ب)'),
          ),
        ],
      ),
    );

    if (startFull == true && mounted) {
      unawaited(
        ref.read(madinahMushafProvider.notifier).startOrResumeFullDownload(),
      );
      unawaited(showMadinahDownloadManagerSheet(context));
    }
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
          final mushafState = ref.watch(madinahMushafProvider);
          final isMadinah = rs.mushafEdition == MushafEdition.madinah1405;
          final isPaperActive =
              rs.readingMode == MushafReadingMode.paged604 &&
              !rs.hifzPeekMode &&
              (isMadinah ||
                  (rs.mushafEdition == MushafEdition.flexibleText &&
                      rs.usePaperMushafLayout &&
                      !rs.tajweedLinedMode));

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
                  const SizedBox(height: 12),

                  // 1. اختيار المصحف (مصحف المدينة 1405هـ / مصحف التجويد الملوّن / المصحف النصّي المرن)
                  const Text(
                    'اختيار المصحف',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _MushafEditionCard(
                          icon: Icons.menu_book_rounded,
                          title: 'مصحف المدينة',
                          subtitle: 'طبعة ١٤٠٥هـ',
                          selected: rs.mushafEdition == MushafEdition.madinah1405,
                          accentColor: rs.themePreset.accentColor,
                          onTap: () async {
                            final wasMadinah =
                                rs.mushafEdition == MushafEdition.madinah1405;
                            _stopAutoScroll();
                            setState(() => _isPageZoomed = false);
                            await notifier
                                .setMushafEdition(MushafEdition.madinah1405);
                            if (!wasMadinah && context.mounted) {
                              final prefs = ref.read(sharedPreferencesProvider);
                              final alreadyPrompted =
                                  prefs.getBool(_kMadinahFullPromptKey) == true;
                              final st = ref.read(madinahMushafProvider);
                              if (!alreadyPrompted &&
                                  !st.isComplete &&
                                  !st.isBulkDownloading) {
                                Navigator.of(context).pop();
                                unawaited(_maybePromptMadinahFullDownload());
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MushafEditionCard(
                          icon: Icons.palette_rounded,
                          title: 'التجويد الملوّن',
                          subtitle: 'أحكام ملوّنة',
                          selected:
                              rs.mushafEdition == MushafEdition.tajweedColored,
                          accentColor: rs.themePreset.accentColor,
                          onTap: () async {
                            _stopAutoScroll();
                            setState(() => _isPageZoomed = false);
                            await notifier.setMushafEdition(
                              MushafEdition.tajweedColored,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MushafEditionCard(
                          icon: Icons.format_size_rounded,
                          title: 'النصّي المرن',
                          subtitle: 'خط قابل للتكبير',
                          selected:
                              rs.mushafEdition == MushafEdition.flexibleText,
                          accentColor: rs.themePreset.accentColor,
                          onTap: () async {
                            _stopAutoScroll();
                            setState(() => _isPageZoomed = false);
                            await notifier
                                .setMushafEdition(MushafEdition.flexibleText);
                          },
                        ),
                      ),
                    ],
                  ),

                  // بطاقة حالة وتحميل صفحات مصحف المدينة النبوية (604 صفحة)
                  if (isMadinah) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () {
                        Navigator.of(context).pop();
                        showMadinahDownloadManagerSheet(this.context);
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: rs.themePreset.accentColor
                              .withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: rs.themePreset.accentColor
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              mushafState.isComplete
                                  ? Icons.offline_pin_rounded
                                  : Icons.download_for_offline_rounded,
                              size: 20,
                              color: rs.themePreset.accentColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mushafState.isComplete
                                        ? 'مصحف المدينة جاهز بالكامل بدون إنترنت'
                                        : 'تحميل مصحف المدينة للقراءة بدون إنترنت',
                                    style: const TextStyle(
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'محفوظ ${mushafState.downloadedCount} / 604 صفحة (${mushafState.diskSizeLabel})',
                                    style: TextStyle(
                                      fontSize: 11.2,
                                      color: rs.themePreset.mutedTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: rs.themePreset.accentColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // نمط العرض (604 صفحة مقابل السورة المتصلة) — للمصحف النصّي المرن
                  if (rs.mushafEdition == MushafEdition.flexibleText) ...[
                    const SizedBox(height: 12),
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
                  ],
                  const SizedBox(height: 14),

                  // وضع الألوان القرائية (ورقي دافئ / نهاري / ليلي)
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<MushafThemePreset>(
                      segments: [
                        ButtonSegment(
                          value: MushafThemePreset.sepia,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(l10n.mushafThemeSepia, maxLines: 1),
                          ),
                        ),
                        ButtonSegment(
                          value: MushafThemePreset.light,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(l10n.mushafThemeLight, maxLines: 1),
                          ),
                        ),
                        ButtonSegment(
                          value: MushafThemePreset.dark,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(l10n.mushafThemeDark, maxLines: 1),
                          ),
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
                              'كبّر بإصبعين حتى ٣× أو انقر مرتين للتكبير، والمس الشاشة مرة واحدة للقائمة السفلية والتمرير التلقائي، واضغط مطوّلاً على أي آية للتفسير والتلاوة.',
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

                  // تلوين أحكام التجويد (للوضع الملوّن والنصّي)
                  if (!isMadinah)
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

                  // تفسير الكلمات الغريبة بلمسة واحدة (السراج في بيان غريب القرآن)
                  if (!isMadinah)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'تفسير الكلمات الغريبة (السراج)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'تمييز الكلمات الغريبة وعرض معناها المختصر بلمسة واحدة بدون إنترنت',
                      ),
                      value: rs.showGharibWords,
                      onChanged: notifier.setShowGharibWords,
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
                            onJumpToSurah: (surahNum) {
                              final target = dataset.surahByNumber(surahNum);
                              _jumpToExactAyah(
                                dataset,
                                page: target.ayahs.first.page,
                                surahNumber: target.number,
                                ayahNumber: 1,
                              );
                            },
                          );
                        },
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: const Text('القراء (٢٤)'),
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
    final gharibDataset = rs.showGharibWords
        ? ref.watch(quranGharibProvider).asData?.value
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
        // التحقق الدقيق من تطابق الصفحة والسورة عند الدخول من البحث أو الختمة أو آخر قراءة
        if (!_resolvedInitialAyah) {
          _resolvedInitialAyah = true;
          if (widget.initialSurah != null && widget.initialAyah != null) {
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
          } else if (widget.initialSurah == null && _currentPage > 1) {
            final pageAyahs = dataset.ayahsOnPage(_currentPage);
            if (pageAyahs.isNotEmpty) {
              final targetSurah = pageAyahs.first.surahNumber;
              if (targetSurah != _currentSurah) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  setState(() {
                    _currentSurah = targetSurah;
                    _highlightedAyahKey = pageAyahs.first.key;
                  });
                });
              }
            }
          }
        }

        // تحديد السورة والجزء الحاليين لشريط العنوان
        final currentAyahs = rs.readingMode == MushafReadingMode.paged604
            ? dataset.ayahsOnPage(_currentPage)
            : dataset.surahByNumber(_currentSurah).ayahs;
        final activeSurah = currentAyahs.isNotEmpty
            ? dataset.surahByNumber(currentAyahs.first.surahNumber)
            : dataset.surahByNumber(_currentSurah);
        final activeFirstAyah = rs.readingMode == MushafReadingMode.continuousSurah
            ? (_visibleContinuousAyahNumber ??
                (currentAyahs.isNotEmpty ? currentAyahs.first.ayahNumber : 1))
            : (currentAyahs.isNotEmpty ? currentAyahs.first.ayahNumber : 1);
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

        final compactActionStyle = IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: const Size(36, 40),
          padding: EdgeInsets.zero,
        );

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
                  leadingWidth: 44,
                  titleSpacing: 0,
                  centerTitle: false,
                  backgroundColor: preset.surfaceColor,
                  foregroundColor: preset.textColor,
                  title: isLandscape
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                activeSurah.uiNameAr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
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
                              activeSurah.uiNameAr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                                color: preset.textColor,
                              ),
                            ),
                            Text(
                              rs.readingMode == MushafReadingMode.paged604
                                  ? '$juzLabel • $pageLabel'
                                  : '$juzLabel • قراءة متصلة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: preset.accentColor,
                              ),
                            ),
                          ],
                        ),
                  actions: [
                    // بحث سريع داخل المصحف (صفحة / سورة / آية)
                    IconButton(
                      style: compactActionStyle,
                      tooltip: 'بحث سريع في المصحف',
                      onPressed: () => _showInMushafSearchSheet(dataset),
                      icon: const Icon(Icons.search_rounded, size: 21),
                    ),
                    // تدوير أفقي/عمودي
                    IconButton(
                      style: compactActionStyle,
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
                      style: compactActionStyle,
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
                      style: compactActionStyle,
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

                    // شريط تحميل مصحف المدينة كاملاً (يظهر فقط مع أشرطة الأدوات ويختفي في القراءة الخاشعة وعند الاكتمال)
                    if (!_immersive &&
                        rs.mushafEdition == MushafEdition.madinah1405)
                      Consumer(
                        builder: (context, ref, _) {
                          final madinah = ref.watch(madinahMushafProvider);
                          if (madinah.isComplete) {
                            return const SizedBox.shrink();
                          }
                          final downloadedStr = ArabicFormatters.formatInt(
                            madinah.downloadedCount,
                            useArabicDigits: useArabicDigits,
                          );
                          final totalStr = ArabicFormatters.formatInt(
                            604,
                            useArabicDigits: useArabicDigits,
                          );
                          final pctStr = ArabicFormatters.formatInt(
                            (madinah.progress * 100).round(),
                            useArabicDigits: useArabicDigits,
                          );
                          return InkWell(
                            onTap: () => showMadinahDownloadManagerSheet(context),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: preset.accentColor.withValues(alpha: 0.11),
                                border: Border(
                                  bottom: BorderSide(
                                    color: preset.accentColor
                                        .withValues(alpha: 0.22),
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        madinah.isBulkDownloading
                                            ? Icons.downloading_rounded
                                            : Icons.download_for_offline_rounded,
                                        size: 17,
                                        color: preset.accentColor,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          madinah.isBulkDownloading
                                              ? 'جاري تحميل مصحف المدينة: $downloadedStr / $totalStr ($pctStr%)'
                                              : 'مصحف المدينة: محفوظ $downloadedStr / $totalStr صفحة',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.8,
                                            fontWeight: FontWeight.w700,
                                            color: preset.textColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          foregroundColor: preset.accentColor,
                                        ),
                                        onPressed: () {
                                          final n = ref.read(
                                            madinahMushafProvider.notifier,
                                          );
                                          if (madinah.isBulkDownloading) {
                                            n.pauseFullDownload();
                                          } else {
                                            unawaited(
                                              n.startOrResumeFullDownload(),
                                            );
                                          }
                                        },
                                        icon: Icon(
                                          madinah.isBulkDownloading
                                              ? Icons.pause_rounded
                                              : Icons.download_rounded,
                                          size: 16,
                                        ),
                                        label: Text(
                                          madinah.isBulkDownloading
                                              ? 'إيقاف'
                                              : (madinah.downloadedCount > 0
                                                  ? 'استئناف الكل'
                                                  : 'تحميل الكل'),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (madinah.isBulkDownloading) ...[
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: madinah.progress.clamp(0.01, 1.0),
                                        minHeight: 4,
                                        backgroundColor: preset.accentColor
                                            .withValues(alpha: 0.16),
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          preset.accentColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                    // عرض مصحف المدينة المتواصل أثناء التمرير التلقائي، أو الصفحات الـ 604، أو السورة المتصلة
                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _handleScrollNotification,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _handleCanvasSingleTap,
                          child: _isMadinahContinuousActive(rs)
                              ? Madinah1405ContinuousView(
                                  dataset: dataset,
                                  scrollController: _madinahContinuousController,
                                  initialPage: _currentPage,
                                  themePreset: preset,
                                  useArabicDigits: useArabicDigits,
                                  bookmarks: bookmarks,
                                  highlightedKey: _highlightedAyahKey,
                                  onCanvasTap: _handleCanvasSingleTap,
                                  onAyahLongPress: (ayah) =>
                                      _openAyahSheet(dataset, ayah),
                                  onVisiblePageChanged: (nextPage) {
                                    if (!mounted || nextPage == _currentPage) {
                                      return;
                                    }
                                    setState(() {
                                      _currentPage = nextPage;
                                      final list = dataset.ayahsOnPage(nextPage);
                                      if (list.isNotEmpty) {
                                        _currentSurah = list.first.surahNumber;
                                      }
                                    });
                                    _recordLastRead(dataset, pageNum: nextPage);
                                  },
                                )
                              : rs.readingMode == MushafReadingMode.paged604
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
                                      _paperAutoScrollElapsedSec = 0.0;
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

                                    // 1. مصحف المدينة النبوية الأصلي (طبعة 1405هـ — الافتراضي)
                                    if (rs.isAuthenticMadinahActive) {
                                      return Madinah1405PageView(
                                        dataset: dataset,
                                        pageNumber: page,
                                        scrollController:
                                            _controllerForPage(page),
                                        themePreset: preset,
                                        useArabicDigits: useArabicDigits,
                                        bookmarks: bookmarks,
                                        highlightedKey: _highlightedAyahKey,
                                        onCanvasTap: _handleCanvasSingleTap,
                                        onAyahLongPress: (ayah) =>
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

                                    // 2. مصحف التجويد الملوّن المخطّط المكبّر
                                    if ((rs.mushafEdition ==
                                                MushafEdition.tajweedColored ||
                                            rs.tajweedLinedMode) &&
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
                                        gharibDataset: gharibDataset,
                                        onGharibTap: (ayah, entry, pos) =>
                                            _openGharibPopover(
                                          dataset,
                                          ayah,
                                          entry,
                                          pos,
                                        ),
                                      );
                                    }

                                    // 3. المصحف النصّي المرن (15 سطراً أو خط مكبّر أو مراجعة الحفظ)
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

                                    return _MushafSinglePageView(
                                      dataset: dataset,
                                      pageNumber: page,
                                      scrollController:
                                          _controllerForPage(page),
                                      readerSettings: rs,
                                      tajweedMatrix: rs.tajweedColorsEnabled
                                          ? tajweedMatrix
                                          : null,
                                      gharibDataset: gharibDataset,
                                      useArabicDigits: useArabicDigits,
                                      bookmarks: bookmarks,
                                      highlightedKey: _highlightedAyahKey,
                                      revealedHifzKeys: _revealedHifzAyahs,
                                      onRevealHifz: (key) => setState(
                                        () => _revealedHifzAyahs.add(key),
                                      ),
                                      onAyahLongPress: (ayah) =>
                                          _openAyahSheet(dataset, ayah),
                                      onGharibTap: (ayah, entry, pos) =>
                                          _openGharibPopover(
                                        dataset,
                                        ayah,
                                        entry,
                                        pos,
                                      ),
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
                                  gharibDataset: gharibDataset,
                                  useArabicDigits: useArabicDigits,
                                  bookmarks: bookmarks,
                                  highlightedKey: _highlightedAyahKey,
                                  revealedHifzKeys: _revealedHifzAyahs,
                                  onRevealHifz: (key) => setState(
                                    () => _revealedHifzAyahs.add(key),
                                  ),
                                  onAyahLongPress: (ayah) =>
                                      _openAyahSheet(dataset, ayah),
                                  onGharibTap: (ayah, entry, pos) =>
                                      _openGharibPopover(
                                    dataset,
                                    ayah,
                                    entry,
                                    pos,
                                  ),
                                  onVisibleAyahChanged: (ayahNum) {
                                    _visibleContinuousAyahNumber = ayahNum;
                                  },
                                  onNavigateSurah: (nextSurahNum) {
                                    _stopAutoScroll();
                                    final nextSurah =
                                        dataset.surahByNumber(nextSurahNum);
                                    setState(() {
                                      _currentSurah = nextSurah.number;
                                      _currentPage = nextSurah.firstPage;
                                      _highlightedAyahKey = null;
                                      _visibleContinuousAyahNumber = 1;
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

              // شريط التمرير التلقائي الذكي — يختفي تلقائياً بعد 5 ثوانٍ لتوسيع القراءة ويعود عند اللمس
              if (_autoScrolling)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: MediaQuery.paddingOf(context).bottom + 12,
                  child: IgnorePointer(
                    ignoring: !_autoScrollBarVisible,
                    child: AnimatedSlide(
                      offset: _autoScrollBarVisible
                          ? Offset.zero
                          : const Offset(0, 1.35),
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: _autoScrollBarVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 220),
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
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: _autoScrollPaused
                                      ? 'استئناف التمرير'
                                      : 'إيقاف مؤقت',
                                  onPressed: _toggleAutoScrollPause,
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
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _autoScrollPaused
                                            ? 'متوقف مؤقتاً — المس الشاشة للاستئناف'
                                            : '${l10n.autoScrollSpeed} ${rs.autoScrollSpeed.toStringAsFixed(1)}× • يختفي خلال ٥ ثوانٍ',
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
                                          thumbShape:
                                              const RoundSliderThumbShape(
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
                                          onChangeStart: (_) =>
                                              _autoHideSpeedBarTimer?.cancel(),
                                          onChanged: (val) {
                                            ref
                                                .read(
                                                  quranReaderSettingsProvider
                                                      .notifier,
                                                )
                                                .setAutoScrollSpeed(val);
                                          },
                                          onChangeEnd: (_) =>
                                              _scheduleAutoHideSpeedBar(),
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
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // شارة سرعة مصغّرة شفافة في الزاوية عند اختفاء الشريط لإظهاره فوراً دون إيقاف القراءة
              if (_autoScrolling && !_autoScrollBarVisible)
                PositionedDirectional(
                  end: 14,
                  bottom: MediaQuery.paddingOf(context).bottom + 12,
                  child: Material(
                    elevation: 3,
                    color: preset.surfaceColor.withValues(alpha: 0.78),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: preset.accentColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: InkWell(
                      onTap: _revealSpeedBarTemporarily,
                      customBorder: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.speed_rounded,
                              size: 15,
                              color: preset.accentColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${rs.autoScrollSpeed.toStringAsFixed(1)}×',
                              style: TextStyle(
                                fontSize: 11.5,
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
                        onJumpToSurah: (surahNum) {
                          final target = dataset.surahByNumber(surahNum);
                          _jumpToExactAyah(
                            dataset,
                            page: target.ayahs.first.page,
                            surahNumber: target.number,
                            ayahNumber: 1,
                          );
                        },
                      );
                    },
                    onCycleRepeat: () => unawaited(
                      ref.read(quranAudioProvider.notifier).cycleRepeatMode(),
                    ),
                    onTogglePlaybackScope: () => ref
                        .read(quranAudioProvider.notifier)
                        .togglePlaybackScope(),
                    onSwitchToAyahReciter: () => unawaited(
                      ref
                          .read(quranAudioProvider.notifier)
                          .switchToAyahByAyahAndPlayPending(),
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
                          '${hit.surah.uiNameAr} • آية ${ArabicFormatters.formatInt(hit.ayah.ayahNumber, useArabicDigits: widget.useArabicDigits)} • صفحة ${ArabicFormatters.formatInt(hit.ayah.page, useArabicDigits: widget.useArabicDigits)}',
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
    this.gharibDataset,
    this.onGharibTap,
  });

  final QuranDataset dataset;
  final int pageNumber;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final GharibDataset? gharibDataset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final void Function(QuranAyah ayah, GharibEntry entry, Offset? globalPos)?
      onGharibTap;

  @override
  State<_MushafSinglePageView> createState() => _MushafSinglePageViewState();
}

class _MushafSinglePageViewState extends State<_MushafSinglePageView> {
  final GlobalKey _highlightedAnchorKey = GlobalKey();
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
      final ctx = _highlightedAnchorKey.currentContext;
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
                    SizedBox(
                      width: double.infinity,
                      child: _FlowingAyahParagraph(
                        ayahs: section.ayahs,
                        readerSettings: widget.readerSettings,
                        tajweedMatrix: widget.tajweedMatrix,
                        gharibDataset: widget.gharibDataset,
                        bookmarks: widget.bookmarks,
                        highlightedKey: widget.highlightedKey,
                        highlightedAnchorKey: section.ayahs
                                .any((a) => a.key == widget.highlightedKey)
                            ? _highlightedAnchorKey
                            : null,
                        onAyahLongPress: widget.onAyahLongPress,
                        onGharibTap: widget.onGharibTap,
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

/// عرض السورة كاملة بشكل متصل عالي الأداء (ListView.builder مجمّع بصفحات مصحف المدينة + RepaintBoundary)
/// يمنع الفراغات العشوائية بين الآيات ويحافظ على سلاسة 120Hz حتى مع تفعيل تلوين أحكام التجويد في السور الطويلة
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
    this.gharibDataset,
    this.onGharibTap,
    this.onVisibleAyahChanged,
  });

  final QuranDataset dataset;
  final QuranSurah surah;
  final ScrollController scrollController;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final GharibDataset? gharibDataset;
  final bool useArabicDigits;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final Set<String> revealedHifzKeys;
  final ValueChanged<String> onRevealHifz;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final ValueChanged<int> onNavigateSurah;
  final void Function(QuranAyah ayah, GharibEntry entry, Offset? globalPos)?
      onGharibTap;
  final ValueChanged<int>? onVisibleAyahChanged;

  @override
  State<_ContinuousSurahView> createState() => _ContinuousSurahViewState();
}

class _ContinuousSurahViewState extends State<_ContinuousSurahView> {
  final GlobalKey _highlightedAnchorKey = GlobalKey();
  late List<({int page, List<QuranAyah> ayahs})> _pageGroups;
  late List<GlobalKey> _groupKeys;
  String? _lastScrolledKey;
  int? _lastReportedAyah;

  @override
  void initState() {
    super.initState();
    _pageGroups = _groupAyahsByPage(widget.surah.ayahs);
    _groupKeys = List.generate(_pageGroups.length, (_) => GlobalKey());
    widget.scrollController.addListener(_onScrollReportVisibleAyah);
    _scheduleScrollToHighlighted();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScrollReportVisibleAyah();
    });
  }

  @override
  void didUpdateWidget(covariant _ContinuousSurahView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScrollReportVisibleAyah);
      widget.scrollController.addListener(_onScrollReportVisibleAyah);
    }
    if (oldWidget.surah.number != widget.surah.number) {
      _pageGroups = _groupAyahsByPage(widget.surah.ayahs);
      _groupKeys = List.generate(_pageGroups.length, (_) => GlobalKey());
      _lastScrolledKey = null;
      _lastReportedAyah = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScrollReportVisibleAyah();
      });
    }
    if (oldWidget.highlightedKey != widget.highlightedKey ||
        oldWidget.surah.number != widget.surah.number) {
      _scheduleScrollToHighlighted();
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScrollReportVisibleAyah);
    super.dispose();
  }

  void _onScrollReportVisibleAyah() {
    final cb = widget.onVisibleAyahChanged;
    if (cb == null || _pageGroups.isEmpty) return;

    int? visibleAyah;
    final topThreshold = MediaQuery.paddingOf(context).top + kToolbarHeight + 16;

    for (int i = 0; i < _groupKeys.length; i++) {
      final ctx = _groupKeys[i].currentContext;
      if (ctx == null) continue;
      final ro = ctx.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize) continue;
      final top = ro.localToGlobal(Offset.zero).dy;
      final bottom = top + ro.size.height;
      if (bottom > topThreshold) {
        final group = _pageGroups[i];
        if (group.ayahs.isNotEmpty) {
          final scrolledInto = (topThreshold - top).clamp(0.0, ro.size.height);
          final frac = ro.size.height > 1
              ? (scrolledInto / ro.size.height).clamp(0.0, 0.999)
              : 0.0;
          final idx = (frac * group.ayahs.length)
              .floor()
              .clamp(0, group.ayahs.length - 1);
          visibleAyah = group.ayahs[idx].ayahNumber;
        }
        break;
      }
    }

    if (visibleAyah == null &&
        widget.scrollController.hasClients &&
        widget.surah.ayahs.isNotEmpty) {
      final pos = widget.scrollController.position;
      if (pos.maxScrollExtent > 0) {
        final frac = (pos.pixels / pos.maxScrollExtent).clamp(0.0, 0.999);
        final idx = (frac * widget.surah.ayahs.length)
            .floor()
            .clamp(0, widget.surah.ayahs.length - 1);
        visibleAyah = widget.surah.ayahs[idx].ayahNumber;
      } else {
        visibleAyah = widget.surah.ayahs.first.ayahNumber;
      }
    }

    if (visibleAyah != null && visibleAyah != _lastReportedAyah) {
      _lastReportedAyah = visibleAyah;
      cb(visibleAyah);
    }
  }

  void _scheduleScrollToHighlighted({int attempt = 0}) {
    final target = widget.highlightedKey;
    if (target == null || target == _lastScrolledKey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _highlightedAnchorKey.currentContext;
      if (ctx != null) {
        _lastScrolledKey = target;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.22,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
        return;
      }

      // إذا كانت الآية في صفحة بعيدة داخل سورة طويلة (مثل آية الكرسي في البقرة):
      // نقفز أولاً إلى تقدير موضع الصفحة لتُبنى في ListView.builder ثم نضبط الموضع بدقة على سطر الآية
      if (attempt < 3 &&
          _pageGroups.length > 1 &&
          widget.scrollController.hasClients) {
        final targetGroupIdx = _pageGroups.indexWhere(
          (g) => g.ayahs.any((a) => a.key == target),
        );
        if (targetGroupIdx > 0) {
          final maxExtent = widget.scrollController.position.maxScrollExtent;
          final fraction = targetGroupIdx / _pageGroups.length;
          final estimatedOffset = (fraction * maxExtent).clamp(0.0, maxExtent);
          widget.scrollController.jumpTo(estimatedOffset);
          _scheduleScrollToHighlighted(attempt: attempt + 1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.readerSettings.themePreset;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final horizontalPad = isLandscape ? 28.0 : 16.0;

    // عدد العناصر: ترويسة السورة (0) + صفحات السورة (أو قائمة الحفظ) + أزرار التنقل بين السور
    final bodyCount =
        widget.readerSettings.hifzPeekMode ? 1 : _pageGroups.length;
    final totalItems = bodyCount + 2;

    return ListView.builder(
      controller: widget.scrollController,
      cacheExtent: 1400,
      padding: EdgeInsets.fromLTRB(horizontalPad, 12, horizontalPad, 112),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        Widget child;

        if (index == 0) {
          child = SurahHeaderOrnament(
            surah: widget.surah,
            themePreset: preset,
            useArabicDigits: widget.useArabicDigits,
            fontSize: widget.readerSettings.fontSize,
          );
        } else if (index == totalItems - 1) {
          child = Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Row(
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
                            .uiNameAr,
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
                            .uiNameAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          );
        } else if (widget.readerSettings.hifzPeekMode) {
          child = _HifzAyahList(
            ayahs: widget.surah.ayahs,
            readerSettings: widget.readerSettings,
            revealedKeys: widget.revealedHifzKeys,
            onReveal: widget.onRevealHifz,
            onLongPress: widget.onAyahLongPress,
          );
        } else {
          final groupIdx = index - 1;
          final group = _pageGroups[groupIdx];
          final hasHighlighted = widget.highlightedKey != null &&
              group.ayahs.any((a) => a.key == widget.highlightedKey);
          final pageLabel = ArabicFormatters.formatInt(
            group.page,
            useArabicDigits: widget.useArabicDigits,
          );

          child = Column(
            key: _groupKeys[groupIdx],
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // فاصل صفحه هادئ وأنيق فقط عند بداية صفحة جديدة داخل السور متعددة الصفحات
              if (groupIdx > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Divider(
                          height: 1,
                          thickness: 0.8,
                          color: preset.borderColor.withValues(alpha: 0.65),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'صفحة $pageLabel',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: preset.mutedTextColor,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          height: 1,
                          thickness: 0.8,
                          color: preset.borderColor.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              _FlowingAyahParagraph(
                ayahs: group.ayahs,
                readerSettings: widget.readerSettings,
                tajweedMatrix: widget.tajweedMatrix,
                gharibDataset: widget.gharibDataset,
                bookmarks: widget.bookmarks,
                highlightedKey: widget.highlightedKey,
                highlightedAnchorKey:
                    hasHighlighted ? _highlightedAnchorKey : null,
                onAyahLongPress: widget.onAyahLongPress,
                onGharibTap: widget.onGharibTap,
              ),
            ],
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: child,
          ),
        );
      },
    );
  }
}

/// تجميع آيات السورة حسب صفحات مصحف المدينة الطبيعية (فصل نظيف عند نهاية كل صفحة بلا أي فراغات عشوائية)
List<({int page, List<QuranAyah> ayahs})> _groupAyahsByPage(
  List<QuranAyah> source,
) {
  final groups = <({int page, List<QuranAyah> ayahs})>[];
  for (final ayah in source) {
    if (groups.isEmpty || groups.last.page != ayah.page) {
      groups.add((page: ayah.page, ayahs: [ayah]));
    } else {
      groups.last.ayahs.add(ayah);
    }
  }
  return groups;
}

/// فقرة آيات عثمانية متصلة تدعم ألوان التجويد والضغط المطوّل لفتح التفسير والتلاوة
/// مع تخزين مؤقت (Memoization) لشجرة الـ TextSpan + RepaintBoundary لمنع إعادة التشكيل وضمان 120Hz سلس
class _FlowingAyahParagraph extends StatefulWidget {
  const _FlowingAyahParagraph({
    required this.ayahs,
    required this.readerSettings,
    required this.tajweedMatrix,
    required this.bookmarks,
    required this.highlightedKey,
    required this.onAyahLongPress,
    this.highlightedAnchorKey,
    this.gharibDataset,
    this.onGharibTap,
  });

  final List<QuranAyah> ayahs;
  final QuranReaderSettings readerSettings;
  final List<List<String>>? tajweedMatrix;
  final GharibDataset? gharibDataset;
  final List<QuranBookmark> bookmarks;
  final String? highlightedKey;
  final GlobalKey? highlightedAnchorKey;
  final ValueChanged<QuranAyah> onAyahLongPress;
  final void Function(QuranAyah ayah, GharibEntry entry, Offset? globalPos)?
      onGharibTap;

  @override
  State<_FlowingAyahParagraph> createState() => _FlowingAyahParagraphState();
}

class _FlowingAyahParagraphState extends State<_FlowingAyahParagraph> {
  final List<LongPressGestureRecognizer> _recognizers = [];
  final List<TapGestureRecognizer> _gharibRecognizers = [];

  // تخزين مؤقت لشجرة الـ TextSpan حتى لا يُعيد Skia/HarfBuzz تشكيل الآيات عند إخفاء شريط السرعة أو تحديثات الواجهة
  TextSpan? _cachedRootSpan;
  List<QuranAyah>? _cachedAyahs;
  double? _cachedFontSize;
  MushafThemePreset? _cachedPreset;
  bool? _cachedHasTajweed;
  bool? _cachedHasGharib;
  String? _cachedRelevantHighlight;
  String? _cachedRelevantBookmarks;
  GlobalKey? _cachedAnchorKey;

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _FlowingAyahParagraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.ayahs, widget.ayahs)) {
      _rebuildRecognizers();
      _cachedRootSpan = null;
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

  void _clearGharibRecognizers() {
    for (final r in _gharibRecognizers) {
      r.dispose();
    }
    _gharibRecognizers.clear();
  }

  TapGestureRecognizer _createGharibRecognizer(
    QuranAyah ayah,
    GharibEntry entry,
  ) {
    Offset? lastPos;
    final rec = TapGestureRecognizer()
      ..onTapDown = (d) {
        lastPos = d.globalPosition;
      }
      ..onTap = () => widget.onGharibTap?.call(ayah, entry, lastPos);
    _gharibRecognizers.add(rec);
    return rec;
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _clearGharibRecognizers();
    super.dispose();
  }

  TextSpan _resolveRootSpan() {
    final preset = widget.readerSettings.themePreset;
    final fontSize = widget.readerSettings.fontSize;
    final hasTajweed = widget.tajweedMatrix != null;
    final hasGharib = widget.gharibDataset != null && widget.onGharibTap != null;

    // حساب توقيع العلامات والتظليل الخاص بهذه الفقرة فقط لتفادي إعادة البناء عند تغيّر آيات في صفحات أخرى
    final localKeys = {for (final a in widget.ayahs) a.key};
    final relevantHighlight =
        (widget.highlightedKey != null && localKeys.contains(widget.highlightedKey))
            ? widget.highlightedKey
            : null;
    final relevantBookmarked = <String>{};
    for (final b in widget.bookmarks) {
      if (localKeys.contains(b.key)) {
        relevantBookmarked.add(b.key);
      }
    }
    final bookmarkSig =
        relevantBookmarked.isEmpty ? '' : (relevantBookmarked.toList()..sort()).join(',');

    if (_cachedRootSpan != null &&
        identical(_cachedAyahs, widget.ayahs) &&
        _cachedFontSize == fontSize &&
        _cachedPreset == preset &&
        _cachedHasTajweed == hasTajweed &&
        _cachedHasGharib == hasGharib &&
        _cachedRelevantHighlight == relevantHighlight &&
        _cachedRelevantBookmarks == bookmarkSig &&
        identical(_cachedAnchorKey, widget.highlightedAnchorKey)) {
      return _cachedRootSpan!;
    }

    _clearGharibRecognizers();

    final isDark = preset == MushafThemePreset.dark;
    final gharibAccent = isDark
        ? const Color(0xFF6CDAC0)
        : const Color(0xFF1A5A7A);
    final spans = <InlineSpan>[];

    for (int i = 0; i < widget.ayahs.length; i++) {
      final ayah = widget.ayahs[i];
      final isHighlighted = relevantHighlight == ayah.key;
      final isBookmarked = relevantBookmarked.contains(ayah.key);
      final bg = isHighlighted
          ? preset.accentColor.withValues(alpha: 0.24)
          : (isBookmarked ? AppColors.gold.withValues(alpha: 0.16) : null);

      // مرساة غير مرئية بعرض 0 لانتقال البحث بدقة إلى سطر الآية بلا أي فراغ أو فاصل فقرات
      if (isHighlighted && widget.highlightedAnchorKey != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: SizedBox(
              key: widget.highlightedAnchorKey,
              width: 0,
              height: 0,
            ),
          ),
        );
      }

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

      final gharibEntries = hasGharib
          ? widget.gharibDataset!.forKey(ayah.key)
          : const <GharibEntry>[];

      if (tajweedMarkup != null && tajweedMarkup.isNotEmpty) {
        if (gharibEntries.isEmpty) {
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
          // في وضع ألوان التجويد: نُبقي كل ألوان أحكام التجويد سليمة ونضيف خطاً سفلياً منقّطاً فقط تحت الكلمات الغريبة
          final words = TajweedParser.parseWords(tajweedMarkup);
          final matchedByIdx = GharibMatcher.matchWordList(
            words.map((segs) => segs.map((s) => s.text).join()).toList(),
            gharibEntries,
          );
          for (int wIdx = 0; wIdx < words.length; wIdx++) {
            if (wIdx > 0) {
              spans.add(
                TextSpan(
                  text: ' ',
                  recognizer: _recognizers[i],
                  style: bg != null ? TextStyle(backgroundColor: bg) : null,
                ),
              );
            }
            final gEntry = matchedByIdx[wIdx];
            final rec = gEntry != null
                ? _createGharibRecognizer(ayah, gEntry)
                : _recognizers[i];
            for (final seg in words[wIdx]) {
              spans.add(
                TextSpan(
                  text: seg.text,
                  recognizer: rec,
                  style: TextStyle(
                    color: seg.category == null
                        ? preset.textColor
                        : seg.category!.colorFor(isDark: isDark),
                    backgroundColor: bg,
                    decoration: gEntry != null ? TextDecoration.underline : null,
                    decorationStyle:
                        gEntry != null ? TextDecorationStyle.dotted : null,
                    decorationColor: gEntry != null
                        ? AppColors.gold.withValues(alpha: 0.85)
                        : null,
                    decorationThickness: gEntry != null ? 1.5 : null,
                  ),
                ),
              );
            }
          }
        }
      } else {
        final matches = gharibEntries.isEmpty
            ? const <GharibMatchRange>[]
            : GharibMatcher.findMatches(ayah.uthmaniText, gharibEntries);
        if (matches.isEmpty) {
          spans.add(
            TextSpan(
              text: ayah.uthmaniText,
              recognizer: _recognizers[i],
              style: bg != null ? TextStyle(backgroundColor: bg) : null,
            ),
          );
        } else {
          // في النصّي المرن العادي: لون هادئ + خط سفلي منقّط للكلمة الغريبة مع لمسة واحدة لعرض البطاقة العائمة
          int cursor = 0;
          for (final m in matches) {
            if (m.start > cursor) {
              spans.add(
                TextSpan(
                  text: ayah.uthmaniText.substring(cursor, m.start),
                  recognizer: _recognizers[i],
                  style: bg != null ? TextStyle(backgroundColor: bg) : null,
                ),
              );
            }
            final rec = _createGharibRecognizer(ayah, m.entry);
            spans.add(
              TextSpan(
                text: ayah.uthmaniText.substring(m.start, m.end),
                recognizer: rec,
                style: TextStyle(
                  color: gharibAccent,
                  backgroundColor: bg,
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationColor: gharibAccent.withValues(alpha: 0.65),
                  decorationThickness: 1.4,
                ),
              ),
            );
            cursor = m.end;
          }
          if (cursor < ayah.uthmaniText.length) {
            spans.add(
              TextSpan(
                text: ayah.uthmaniText.substring(cursor),
                recognizer: _recognizers[i],
                style: bg != null ? TextStyle(backgroundColor: bg) : null,
              ),
            );
          }
        }
      }

      final trailingSpace = i < widget.ayahs.length - 1 ? ' ' : '';
      spans.add(
        TextSpan(
          text:
              '${ayah.hasSajdah ? ' ۩' : ''} ${ArabicFormatters.formatInt(ayah.ayahNumber, useArabicDigits: true)}$trailingSpace',
          recognizer: _recognizers[i],
          style: TextStyle(
            fontFamily: 'KfgqpcHafs',
            fontFamilyFallback: const ['AmiriQuran'],
            fontSize: fontSize,
            color: isBookmarked ? AppColors.gold : preset.accentColor,
            backgroundColor: bg,
          ),
        ),
      );
    }

    final root = TextSpan(
      style: TextStyle(
        fontFamily: 'KfgqpcHafs',
        fontFamilyFallback: const ['AmiriQuran'],
        fontSize: fontSize,
        height: 2.15,
        color: preset.textColor,
      ),
      children: spans,
    );

    _cachedRootSpan = root;
    _cachedAyahs = widget.ayahs;
    _cachedFontSize = fontSize;
    _cachedPreset = preset;
    _cachedHasTajweed = hasTajweed;
    _cachedHasGharib = hasGharib;
    _cachedRelevantHighlight = relevantHighlight;
    _cachedRelevantBookmarks = bookmarkSig;
    _cachedAnchorKey = widget.highlightedAnchorKey;
    return root;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: RichText(
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        text: _resolveRootSpan(),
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

/// بطاقة اختيار نوع المصحف بشكل واضح وكامل دون قصّ للنصوص على الشاشات الضيقة
class _MushafEditionCard extends StatelessWidget {
  const _MushafEditionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final borderColor = selected
        ? activeColor
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final bgColor = selected
        ? activeColor.withValues(alpha: isDark ? 0.20 : 0.12)
        : (isDark ? AppColors.darkCard : AppColors.lightCard);
    final subtitleColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: activeColor,
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 21,
                    color: selected ? activeColor : subtitleColor,
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: selected ? activeColor : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.2,
                        color: subtitleColor,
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
