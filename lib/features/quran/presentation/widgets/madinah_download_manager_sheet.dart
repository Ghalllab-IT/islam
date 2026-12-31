import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/data/madinah_mushaf_service.dart';
import 'package:islam/features/quran/presentation/madinah_mushaf_provider.dart';

/// مدير تحميل صفحات مصحف المدينة النبوية الأصلي (1405هـ — 604 صفحة)
/// يدعم: التحميل الكامل بضغطة واحدة، الإيقاف المؤقت والاستئناف، عرض المساحة، والحذف لتوفير المساحة
Future<void> showMadinahDownloadManagerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const _MadinahDownloadManagerSheet(),
  );
}

class _MadinahDownloadManagerSheet extends ConsumerWidget {
  const _MadinahDownloadManagerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(madinahMushafProvider);
    final notifier = ref.read(madinahMushafProvider.notifier);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final downloadedStr = ArabicFormatters.formatInt(
      state.downloadedCount,
      useArabicDigits: useArabicDigits,
    );
    final totalStr = ArabicFormatters.formatInt(
      MadinahMushafService.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final percentStr = ArabicFormatters.formatInt(
      (state.progress * 100).round(),
      useArabicDigits: useArabicDigits,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.menu_book_rounded, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مصحف المدينة النبوية (1405هـ)',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'مجمع الملك فهد • خط الشيخ عثمان طه • يعمل بدون إنترنت بعد التحميل',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // بطاقة التقدم والمساحة
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: primary.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      state.isComplete
                          ? 'مكتمل — جاهز بالكامل بدون إنترنت'
                          : 'تم حفظ $downloadedStr من $totalStr صفحة ($percentStr%)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      state.diskSizeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: state.progress,
                    minHeight: 8,
                    backgroundColor: primary.withValues(alpha: 0.14),
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  state.isComplete
                      ? 'جميع صفحات المصحف الـ 604 محفوظة محلياً بدقة عالية وتعمل دون حاجة للإنترنت.'
                      : 'الحجم الإجمالي لكامل المصحف ~35 م.ب فقط. كما تُحفظ كل صفحة تفتحها تلقائياً عند القراءة.',
                  style: TextStyle(fontSize: 11.5, color: muted, height: 1.45),
                ),
              ],
            ),
          ),

          if (state.bulkErrorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                state.bulkErrorMessage!,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.orange.shade200 : Colors.orange.shade900,
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          // أزرار التحكم (تحميل / إيقاف مؤقت / استئناف / حذف)
          Row(
            children: [
              if (!state.isComplete)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: state.isBulkDownloading
                        ? notifier.pauseFullDownload
                        : notifier.startOrResumeFullDownload,
                    icon: Icon(
                      state.isBulkDownloading
                          ? Icons.pause_rounded
                          : (state.downloadedCount > 0
                              ? Icons.play_arrow_rounded
                              : Icons.download_rounded),
                    ),
                    label: Text(
                      state.isBulkDownloading
                          ? 'إيقاف مؤقت'
                          : (state.downloadedCount > 0
                              ? 'استئناف التحميل'
                              : 'تحميل المصحف كاملاً'),
                    ),
                  ),
                ),
              if (state.downloadedCount > 0) ...[
                if (!state.isComplete) const SizedBox(width: 10),
                Expanded(
                  flex: state.isComplete ? 1 : 0,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(
                        color: Colors.redAccent.withValues(alpha: 0.45),
                      ),
                    ),
                    onPressed: state.isBulkDownloading
                        ? null
                        : () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('حذف صفحات مصحف المدينة؟'),
                                content: Text(
                                  'سيتم حذف $downloadedStr صفحة محمّلة (${state.diskSizeLabel}) لتوفير المساحة، ويمكنك إعادة تحميلها في أي وقت.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('إلغاء'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.redAccent,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('حذف'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              await notifier.deleteAllCachedPages();
                            }
                          },
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                    label: Text(
                      state.isComplete ? 'حذف لتوفير المساحة' : 'حذف المحفوظ',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
