import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/app_update_service.dart';
import 'package:islam/core/theme/app_colors.dart';

/// شريط تحديث أنيق وخفيف يظهر تلقائياً في الشاشة الرئيسية فقط عند توفر إصدار أحدث واتصال بالإنترنت
class AppUpdateBanner extends ConsumerWidget {
  const AppUpdateBanner({
    super.key,
    this.previewOverrideState,
  });

  /// اختياري للمعاينة والاختبارات دون استدعاء الشبكة
  final AppUpdateState? previewOverrideState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watched = ref.watch(appUpdateProvider);
    final state = previewOverrideState ?? watched;
    if (!state.shouldShowHomeBanner) return const SizedBox.shrink();
    final info = state.latestInfo;
    if (info == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final target = state.recommendedDownload;
    final pct = (state.downloadProgress * 100).round();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0E3A30), Color(0xFF153447)]
              : const [Color(0xFFECF8F4), Color(0xFFFDF7E7)],
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: isDark ? 0.55 : 0.65),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.emerald.withValues(alpha: isDark ? 0.35 : 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.system_update_rounded,
                  color: isDark ? AppColors.gold : AppColors.emerald,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تحديث جديد لتطبيق إسلام (${info.version})',
                      style: TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.emeraldDark,
                      ),
                    ),
                    Text(
                      state.isDownloading
                          ? 'جارٍ تنزيل التحديث داخل التطبيق ($pct%)...'
                          : (state.needsInstallPermission
                              ? 'بعد تفعيل السماح، اضغط تثبيت لإكمال التحديث'
                              : 'تحديث تلقائي مباشر مع الحفاظ على جميع بياناتك${target != null ? ' • ${target.sizeMb.toStringAsFixed(1)} MB' : ''}'),
                      style: TextStyle(
                        fontSize: 11.2,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!state.isDownloading)
                IconButton(
                  tooltip: 'إخفاء التنبيه',
                  visualDensity: VisualDensity.compact,
                  onPressed: previewOverrideState != null
                      ? null
                      : () => ref
                          .read(appUpdateProvider.notifier)
                          .dismissBannerForCurrentLatest(),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
            ],
          ),
          if (state.isDownloading) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: state.downloadProgress > 0 ? state.downloadProgress : null,
                minHeight: 5,
                color: AppColors.emerald,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  onPressed: previewOverrideState != null
                      ? null
                      : () => ref
                          .read(appUpdateProvider.notifier)
                          .downloadAndInstall(),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: Text(
                    state.needsInstallPermission
                        ? 'تثبيت التحديث الآن'
                        : 'تحديث تلقائي',
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => showAppUpdateSheet(
                    context,
                    overrideState: previewOverrideState,
                  ),
                  child: const Text(
                    'ما الجديد؟',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
          if (state.errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              state.errorMessage!,
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.redAccent.shade100 : Colors.red.shade800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// نافذة عرض تفاصيل التحديث الجديد وسجل المزايا مع زر التحديث التلقائي
Future<void> showAppUpdateSheet(
  BuildContext context, {
  AppUpdateState? overrideState,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final watched = ref.watch(appUpdateProvider);
        final state = overrideState ?? watched;
        final info = state.latestInfo;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
        final target = state.recommendedDownload;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: primary.withValues(alpha: 0.14),
                    child: Icon(Icons.system_update_rounded, color: primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info != null && state.hasUpdate
                              ? 'يتوفر تحديث جديد (${info.version})'
                              : 'تحديثات تطبيق إسلام',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'إصدارك الحالي: ${state.installedVersion}${target != null ? ' • ${target.abiLabel}' : ''}',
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
                ],
              ),
              const SizedBox(height: 14),
              if (info != null && info.changelogAr.isNotEmpty) ...[
                Text(
                  'أبرز ما في الإصدار ${info.version}:',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final line in info.changelogAr)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            line,
                            style: const TextStyle(fontSize: 13, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (state.isDownloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: state.downloadProgress > 0
                      ? state.downloadProgress
                      : null,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 6),
                Text(
                  'جارٍ التنزيل (${(state.downloadProgress * 100).round()}%)...',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
              if (state.statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.statusMessage!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (state.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.errorMessage!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color:
                        isDark ? Colors.redAccent.shade100 : Colors.red.shade800,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: state.hasUpdate
                    ? FilledButton.icon(
                        onPressed: state.isDownloading || overrideState != null
                            ? null
                            : () => ref
                                .read(appUpdateProvider.notifier)
                                .downloadAndInstall(),
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          state.needsInstallPermission
                              ? 'تثبيت التحديث المحمّل الآن'
                              : 'تحميل وتثبيت التحديث الآن (${target?.sizeMb.toStringAsFixed(1) ?? ''} MB)',
                        ),
                      )
                    : OutlinedButton.icon(
                        onPressed: state.isChecking || overrideState != null
                            ? null
                            : () => ref
                                .read(appUpdateProvider.notifier)
                                .checkForUpdates(manual: true),
                        icon: state.isChecking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: const Text('التحقق من وجود تحديثات الآن'),
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
