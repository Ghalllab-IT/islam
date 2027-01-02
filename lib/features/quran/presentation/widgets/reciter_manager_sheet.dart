import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';

/// فتح نافذة اختيار القارئ وإدارة التحميل الصوتي للعمل بدون إنترنت (٢٤ قارئاً)
Future<void> showReciterManagerSheet({
  required BuildContext context,
  required QuranDataset dataset,
  required int currentSurahNumber,
  void Function(int surahNumber)? onJumpToSurah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.84,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) => _ReciterManagerSheetBody(
        dataset: dataset,
        currentSurahNumber: currentSurahNumber,
        scrollController: scrollController,
        onJumpToSurah: onJumpToSurah,
      ),
    ),
  );
}

class _ReciterManagerSheetBody extends ConsumerStatefulWidget {
  const _ReciterManagerSheetBody({
    required this.dataset,
    required this.currentSurahNumber,
    required this.scrollController,
    this.onJumpToSurah,
  });

  final QuranDataset dataset;
  final int currentSurahNumber;
  final ScrollController scrollController;
  final void Function(int surahNumber)? onJumpToSurah;

  @override
  ConsumerState<_ReciterManagerSheetBody> createState() =>
      _ReciterManagerSheetBodyState();
}

class _ReciterManagerSheetBodyState
    extends ConsumerState<_ReciterManagerSheetBody> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final audio = ref.read(quranAudioProvider);
      ref
          .read(quranAudioProvider.notifier)
          .refreshDownloadedSurahs(audio.selectedReciter, widget.dataset);
    });
  }

  void _openAvailableSurahsSheet(
    BuildContext context,
    QuranReciter reciter,
    bool useArabicDigits,
  ) {
    final surahNumbers = reciter.availableSurahNumbers;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetCtx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.90,
        builder: (_, sc) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Row(
                children: [
                  Icon(Icons.playlist_play_rounded, color: primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'السور المتاحة — ${reciter.nameAr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${ArabicFormatters.formatInt(surahNumbers.length, useArabicDigits: useArabicDigits)} سورة كاملة — اضغط على أي سورة للاستماع فوراً',
                          style: TextStyle(fontSize: 11.5, color: secondaryText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: sc,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: surahNumbers.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final num = surahNumbers[i];
                  final surah = widget.dataset.surahByNumber(num);
                  final numStr = ArabicFormatters.formatInt(
                    num,
                    useArabicDigits: useArabicDigits,
                  );
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor: primary.withValues(alpha: 0.14),
                      child: Text(
                        numStr,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ),
                    title: Text(
                      surah.uiNameAr,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${ArabicFormatters.formatInt(surah.ayahCount, useArabicDigits: useArabicDigits)} آية',
                      style: TextStyle(fontSize: 11.5, color: secondaryText),
                    ),
                    trailing: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).pop();
                        widget.onJumpToSurah?.call(num);
                        unawaited(
                          ref.read(quranAudioProvider.notifier).playFrom(
                                dataset: widget.dataset,
                                surahNumber: num,
                                ayahNumber: 1,
                                scope: QuranPlaybackScope.continuous,
                              ),
                        );
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 17),
                      label: const Text('استماع', style: TextStyle(fontSize: 11.5)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReciterCard({
    required QuranReciter reciter,
    required QuranReciter selected,
    required QuranAudioNotifier notifier,
    required Color primary,
    required Color secondaryText,
  }) {
    final isSelected = reciter.id == selected.id;
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: isSelected
            ? BorderSide(color: primary, width: 1.5)
            : BorderSide.none,
      ),
      child: ListTile(
        onTap: () => notifier.selectReciter(
          reciter,
          dataset: widget.dataset,
        ),
        leading: Icon(
          isSelected
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_off_rounded,
          color: isSelected ? primary : secondaryText,
        ),
        title: Text(
          reciter.nameAr,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          reciter.styleAr,
          style: TextStyle(fontSize: 11.5, color: secondaryText),
        ),
        trailing: reciter.mode == ReciterAudioMode.ayahByAyah
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'آية بآية',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              )
            : Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'سورة كاملة',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required Color secondaryText,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.watch(quranAudioProvider);
    final notifier = ref.read(quranAudioProvider.notifier);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final currentSurah = widget.dataset.surahByNumber(widget.currentSurahNumber);
    final selected = audio.selectedReciter;
    final isCurrentSurahOffline =
        audio.isSurahDownloaded(selected.id, widget.currentSurahNumber);
    final downloadedCount = audio.downloadedCountFor(selected.id);
    final isDownloading = audio.downloadingReciterId != null;

    final normQ =
        CitiesRepository.normalizeArabic(_query.trim().toLowerCase());
    final filtered = QuranReciter.catalog.where((r) {
      if (normQ.isEmpty) return true;
      final haystack = [r.nameAr, r.styleAr, ...r.searchAliases].join(' ');
      return CitiesRepository.normalizeArabic(haystack.toLowerCase())
          .contains(normQ);
    }).toList(growable: false);

    final ayahByAyahReciters = filtered
        .where((r) => r.mode == ReciterAudioMode.ayahByAyah)
        .toList(growable: false);
    final fullSurahReciters = filtered
        .where((r) => r.mode == ReciterAudioMode.fullSurah)
        .toList(growable: false);

    final totalRecitersLabel = ArabicFormatters.formatInt(
      QuranReciter.catalog.length,
      useArabicDigits: useArabicDigits,
    );

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        Row(
          children: [
            Icon(Icons.headphones_rounded, color: primary, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'قراء القرآن الكريم ($totalRecitersLabel قارئاً)',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'اختر القارئ للاستماع المباشر، أو حمّل السورة الحالية أو المصحف كاملاً للاستماع بدون إنترنت.',
          style: TextStyle(fontSize: 12, color: secondaryText, height: 1.45),
        ),
        const SizedBox(height: 12),

        // بطاقة القارئ المختار حالياً مع أزرار التحميل والإدارة السريعة
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primary.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: primary.withValues(alpha: 0.18),
                    child: Icon(Icons.mic_rounded, color: primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected.nameAr,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${selected.styleAr} • محمّل: ${ArabicFormatters.formatInt(downloadedCount, useArabicDigits: useArabicDigits)} / ${ArabicFormatters.formatInt(selected.availableSurahCount, useArabicDigits: useArabicDigits)} سورة',
                          style: TextStyle(fontSize: 11.5, color: secondaryText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!selected.supportsSurah(widget.currentSurahNumber)) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${currentSurah.uiNameAr} غير مسجّلة بصوت ${selected.nameAr}. يمكنك استعراض السور المتاحة أدناه أو اختيار قارئ آخر.',
                    style: const TextStyle(fontSize: 11.5, height: 1.4),
                  ),
                ),
              ],
              const SizedBox(height: 12),

              if (isDownloading) ...[
                Text(
                  audio.downloadLabel ?? 'جاري التحميل...',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: audio.downloadProgress.clamp(0.02, 1.0),
                    minHeight: 7,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: notifier.cancelDownload,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('إيقاف التحميل'),
                  ),
                ),
              ] else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (selected.supportsSurah(widget.currentSurahNumber))
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: isCurrentSurahOffline
                            ? null
                            : () => notifier.downloadSurah(
                                  reciter: selected,
                                  dataset: widget.dataset,
                                  surahNumber: widget.currentSurahNumber,
                                ),
                        icon: Icon(
                          isCurrentSurahOffline
                              ? Icons.check_circle_rounded
                              : Icons.download_rounded,
                          size: 17,
                        ),
                        label: Text(
                          isCurrentSurahOffline
                              ? '${currentSurah.shortNameAr} محمّلة ✓'
                              : 'تحميل ${currentSurah.shortNameAr}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    if (selected.availableSurahCount < 114)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: () => _openAvailableSurahsSheet(
                          context,
                          selected,
                          useArabicDigits,
                        ),
                        icon: const Icon(Icons.playlist_play_rounded, size: 18),
                        label: Text(
                          'السور المتاحة (${ArabicFormatters.formatInt(selected.availableSurahCount, useArabicDigits: useArabicDigits)})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: downloadedCount >= selected.availableSurahCount
                          ? null
                          : () => notifier.downloadFullMushaf(
                                reciter: selected,
                                dataset: widget.dataset,
                              ),
                      icon: const Icon(Icons.cloud_download_outlined, size: 17),
                      label: Text(
                        selected.availableSurahCount < 114
                            ? 'تحميل كل المتاح'
                            : 'تحميل المصحف كاملاً',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (downloadedCount > 0)
                      TextButton.icon(
                        onPressed: () => notifier.deleteReciterDownloads(
                          selected,
                          widget.dataset,
                        ),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          'مسح المحمّل',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // حقل بحث سريع بين الـ 24 قارئاً
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText:
                'ابحث باسم القارئ (مثل: الفقيه، الجليل، السحيم، المنشاوي)...',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 6),

        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'لا يوجد قارئ مطابق للبحث «$_query».',
                style: TextStyle(fontSize: 13, color: secondaryText),
              ),
            ),
          ),

        if (fullSurahReciters.isNotEmpty) ...[
          _buildSectionHeader(
            icon: Icons.album_rounded,
            title:
                'تلاوة سورة كاملة (${ArabicFormatters.formatInt(fullSurahReciters.length, useArabicDigits: useArabicDigits)} قراء)',
            subtitle: 'تشغيل وتحميل السور الكاملة بجودة عالية بدون إنترنت',
            accent: AppColors.gold,
            secondaryText: secondaryText,
          ),
          for (final reciter in fullSurahReciters)
            _buildReciterCard(
              reciter: reciter,
              selected: selected,
              notifier: notifier,
              primary: primary,
              secondaryText: secondaryText,
            ),
        ],

        if (ayahByAyahReciters.isNotEmpty) ...[
          _buildSectionHeader(
            icon: Icons.record_voice_over_rounded,
            title:
                'تلاوة آية بآية (${ArabicFormatters.formatInt(ayahByAyahReciters.length, useArabicDigits: useArabicDigits)} قارئاً)',
            subtitle: 'تلاوة آية محددة أو مستمرة مع تظليل الآية وتكرار للحفظ',
            accent: primary,
            secondaryText: secondaryText,
          ),
          for (final reciter in ayahByAyahReciters)
            _buildReciterCard(
              reciter: reciter,
              selected: selected,
              notifier: notifier,
              primary: primary,
              secondaryText: secondaryText,
            ),
        ],
      ],
    );
  }
}
