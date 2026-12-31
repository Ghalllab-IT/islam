import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/hifz_matcher.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/surah_header_ornament.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// شاشة «التسميع الصوتي لطلاب التحفيظ»:
/// - ميزة اختيارية يفعّلها الطالب حسب الطلب دون إثقال حجم التطبيق (تستخدم محرّك الصوت العربي المدمج)
/// - تعرض كلمات الآيات المخفية وتكشفها تدريجياً عند تلاوتها بصوت الطالب
/// - عند الخطأ أو تجاوز كلمة تُلوَّن الكلمة فوراً باللون الأحمر الواضح مع اهتزاز لطيف
/// - أزرار «تلميح كلمة»، «إعادة الآية»، «تخطي»، وتقرير إتقان التسميع في نهاية الجلسة
class HifzRecitationScreen extends ConsumerStatefulWidget {
  const HifzRecitationScreen({
    super.key,
    this.initialPage,
    this.initialSurah,
    this.previewWordsOverride,
    this.previewSpokenLine,
    this.forceOptedInForPreview = false,
  });

  final int? initialPage;
  final int? initialSurah;

  /// خيارات اختيارية لمعاينة الحالة والاختبارات بدون ميكروفون حقيقي
  final List<HifzTargetWord>? previewWordsOverride;
  final String? previewSpokenLine;
  final bool forceOptedInForPreview;

  @override
  ConsumerState<HifzRecitationScreen> createState() =>
      _HifzRecitationScreenState();
}

class _HifzRecitationScreenState extends ConsumerState<HifzRecitationScreen> {
  static const _kOptedInKey = 'hifz_voice_recitation_enabled';

  final SpeechToText _speech = SpeechToText();
  bool _optedIn = false;
  bool _speechReady = false;
  bool _isListening = false;
  String? _speechError;
  String _selectedLocaleId = 'ar_SA';

  int _surahNumber = 1;
  int _startAyah = 1;
  int _endAyah = 7;
  bool _initializedRange = false;

