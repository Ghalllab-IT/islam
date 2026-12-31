import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شريط الصلوات الستة (الفجر، الشروق، الظهر، العصر، المغرب، العشاء) + منتصف الليل والثلث الأخير
class PrayerTimesStrip extends StatelessWidget {
  const PrayerTimesStrip({
    super.key,
    required this.schedule,
    required this.highlightedPrayer,
    required this.alertModes,
    required this.use24Hour,
    required this.useArabicDigits,
    required this.onPrayerTap,
    this.calculationMethod,
    this.onCalculationMethodTap,
  });

  final DailyPrayerSchedule schedule;
  final AppPrayer? highlightedPrayer;
  final Map<AppPrayer, PrayerAlertMode> alertModes;
  final bool use24Hour;
  final bool useArabicDigits;
  final ValueChanged<AppPrayer> onPrayerTap;
  final PrayerCalculationMethod? calculationMethod;
  final VoidCallback? onCalculationMethodTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    final midnightStr = ArabicFormatters.formatTime(
      schedule.middleOfTheNight,
      use24Hour: use24Hour,
      useArabicDigits: useArabicDigits,
    );
    final lastThirdStr = ArabicFormatters.formatTime(
      schedule.lastThirdOfTheNight,
      use24Hour: use24Hour,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        child: Column(
          children: [
            // صف الصلوات الستة
            Row(
              children: schedule.entries.map((entry) {
                final prayer = entry.prayer;
                final isNext = highlightedPrayer == prayer;
                final mode = alertModes[prayer] ?? PrayerAlertMode.adhan;
                final parts = ArabicFormatters.splitTime(
                  entry.time,
                  use24Hour: use24Hour,
                  useArabicDigits: useArabicDigits,
                );

                return Expanded(
                  child: InkWell(
                    onTap: () => onPrayerTap(prayer),
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isNext
                            ? primary.withValues(alpha: isDark ? 0.22 : 0.11)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: isNext
                            ? Border.all(
                                color: primary.withValues(alpha: 0.55),
                                width: 1.3,
                              )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            prayer.arabicName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  isNext ? FontWeight.w700 : FontWeight.w600,
                              color: isNext
                                  ? primary
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Icon(
                            _iconForPrayer(prayer),
                            size: 21,
                            color: _colorForPrayer(prayer, isNext, isDark),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              parts.time,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isNext ? primary : null,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (parts.period.isNotEmpty)
                            Text(
                              parts.period,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Icon(
                            _alertIconForMode(mode),
                            size: 13,
                            color: mode.isEnabled
                                ? primary.withValues(alpha: 0.85)
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                        .withValues(alpha: 0.45)
                                    : AppColors.lightTextSecondary
                                        .withValues(alpha: 0.45)),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Divider(),
            ),

            // شريط منتصف الليل والثلث الأخير من الليل
            Row(
              children: [
                Expanded(
                  child: _NightTimePill(
                    label: l10n.midnight,
                    time: midnightStr,
                    icon: Icons.bedtime_outlined,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _NightTimePill(
                    label: l10n.lastThird,
                    time: lastThirdStr,
                    icon: Icons.auto_awesome_outlined,
                    isDark: isDark,
                  ),
                ),
              ],
            ),

            // شارة التقويم المفعّل (قابلة للضغط لتبديل التقويم بلمسة واحدة)
            if (calculationMethod != null) ...[
              const SizedBox(height: 8),
              Center(
                child: InkWell(
                  onTap: onCalculationMethodTap,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.14 : 0.07),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: primary.withValues(alpha: isDark ? 0.30 : 0.18),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 13.5,
                          color: primary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'الحساب: ${calculationMethod!.arabicName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                        if (onCalculationMethodTap != null) ...[
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 15,
                            color: primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static IconData _iconForPrayer(AppPrayer prayer) {
    switch (prayer) {
      case AppPrayer.fajr:
        return Icons.wb_twilight_rounded;
      case AppPrayer.sunrise:
        return Icons.wb_sunny_outlined;
      case AppPrayer.dhuhr:
        return Icons.wb_sunny_rounded;
      case AppPrayer.asr:
        return Icons.wb_cloudy_rounded;
      case AppPrayer.maghrib:
        return Icons.nights_stay_outlined;
      case AppPrayer.isha:
        return Icons.dark_mode_rounded;
    }
  }

  static Color _colorForPrayer(AppPrayer prayer, bool isNext, bool isDark) {
    if (isNext) {
      return isDark ? AppColors.emeraldLight : AppColors.emerald;
    }
    switch (prayer) {
      case AppPrayer.fajr:
        return const Color(0xFF5C6BC0);
      case AppPrayer.sunrise:
        return const Color(0xFFE69A42);
      case AppPrayer.dhuhr:
        return const Color(0xFFD9A12B);
      case AppPrayer.asr:
        return const Color(0xFF4F8DA6);
      case AppPrayer.maghrib:
        return const Color(0xFFD66A4A);
      case AppPrayer.isha:
        return isDark ? const Color(0xFF90B4D8) : AppColors.navy;
    }
  }

  static IconData _alertIconForMode(PrayerAlertMode mode) {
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

class _NightTimePill extends StatelessWidget {
  const _NightTimePill({
    required this.label,
    required this.time,
    required this.icon,
    required this.isDark,
  });

  final String label;
  final String time;
  final IconData icon;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.navySurfaceElevated : AppColors.lightBackground;
    final accent = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '$label : ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          Text(
            time,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
