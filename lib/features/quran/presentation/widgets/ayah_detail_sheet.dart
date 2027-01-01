import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/data/tafsir_manager_service.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/tafsir_book.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/tafsir_providers.dart';
import 'package:islam/features/quran/presentation/widgets/ayah_image_card_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/tafsir_manager_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// نافذة تفاصيل الآية: 9 تفاسير معتمدة (3 محلية + 6 قابلة للتحميل بدون إنترنت) + النسخ + المشاركة المصوّرة + العلامات + التلاوة
Future<void> showAyahDetailSheet({
  required BuildContext context,
  required QuranSurah surah,
  required QuranAyah ayah,
  VoidCallback? onPlaySingleAyah,
  VoidCallback? onPlayFromAyah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _AyahDetailSheet(
      surah: surah,
      ayah: ayah,
      onPlaySingleAyah: onPlaySingleAyah,
      onPlayFromAyah: onPlayFromAyah,
    ),
  );
}

class _AyahDetailSheet extends ConsumerStatefulWidget {
  const _AyahDetailSheet({
    required this.surah,
    required this.ayah,
    this.onPlaySingleAyah,
    this.onPlayFromAyah,
  });

  final QuranSurah surah;
  final QuranAyah ayah;
  final VoidCallback? onPlaySingleAyah;
  final VoidCallback? onPlayFromAyah;

  @override
  ConsumerState<_AyahDetailSheet> createState() => _AyahDetailSheetState();
}

class _AyahDetailSheetState extends ConsumerState<_AyahDetailSheet> {
  late TafsirBook _selectedBook;
  late Future<TafsirFetchResult> _tafsirFuture;

  @override
  void initState() {
    super.initState();
    _selectedBook = ref.read(selectedTafsirBookProvider);
    _tafsirFuture = _loadTafsir(_selectedBook);
  }

  Future<TafsirFetchResult> _loadTafsir(TafsirBook book) async {
    final repo = ref.read(quranRepositoryProvider);
    final s = widget.surah.number;
    final a = widget.ayah.ayahNumber;

    switch (book) {
      case TafsirBook.ibnKathir:
        return TafsirFetchResult(
          text: await repo.getIbnKathir(s, a),
          fromOffline: true,
        );
      case TafsirBook.muyassar:
        return TafsirFetchResult(
          text: await repo.getMuyassar(s, a),
          fromOffline: true,
        );
      case TafsirBook.saadi:
        return TafsirFetchResult(
          text: await repo.getSaadi(s, a),
          fromOffline: true,
        );
      case TafsirBook.ibnAtiyyah:
      case TafsirBook.tabari:
      case TafsirBook.nasafi:
      case TafsirBook.zadAlMasir:
      case TafsirBook.adwaAlBayan:
      case TafsirBook.tahrirTanwir:
        return ref.read(tafsirManagerServiceProvider).fetchDownloadedOrOnline(
              book: book,
              surahNumber: s,
              ayahNumber: a,
            );
    }
  }

  void _switchBook(TafsirBook next) {
    if (_selectedBook == next) return;
    ref.read(selectedTafsirBookProvider.notifier).select(next);
    setState(() {
      _selectedBook = next;
      _tafsirFuture = _loadTafsir(next);
    });
  }

