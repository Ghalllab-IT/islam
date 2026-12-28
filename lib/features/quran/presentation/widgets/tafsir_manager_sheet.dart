import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/quran/domain/tafsir_book.dart';
import 'package:islam/features/quran/presentation/tafsir_providers.dart';

/// نافذة إدارة التفاسير الـ 9 (3 مدمجة محلياً + 6 موسوعات قابلة للتحميل للعمل بدون إنترنت)
Future<void> showTafsirManagerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const _TafsirManagerSheet(),
  );
}

class _TafsirManagerSheet extends ConsumerWidget {
  const _TafsirManagerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(tafsirDownloadsProvider);
    final selected = ref.watch(selectedTafsirBookProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final offlineCount = TafsirBook.values
        .where((b) => downloads.isAvailableOffline(b))
        .length;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            Row(
              children: [
                Icon(Icons.library_books_rounded, color: primary, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'إدارة التفاسير (9 تفاسير معتمدة)',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'المتوفرة حالياً بدون إنترنت: $offlineCount من ${TafsirBook.values.length}',
                        style: TextStyle(fontSize: 12, color: secondaryText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'تفسير ابن كثير المختصر، التفسير الميسّر، وتفسير السعدي مدمجة داخل التطبيق وتعمل دائماً بدون إنترنت. يمكنك تحميل أيٍّ من الموسوعات الـ 6 أدناه مرة واحدة ليُحفظ على جهازك ويعمل بدون إنترنت للأبد.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.55,
                  color: secondaryText,
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (final book in TafsirBook.values)
              _TafsirBookTile(
                book: book,
                isSelected: selected == book,
                isOffline: downloads.isAvailableOffline(book),
                progress: downloads.progressFor(book),
                errorText: downloads.errorFor(book),
                primary: primary,
                secondaryText: secondaryText,
              ),
          ],
        );
      },
    );
  }
}

class _TafsirBookTile extends ConsumerWidget {
  const _TafsirBookTile({
    required this.book,
    required this.isSelected,
    required this.isOffline,
    required this.progress,
    required this.errorText,
    required this.primary,
    required this.secondaryText,
  });

  final TafsirBook book;
  final bool isSelected;
  final bool isOffline;
  final double? progress;
  final String? errorText;
  final Color primary;
  final Color secondaryText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDownloading = progress != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isSelected
            ? BorderSide(color: primary, width: 1.5)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          ref.read(selectedTafsirBookProvider.notifier).select(book);
        },
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isOffline
                          ? primary.withValues(alpha: 0.12)
                          : AppColors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isOffline
                          ? Icons.offline_pin_rounded
                          : Icons.cloud_download_outlined,
                      color: isOffline ? primary : AppColors.gold,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.fullTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${book.author} • ${book.approxSizeLabel}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (book.isBundledOffline)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'مدمج',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    )
                  else if (isDownloading)
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.6,
                        color: primary,
                      ),
                    )
                  else if (isOffline)
                    IconButton(
                      tooltip: 'حذف النسخة المحفوظة',
                      onPressed: () async {
                        await ref
                            .read(tafsirDownloadsProvider.notifier)
                            .deleteBook(book);
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.redAccent,
                        size: 21,
                      ),
                    )
                  else
                    FilledButton.tonal(
                      onPressed: () {
                        ref
                            .read(tafsirDownloadsProvider.notifier)
                            .downloadBook(book);
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: const Text(
                        'تحميل',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              if (isDownloading) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'جاري التحميل والضغط للعمل بدون إنترنت... ${(progress! * 100).round()}%',
                  style: TextStyle(fontSize: 11, color: secondaryText),
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 6),
                Text(
                  errorText!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
