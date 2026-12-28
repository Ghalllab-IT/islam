import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/ayah_image_card_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// نافذة تفاصيل الآية: مختصر تفسير ابن كثير + التفسير الميسّر + النسخ بالتشكيل/بدونه + المشاركة النصية والمصوّرة + العلامات
Future<void> showAyahDetailSheet({
  required BuildContext context,
  required QuranSurah surah,
  required QuranAyah ayah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _AyahDetailSheet(surah: surah, ayah: ayah),
  );
}

enum _TafsirSource { ibnKathir, muyassar }

class _AyahDetailSheet extends ConsumerStatefulWidget {
  const _AyahDetailSheet({required this.surah, required this.ayah});

  final QuranSurah surah;
  final QuranAyah ayah;

  @override
  ConsumerState<_AyahDetailSheet> createState() => _AyahDetailSheetState();
}

class _AyahDetailSheetState extends ConsumerState<_AyahDetailSheet> {
  _TafsirSource _source = _TafsirSource.ibnKathir;
  late Future<String> _tafsirFuture;

  @override
  void initState() {
    super.initState();
    _tafsirFuture = _loadSelectedTafsir();
  }

  Future<String> _loadSelectedTafsir() {
    final repo = ref.read(quranRepositoryProvider);
    return _source == _TafsirSource.ibnKathir
        ? repo.getIbnKathir(widget.surah.number, widget.ayah.ayahNumber)
        : repo.getMuyassar(widget.surah.number, widget.ayah.ayahNumber);
  }

  void _switchSource(_TafsirSource next) {
    if (_source == next) return;
    setState(() {
      _source = next;
      _tafsirFuture = _loadSelectedTafsir();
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
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final bookmarks = ref.watch(bookmarksProvider);
    final isBookmarked = bookmarks.any((b) => b.key == widget.ayah.key);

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
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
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
                        '${widget.surah.nameAr} • ${l10n.ayahNumberLabel(ayahNumStr)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${l10n.pageNumber(pageStr)} • ${l10n.juzNumber(juzStr)}${widget.ayah.hasSajdah ? ' • ${l10n.sajdahMark}' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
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
                  fontFamily: 'AmiriQuran',
                  fontSize: 22,
                  height: 2.0,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // أزرار النسخ (بالتشكيل / بدون تشكيل) والمشاركة (نص / صورة)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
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

            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 12),

            // تبديل التفسير المحلي (ابن كثير المختصر / التفسير الميسّر)
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<_TafsirSource>(
                segments: [
                  ButtonSegment(
                    value: _TafsirSource.ibnKathir,
                    label: Text(l10n.tafsirIbnKathir),
                    icon: const Icon(Icons.menu_book_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: _TafsirSource.muyassar,
                    label: Text(l10n.tafsirMuyassar),
                    icon: const Icon(Icons.auto_stories_rounded, size: 17),
                  ),
                ],
                selected: {_source},
                onSelectionChanged: (v) => _switchSource(v.first),
              ),
            ),
            const SizedBox(height: 14),

            // نص التفسير
            FutureBuilder<String>(
              future: _tafsirFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final text = (snapshot.data ?? '').trim();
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
                  child: SelectableText(
                    text.isEmpty ? 'لا يتوفر تفسير لهذه الآية حالياً.' : text,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.9,
                      fontWeight: FontWeight.w500,
                    ),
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