  List<HifzTargetWord> _words = const [];
  int _cursor = 0;
  int _processedSpokenCount = 0;
  String _liveTranscript = '';
  bool _peekAll = false;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    _optedIn =
        widget.forceOptedInForPreview || (prefs.getBool(_kOptedInKey) ?? false);
    if (widget.initialSurah != null) {
      _surahNumber = widget.initialSurah!.clamp(1, QuranDataset.totalSurahs);
    }
    if (widget.previewWordsOverride != null) {
      _words = widget.previewWordsOverride!;
      _cursor = _words.indexWhere((w) => w.status == HifzWordStatus.hidden);
      if (_cursor == -1) _cursor = _words.length;
      _liveTranscript = widget.previewSpokenLine ?? '';
      _initializedRange = true;
    }
  }

  @override
  void dispose() {
    unawaited(_speech.stop().catchError((_) {}));
    super.dispose();
  }

  void _initRangeFromDataset(QuranDataset dataset) {
    if (_initializedRange) return;
    _initializedRange = true;

    if (widget.initialPage != null) {
      final pageAyahs = dataset.ayahsOnPage(widget.initialPage!);
      if (pageAyahs.isNotEmpty) {
        final targetSurah = widget.initialSurah ?? pageAyahs.first.surahNumber;
        final sameSurah = pageAyahs
            .where((a) => a.surahNumber == targetSurah)
            .toList(growable: false);
        if (sameSurah.isNotEmpty) {
          _surahNumber = targetSurah;
          _startAyah = sameSurah.first.ayahNumber;
          _endAyah = sameSurah.last.ayahNumber;
          _rebuildTargets(dataset);
          return;
        }
      }
    }

    final surah = dataset.surahByNumber(_surahNumber);
    _startAyah = 1;
    _endAyah = surah.ayahCount.clamp(1, 10);
    _rebuildTargets(dataset);
  }

  void _rebuildTargets(QuranDataset dataset) {
    final surah = dataset.surahByNumber(_surahNumber);
    final safeStart = _startAyah.clamp(1, surah.ayahCount);
    final safeEnd = _endAyah.clamp(safeStart, surah.ayahCount);
    _startAyah = safeStart;
    _endAyah = safeEnd;

    final ayahs = surah.ayahs
        .where((a) => a.ayahNumber >= safeStart && a.ayahNumber <= safeEnd)
        .toList(growable: false);
    _words = HifzWordMatcher.buildTargets(ayahs);
    _cursor = 0;
    _processedSpokenCount = 0;
    _liveTranscript = '';
  }

  Future<void> _enableVoiceHifz() async {
    await ref.read(sharedPreferencesProvider).setBool(_kOptedInKey, true);
    setState(() => _optedIn = true);
    await _ensureSpeechInitialized();
  }

  Future<bool> _ensureSpeechInitialized() async {
    if (_speechReady) return true;
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      setState(() {
        _speechError =
            'يلزم السماح بإذن الميكروفون للاستماع لتلاوتك وتصحيح الأخطاء.';
      });
      return false;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isListening = false;
            _speechError =
                'تعذّر التقاط الصوت (${err.errorMsg}). تأكد من تفعيل محرّك الصوت العربي في هاتفك.';
          });
        },
      );
      if (!available) {
        setState(() {
          _speechError =
              'محرّك التعرف الصوتي غير متاح حالياً على هذا الجهاز. فعّل Google Speech Services من إعدادات أندرويد.';
        });
        return false;
      }

      final locales = await _speech.locales();
      final arLocale = locales.where((l) => l.localeId.startsWith('ar'));
      if (arLocale.isNotEmpty) {
        final preferred = arLocale.firstWhere(
          (l) => l.localeId == 'ar_SA' || l.localeId == 'ar-SA',
          orElse: () => arLocale.first,
        );
        _selectedLocaleId = preferred.localeId;
      }
      _speechReady = true;
      setState(() => _speechError = null);
      return true;
    } catch (_) {
      setState(() {
        _speechError =
            'تعذّر تهيئة الميكروفون. تحقق من إذن الميكروفون في إعدادات التطبيق.';
      });
      return false;
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    if (_cursor >= _words.length && _words.isNotEmpty) {
      final ds = ref.read(quranDatasetProvider).asData?.value;
      if (ds != null) {
        setState(() => _rebuildTargets(ds));
      }
    }

    final ok = await _ensureSpeechInitialized();
    if (!ok || !mounted) return;

    _processedSpokenCount = 0;
    setState(() {
      _isListening = true;
      _speechError = null;
      _liveTranscript = '';
    });

    await _speech.listen(
      localeId: _selectedLocaleId,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
      ),
      listenFor: const Duration(minutes: 4),
      pauseFor: const Duration(seconds: 6),
      onResult: (result) {
        if (!mounted) return;
        final text = result.recognizedWords;
        final allTokens = HifzWordMatcher.tokenizeSpoken(text);
        if (allTokens.length < _processedSpokenCount) {
          _processedSpokenCount = 0;
        }
        final deltaTokens = allTokens.length > _processedSpokenCount
            ? allTokens.sublist(_processedSpokenCount)
            : const <String>[];
        _processedSpokenCount = allTokens.length;

        final eval = HifzWordMatcher.applySpokenTokens(
          currentWords: _words,
          currentCursor: _cursor,
          newSpokenTokens: deltaTokens,
        );

        if (eval.hadNewMistake) {
          unawaited(HapticFeedback.mediumImpact());
        } else if (eval.hadNewCorrect) {
          unawaited(HapticFeedback.selectionClick());
        }

        setState(() {
          _liveTranscript = text;
          _words = eval.words;
          _cursor = eval.cursor;
        });

        if (eval.isCompleted) {
          unawaited(_speech.stop());
          setState(() => _isListening = false);
          _showMasteryReport();
        }
      },
    );
  }

  void _revealHint() {
    if (_cursor >= _words.length) return;
    final updated = List<HifzTargetWord>.from(_words);
    updated[_cursor] = updated[_cursor].copyWith(status: HifzWordStatus.hinted);
    setState(() {
      _words = updated;
      _cursor = (_cursor + 1).clamp(0, _words.length);
    });
    if (_cursor >= _words.length) {
      unawaited(_speech.stop());
      setState(() => _isListening = false);
      _showMasteryReport();
    }
  }

  void _resetCurrentAyah() {
    if (_words.isEmpty) return;
    final targetAyah = _cursor < _words.length
        ? _words[_cursor].ayahNumber
        : _words.last.ayahNumber;
    int firstIdx = _words.indexWhere((w) => w.ayahNumber == targetAyah);
    if (firstIdx == -1) firstIdx = 0;

    final updated = List<HifzTargetWord>.from(_words);
    for (int i = firstIdx; i < updated.length; i++) {
      if (updated[i].ayahNumber == targetAyah) {
        updated[i] = updated[i].copyWith(status: HifzWordStatus.hidden);
      }
    }
    setState(() {
      _words = updated;
      _cursor = firstIdx;
      _liveTranscript = '';
      _processedSpokenCount = 0;
    });
  }

  void _showMasteryReport() {
    final report = HifzWordMatcher.buildReport(_words);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: primary.withValues(alpha: 0.14),
                  child: Text(
                    '${report.accuracyPercent}%',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تقرير إتقان التسميع',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        report.accuracyPercent >= 90
                            ? 'ما شاء الله! حفظ متقن وممتاز'
                            : report.accuracyPercent >= 70
                                ? 'أحسنت! مراجعة يسيرة وتثبت الحفظ بإذن الله'
                                : 'بداية طيبة — أعد تسميع الآيات المعلّمة بالأحمر',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _StatChip(
                  label: 'صحيحة',
                  value: '${report.correctWords}',
                  color: AppColors.emerald,
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'أخطاء',
                  value: '${report.mistakeWords}',
                  color: const Color(0xFFDC2626),
                ),
                const SizedBox(width: 8),
                _StatChip(
                  label: 'تلميحات',
                  value: '${report.hintedWords}',
                  color: AppColors.gold,
                ),
              ],
            ),
            if (report.ayahsNeedingReview.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'الآيات التي تحتاج مراجعة: ${report.ayahsNeedingReview.join('، ')}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFDC2626),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  final ds = ref.read(quranDatasetProvider).asData?.value;
                  if (ds != null) {
                    setState(() => _rebuildTargets(ds));
                  }
                },
                icon: const Icon(Icons.replay_rounded),
                label: const Text('إعادة التسميع لنفس المقطع'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRangePickerSheet(QuranDataset dataset) {
    int tempSurah = _surahNumber;
    int tempStart = _startAyah;
    int tempEnd = _endAyah;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final surah = dataset.surahByNumber(tempSurah);
          tempStart = tempStart.clamp(1, surah.ayahCount);
          tempEnd = tempEnd.clamp(tempStart, surah.ayahCount);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'اختر مقطع التسميع',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: tempSurah,
                  decoration: const InputDecoration(
                    labelText: 'السورة',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final s in dataset.surahs)
                      DropdownMenuItem(
                        value: s.number,
                        child: Text('${s.number}. ${s.nameAr} (${s.ayahCount} آية)'),
                      ),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    final next = dataset.surahByNumber(val);
                    setModalState(() {
                      tempSurah = val;
                      tempStart = 1;
                      tempEnd = next.ayahCount.clamp(1, 10);
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: tempStart,
                        decoration: const InputDecoration(
                          labelText: 'من الآية',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (int i = 1; i <= surah.ayahCount; i++)
                            DropdownMenuItem(value: i, child: Text('$i')),
                        ],
                        onChanged: (val) {
                          if (val == null) return;
                          setModalState(() {
                            tempStart = val;
                            if (tempEnd < val) tempEnd = val;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: tempEnd,
                        decoration: const InputDecoration(
                          labelText: 'إلى الآية',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (int i = tempStart; i <= surah.ayahCount; i++)
                            DropdownMenuItem(value: i, child: Text('$i')),
                        ],
                        onChanged: (val) {
                          if (val == null) return;
                          setModalState(() => tempEnd = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      unawaited(_speech.stop());
                      setState(() {
                        _isListening = false;
                        _surahNumber = tempSurah;
                        _startAyah = tempStart;
                        _endAyah = tempEnd;
                        _rebuildTargets(dataset);
                      });
                    },
                    child: const Text('اعتماد المقطع وبدء التسميع'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final datasetAsync = ref.watch(quranDatasetProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('التسميع الصوتي للتحفيظ'),
        actions: [
          if (_optedIn && _words.isNotEmpty)
            IconButton(
              tooltip: _peekAll ? 'إخفاء الكلمات المتبقية' : 'معاينة النص الكامل',
              onPressed: () => setState(() => _peekAll = !_peekAll),
              icon: Icon(
                _peekAll
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_outlined,
              ),
            ),
          if (_optedIn && _words.isNotEmpty)
            IconButton(
              tooltip: 'تقرير الإتقان',
              onPressed: _showMasteryReport,
              icon: const Icon(Icons.assessment_outlined),
            ),
        ],
      ),
      body: datasetAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (e, _) => Center(child: Text('تعذّر تحميل المصحف: $e')),
        data: (dataset) {
          _initRangeFromDataset(dataset);

          if (!_optedIn) {
            return _VoiceHifzOptInCard(
              primary: primary,
              isDark: isDark,
              onActivate: _enableVoiceHifz,
            );
          }

          final surah = dataset.surahByNumber(_surahNumber);
          final progress = _words.isEmpty ? 0.0 : _cursor / _words.length;
          final mistakeCount = _words
              .where((w) => w.status == HifzWordStatus.mistake)
              .length;

          return Column(
            children: [
              // شريط المقطع المختار + زر تغيير السورة والآيات
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                color: isDark
                    ? AppColors.navySurface
                    : AppColors.emerald.withValues(alpha: 0.07),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${surah.uiNameAr} • الآيات ${ArabicFormatters.formatInt(_startAyah, useArabicDigits: useArabicDigits)} – ${ArabicFormatters.formatInt(_endAyah, useArabicDigits: useArabicDigits)}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'التقدّم: $_cursor/${_words.length} كلمة${mistakeCount > 0 ? ' • الأخطاء: $mistakeCount' : ''}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mistakeCount > 0
                                      ? const Color(0xFFDC2626)
                                      : (isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lightTextSecondary),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _showRangePickerSheet(dataset),
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text('تغيير المقطع'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        minHeight: 5,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),

              if (_speechError != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _speechError!,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.redAccent.shade100
                          : Colors.red.shade900,
                    ),
                  ),
                ),

              // لوحة المصحف التفاعلية للتسميع (الكلمات المخفية + المكشوفة + الأخطاء بالأحمر)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E1621)
                          : const Color(0xFFFDF8EC),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Wrap(
                        spacing: 7,
                        runSpacing: 12,
                        alignment: WrapAlignment.start,
                        children: [
                          for (final w in _words) ...[
                            _HifzWordChip(
                              word: w,
                              isCurrentCursor: w.index == _cursor,
                              peekAll: _peekAll,
                              isDark: isDark,
                              primary: primary,
                              onTap: () {
                                // لمس الكلمة المخفية عند المؤشر يكشفها كتلميح فوري
                                if (w.index == _cursor &&
                                    w.status == HifzWordStatus.hidden) {
                                  _revealHint();
                                }
                              },
                            ),
                            if (w.isLastWordOfAyah)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 4,
                                ),
                                child: Text(
                                  formatAyahOrnament(w.ayahNumber).trim(),
                                  style: TextStyle(
                                    fontFamily: 'KfgqpcHafs',
                                    fontSize: 22,
                                    color: AppColors.gold,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // شريط السمع الحي وأزرار التحكم السفلية
              Container(
                padding: EdgeInsets.fromLTRB(
                  14,
                  10,
                  14,
                  MediaQuery.paddingOf(context).bottom + 12,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.navySurface : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_liveTranscript.isNotEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'ما تم التقاطه: $_liveTranscript',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.2,
                            color: primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: _cursor < _words.length ? _revealHint : null,
                          icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                          label: const Text('تلميح', style: TextStyle(fontSize: 13)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 46),
                              backgroundColor: _isListening
                                  ? const Color(0xFFDC2626)
                                  : primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                            ),
                            onPressed: _toggleListening,
                            icon: Icon(
                              _isListening
                                  ? Icons.stop_circle_rounded
                                  : Icons.mic_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _isListening ? 'إيقاف التسميع' : 'ابدأ التسميع',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'إعادة الآية الحالية',
                          onPressed: _resetCurrentAyah,
                          icon: const Icon(Icons.replay_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HifzWordChip extends StatelessWidget {
  const _HifzWordChip({
    required this.word,
    required this.isCurrentCursor,
    required this.peekAll,
    required this.isDark,
    required this.primary,
    required this.onTap,
  });

  final HifzTargetWord word;
  final bool isCurrentCursor;
  final bool peekAll;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isRevealed = word.status != HifzWordStatus.hidden || peekAll;

    if (!isRevealed) {
      final placeholderWidth = (word.displayUthmani.length * 8.5).clamp(38.0, 96.0);
      return GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: placeholderWidth,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isCurrentCursor
                ? primary.withValues(alpha: 0.18)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : Colors.black.withValues(alpha: 0.06)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isCurrentCursor
                  ? primary
                  : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Text(
            isCurrentCursor ? '؟' : '•••',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isCurrentCursor
                  ? primary
                  : (isDark ? Colors.white38 : Colors.black26),
            ),
          ),
        ),
      );
    }

    final Color textColor;
    final Color bgColor;
    final Color borderColor;

    switch (word.status) {
      case HifzWordStatus.mistake:
        textColor = isDark ? const Color(0xFFFF6B6B) : const Color(0xFFDC2626);
        bgColor = const Color(0xFFDC2626).withValues(alpha: isDark ? 0.24 : 0.13);
        borderColor = const Color(0xFFDC2626).withValues(alpha: 0.7);
      case HifzWordStatus.hinted:
        textColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
        bgColor = AppColors.gold.withValues(alpha: isDark ? 0.20 : 0.14);
        borderColor = AppColors.gold.withValues(alpha: 0.6);
      case HifzWordStatus.correct:
        textColor = isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46);
        bgColor = AppColors.emerald.withValues(alpha: isDark ? 0.16 : 0.09);
        borderColor = Colors.transparent;
      case HifzWordStatus.hidden:
        // وضع المعاينة المؤقتة فقط
        textColor = isDark ? Colors.white60 : Colors.black54;
        bgColor = Colors.transparent;
        borderColor = Colors.transparent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Text(
        word.displayUthmani,
        style: TextStyle(
          fontFamily: 'KfgqpcHafs',
          fontFamilyFallback: const ['AmiriQuran'],
          fontSize: 24,
          height: 1.55,
          color: textColor,
          fontWeight: word.status == HifzWordStatus.mistake
              ? FontWeight.w700
              : FontWeight.w400,
        ),
      ),
    );
  }
}

class _VoiceHifzOptInCard extends StatelessWidget {
  const _VoiceHifzOptInCard({
    required this.primary,
    required this.isDark,
    required this.onActivate,
  });

  final Color primary;
  final bool isDark;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
            ),
            child: Icon(Icons.mic_rounded, size: 42, color: primary),
          ),
          const SizedBox(height: 16),
          const Text(
            'التسميع الصوتي لطلاب التحفيظ',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'ميزة اختيارية ذكية تستمع لتلاوتك وتُظهر كلمات الآيات تدريجياً أثناء القراءة، وتُلوّن أي خطأ أو كلمة متجاوَزة باللون الأحمر لتصحيح حفظك فوراً.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.65,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _BulletPoint(
                    icon: Icons.bolt_rounded,
                    text: 'خفيفة جداً — لا تضيف أي حمل على مساحة التطبيق الأساسية.',
                  ),
                  SizedBox(height: 10),
                  _BulletPoint(
                    icon: Icons.highlight_rounded,
                    text: 'تظليل فوري باللون الأحمر عند الخطأ أو تجاوز كلمة + تلميح بلمسة.',
                  ),
                  SizedBox(height: 10),
                  _BulletPoint(
                    icon: Icons.offline_pin_rounded,
                    text: 'للعمل بدون إنترنت: نزّل حزمة اللغة العربية من «إعدادات أندرويد ← جوجل ← الصوت ← التعرف الصوتي بدون إنترنت».',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: onActivate,
              icon: const Icon(Icons.mic_rounded),
              label: const Text(
                'تفعيل الميزة وبدء التسميع الآن',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletPoint extends StatelessWidget {
  const _BulletPoint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 19,
          color: isDark ? AppColors.emeraldLight : AppColors.emerald,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, height: 1.5)),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
