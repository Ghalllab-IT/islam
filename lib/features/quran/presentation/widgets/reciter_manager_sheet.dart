import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';

/// فتح نافذة اختيار القارئ وإدارة التحميل الصوتي للعمل بدون إنترنت (٢١ قارئاً)
Future<void> showReciterManagerSheet({
  required BuildContext context,
  required QuranDataset dataset,
  required int currentSurahNumber,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) => _ReciterManagerSheetBody(
        dataset: dataset,
        currentSurahNumber: currentSurahNumber,
        scrollController: scrollController,
      ),
    ),
  );
}

class _ReciterManagerSheetBody extends ConsumerStatefulWidget {
  const _ReciterManagerSheetBody({
    required this.dataset,
    required this.currentSurahNumber,
    required this.scrollController,
  });

  final QuranDataset dataset;
  final int currentSurahNumber;
  final ScrollController scrollController;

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
      return CitiesRepository.normalizeArabic(
        '${r.nameAr} ${r.styleAr}'.toLowerCase(),
      ).contains(normQ);
    }).toList(growable: false);

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        Row(
          children: [
            Icon(Icons.headphones_rounded, color: primary, size: 22),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'قراء القرآن الكريم (٢١ قارئاً)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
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
                      label: const Text(
                        'تحميل المصحف كاملاً',
                        style: TextStyle(fontSize: 12),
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

        // حقل بحث سريع بين الـ 21 قارئاً
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'ابحث باسم القارئ (مثل: المنشاوي، الحصري، اللحيدان، إسلام صبحي)...',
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
        const SizedBox(height: 10),

        for (final reciter in filtered)
          Card(
            margin: const EdgeInsets.only(bottom: 7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: reciter.id == selected.id
                  ? BorderSide(color: primary, width: 1.5)
                  : BorderSide.none,
            ),
            child: ListTile(
              onTap: () => notifier.selectReciter(
                reciter,
                dataset: widget.dataset,
              ),
              leading: Icon(
                reciter.id == selected.id
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: reciter.id == selected.id ? primary : secondaryText,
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
          ),
      ],
    );
  }
}