  Future<void> _copyText(String text, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(confirmation)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final bookmarks = ref.watch(bookmarksProvider);
    final downloads = ref.watch(tafsirDownloadsProvider);
    final gharibAsync = ref.watch(quranGharibProvider);
    final gharibEntries = gharibAsync.value?.forAyah(
          widget.surah.number,
          widget.ayah.ayahNumber,
        ) ??
        const [];
    final globalSelected = ref.watch(selectedTafsirBookProvider);
    if (globalSelected != _selectedBook) {
      _selectedBook = globalSelected;
      _tafsirFuture = _loadTafsir(_selectedBook);
    }

    final isBookmarked = bookmarks.any((b) => b.key == widget.ayah.key);
    final isSelectedOffline = downloads.isAvailableOffline(_selectedBook);
    final activeProgress = downloads.progressFor(_selectedBook);

    final ayahNumStr = ArabicFormatters.formatInt(
      widget.ayah.ayahNumber,
      useArabicDigits: useArabicDigits,
    );
    final pageStr = ArabicFormatters.formatInt(
      widget.ayah.page,
      useArabicDigits: useArabicDigits,
    );
    final juzStr = ArabicFormatters.formatInt(
      widget.ayah.juz,
      useArabicDigits: useArabicDigits,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
          children: [
            // شريط العنوان وزر العلامة المرجعية
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.surah.uiNameAr} • ${l10n.ayahNumberLabel(ayahNumStr)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${l10n.pageNumber(pageStr)} • ${l10n.juzNumber(juzStr)}${widget.ayah.hasSajdah ? ' • ${l10n.sajdahMark}' : ''}',
                        style: TextStyle(fontSize: 12, color: secondaryText),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () async {
                    final added = await ref
                        .read(bookmarksProvider.notifier)
                        .toggleBookmark(
                          surah: widget.surah,
                          ayah: widget.ayah,
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          added ? l10n.bookmarkSaved : l10n.bookmarkRemoved,
                        ),
                      ),
                    );
                  },
                  tooltip:
                      isBookmarked ? l10n.removeBookmark : l10n.bookmarkAyah,
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isBookmarked ? AppColors.gold : primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // صندوق عرض الآية بالخط العثماني
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.navySurfaceElevated
                    : const Color(0xFFFBF5E6),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.55),
                ),
              ),
              child: SelectableText(
                '﴿ ${widget.ayah.uthmaniText} ﴾',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'KfgqpcHafs',
                  fontFamilyFallback: ['AmiriQuran'],
                  fontSize: 22,
                  height: 2.0,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // أزرار التلاوة (آية فقط / مستمر) والنسخ والمشاركة
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.onPlaySingleAyah != null)
                  _AyahActionChip(
                    icon: Icons.volume_up_rounded,
                    label: 'تلاوة الآية فقط',
                    primary: AppColors.gold,
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onPlaySingleAyah?.call();
                    },
                  ),
                if (widget.onPlayFromAyah != null)
                  _AyahActionChip(
                    icon: Icons.play_circle_filled_rounded,
                    label: 'استمع مستمراً من هنا',
                    primary: primary,
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onPlayFromAyah?.call();
                    },
                  ),
                _AyahActionChip(
                  icon: Icons.copy_rounded,
                  label: l10n.copyWithTashkeel,
                  primary: primary,
                  onTap: () => _copyText(
                    widget.ayah.formattedWithTashkeel(widget.surah.nameAr),
                    '${l10n.copiedSuccess} (بالتشكيل)',
                  ),
                ),
                _AyahActionChip(
                  icon: Icons.text_fields_rounded,
                  label: l10n.copyWithoutTashkeel,
                  primary: primary,
                  onTap: () => _copyText(
                    widget.ayah.formattedWithoutTashkeel(widget.surah.nameAr),
                    '${l10n.copiedSuccess} (بدون تشكيل)',
                  ),
                ),
                _AyahActionChip(
                  icon: Icons.share_outlined,
                  label: l10n.shareAsText,
                  primary: primary,
                  onTap: () => SharePlus.instance.share(
                    ShareParams(
                      text: widget.ayah
                          .formattedWithTashkeel(widget.surah.nameAr),
                    ),
                  ),
                ),
                _AyahActionChip(
                  icon: Icons.image_outlined,
                  label: l10n.shareAsImageCard,
                  primary: primary,
                  onTap: () {
                    Navigator.of(context).pop();
                    showAyahImageCardSheet(
                      context: context,
                      surah: widget.surah,
                      ayah: widget.ayah,
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 16),

            // قسم معاني الكلمات الغريبة للآية (السراج في بيان غريب القرآن) — مفيد لجميع المصاحف وخاصة مصحف المدينة المصوّر
            if (gharibEntries.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.navySurfaceElevated
                      : const Color(0xFFF3F8F6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_stories_rounded,
                          size: 17,
                          color: primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'غريب كلمات الآية (السراج)',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < gharibEntries.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 12,
                          color: secondaryText.withValues(alpha: 0.18),
                        ),
                      RichText(
                        textDirection: TextDirection.rtl,
                        text: TextSpan(
                          style: DefaultTextStyle.of(context).style.copyWith(
                                fontSize: 14,
                                height: 1.65,
                              ),
                          children: [
                            TextSpan(
                              text: '${gharibEntries[i].word}: ',
                              style: TextStyle(
                                fontFamily: 'KfgqpcHafs',
                                fontFamilyFallback: const ['AmiriQuran'],
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF6CDAC0)
                                    : const Color(0xFF1A5A7A),
                              ),
                            ),
                            TextSpan(text: gharibEntries[i].meaning),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            const Divider(),
            const SizedBox(height: 8),

            // عنوان قسم التفاسير وزر مدير التحميل
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: primary, size: 19),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'التفسير (9 تفاسير معتمدة)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => showTafsirManagerSheet(context),
                  icon: const Icon(Icons.download_for_offline_outlined, size: 17),
                  label: const Text(
                    'إدارة التفاسير',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // شريط التبديل السريع بين التفاسير التسعة
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: TafsirBook.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 7),
                itemBuilder: (context, index) {
                  final book = TafsirBook.values[index];
                  final selected = book == _selectedBook;
                  final offline = downloads.isAvailableOffline(book);
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) => _switchBook(book),
                    avatar: Icon(
                      offline
                          ? Icons.offline_pin_rounded
                          : Icons.cloud_download_outlined,
                      size: 15,
                      color: selected
                          ? primary
                          : (offline ? primary : AppColors.gold),
                    ),
                    label: Text(
                      book.shortTitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // اسم التفسير الكامل ومؤلفه + زر حفظ محلي سريع للموسوعات غير المحمّلة
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_selectedBook.fullTitle} — ${_selectedBook.author}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: secondaryText,
                    ),
                  ),
                ),
                if (!isSelectedOffline && activeProgress == null)
                  TextButton.icon(
                    onPressed: () async {
                      final ok = await ref
                          .read(tafsirDownloadsProvider.notifier)
                          .downloadBook(_selectedBook);
                      if (ok && mounted) {
                        setState(() {
                          _tafsirFuture = _loadTafsir(_selectedBook);
                        });
                      }
                    },
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text(
                      'حفظ بدون نت',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),

            if (activeProgress != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: activeProgress,
                  minHeight: 6,
                  color: primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'جاري تحميل ${_selectedBook.shortTitle} للعمل بدون إنترنت... ${(activeProgress * 100).round()}%',
                style: TextStyle(fontSize: 11.5, color: secondaryText),
              ),
            ],
            const SizedBox(height: 10),

            // نص التفسير
            FutureBuilder<TafsirFetchResult>(
              future: _tafsirFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final result = snapshot.data ??
                    const TafsirFetchResult(text: '', fromOffline: true);

                if (result.isNetworkError) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkCard
                          : AppColors.lightBackground,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 32,
                          color: secondaryText,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'تفسير «${_selectedBook.shortTitle}» غير محمّل على جهازك بعد ويحتاج اتصالاً بالإنترنت لتحميله مرة واحدة.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: secondaryText,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () {
                                setState(() {
                                  _tafsirFuture = _loadTafsir(_selectedBook);
                                });
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('إعادة المحاولة'),
                            ),
                            FilledButton.icon(
                              onPressed: () => showTafsirManagerSheet(context),
                              icon: const Icon(Icons.download_rounded, size: 17),
                              label: const Text('إدارة التحميل'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }

                final text = ArabicFormatters.sanitizeForCairoFont(
                  result.text.trim(),
                );
                final emptyMsg = _selectedBook == TafsirBook.adwaAlBayan
                    ? 'لم يذكر الشيخ الشنقيطي رحمه الله تعليقاً مستقلاً على هذه الآية في «أضواء البيان»، إذ يقتصر كتابه على الآيات التي يُبيّن بعضها بعضاً.'
                    : 'لا يتوفر تفسير منفصل لهذه الآية في هذا الكتاب.';

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkCard
                        : AppColors.lightBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color:
                          isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        text.isEmpty ? emptyMsg : text,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.9,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (text.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () => _copyText(
                              '﴿${widget.ayah.uthmaniText}﴾ [${widget.surah.nameAr}: ${widget.ayah.ayahNumber}]\n\n${_selectedBook.fullTitle}:\n$text',
                              'تم نسخ الآية مع التفسير',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text(
                              'نسخ التفسير',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _AyahActionChip extends StatelessWidget {
  const _AyahActionChip({
    required this.icon,
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, size: 16, color: primary),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
