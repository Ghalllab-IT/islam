import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/l10n/app_localizations.dart';

/// نافذة سريعة لتبديل نمط التنبيه لصلاة محددة (أذان كامل / تكبيرة / تنبيه لطيف / صامت)
Future<void> showSinglePrayerAlertSheet(
  BuildContext context,
  AppPrayer prayer,
) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _SinglePrayerAlertSheet(prayer: prayer),
  );
}

/// نافذة شاملة لضبط تنبيهات الصلوات الستة دفعة واحدة
Future<void> showAllPrayersAlertSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const _AllPrayersAlertSheet(),
  );
}

class _SinglePrayerAlertSheet extends ConsumerWidget {
  const _SinglePrayerAlertSheet({required this.prayer});

  final AppPrayer prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final currentMode = settings.alertModeFor(prayer);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'تنبيه ${prayer == AppPrayer.sunrise ? 'الشروق' : 'صلاة ${prayer.arabicName}'}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'اختر نوع التنبيه الصوتي عند دخول الوقت:',
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 14),
          for (final mode in PrayerAlertMode.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () async {
                  await ref
                      .read(settingsProvider.notifier)
                      .setAlertMode(prayer, mode);
                  if (context.mounted) Navigator.of(context).pop();
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: currentMode == mode
                        ? primary
                        : (isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                    width: currentMode == mode ? 1.5 : 1,
                  ),
                ),
                tileColor: currentMode == mode
                    ? primary.withValues(alpha: isDark ? 0.16 : 0.08)
                    : null,
                leading: Icon(
                  _iconFor(mode),
                  color: currentMode == mode ? primary : null,
                ),
                title: Text(
                  mode.arabicLabel,
                  style: TextStyle(
                    fontWeight:
                        currentMode == mode ? FontWeight.w700 : FontWeight.w600,
                    color: currentMode == mode ? primary : null,
                  ),
                ),
                trailing: currentMode == mode
                    ? Icon(Icons.check_circle_rounded, color: primary)
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  static IconData _iconFor(PrayerAlertMode mode) {
    switch (mode) {
      case PrayerAlertMode.adhan:
        return Icons.volume_up_rounded;
      case PrayerAlertMode.takbir:
        return Icons.campaign_rounded;
      case PrayerAlertMode.gentle:
        return Icons.notifications_active_rounded;
      case PrayerAlertMode.silent:
        return Icons.notifications_off_outlined;
    }
  }
}

class _AllPrayersAlertSheet extends ConsumerWidget {
  const _AllPrayersAlertSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.prayerAlertsPerPrayer,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final prayer in AppPrayer.values)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                prayer.arabicName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: settings.alertModeFor(prayer).isEnabled
                      ? primary.withValues(alpha: 0.14)
                      : (isDark
                          ? AppColors.navySurfaceElevated
                          : AppColors.lightBackground),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      settings.alertModeFor(prayer).arabicLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: settings.alertModeFor(prayer).isEnabled
                            ? primary
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: primary,
                    ),
                  ],
                ),
              ),
              onTap: () => showSinglePrayerAlertSheet(context, prayer),
            ),
        ],
      ),
    );
  }
}
