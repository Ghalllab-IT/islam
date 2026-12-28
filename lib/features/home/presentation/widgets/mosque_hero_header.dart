import 'package:flutter/material.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/theme/prayer_sky_palette.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/home/presentation/widgets/mosque_silhouette_painter.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/l10n/app_localizations.dart';

/// الهيدر التفاعلي العلوي (المسجد + العدّاد الحي + المدينة + عدّاد رمضان)
class MosqueHeroHeader extends StatelessWidget {
  const MosqueHeroHeader({
    super.key,
    required this.status,
    required this.location,
    required this.ramadanInfo,
    required this.useArabicDigits,
    required this.onLocationTap,
    required this.onThemeToggle,
    required this.onNotificationsTap,
    required this.onShareRamadan,
  });

  final ActivePrayerStatus status;
  final CityLocation location;
  final RamadanCountdownInfo ramadanInfo;
  final bool useArabicDigits;
  final VoidCallback onLocationTap;
  final VoidCallback onThemeToggle;
  final VoidCallback onNotificationsTap;
  final VoidCallback onShareRamadan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = PrayerSkyPalette.forPhase(status.dayPhase);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.paddingOf(context).top;

    final statusLabel = status.isElapsedWindow
        ? l10n.timeElapsedSince(status.headerPrayer.arabicName)
        : l10n.timeRemainingFor(status.headerPrayer.arabicName);

    final timerText = ArabicFormatters.formatDuration(
      status.duration,
      useArabicDigits: useArabicDigits,
    );

    final ramadanNumber = ramadanInfo.isInRamadan
        ? ArabicFormatters.formatInt(
            ramadanInfo.currentRamadanDay,
            useArabicDigits: useArabicDigits,
          )
        : ArabicFormatters.formatInt(
            ramadanInfo.daysRemaining,
            useArabicDigits: useArabicDigits,
          );

    final ramadanLabel = ramadanInfo.isInRamadan
        ? l10n.todayInRamadan(ramadanNumber)
        : (ramadanInfo.daysRemaining == 1
            ? l10n.ramadanTomorrow
            : l10n.daysUntilRamadan(ramadanNumber));

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(28),
        bottomRight: Radius.circular(28),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 288 + topInset,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // خلفية السماء والمسجد المتجهي
            CustomPaint(
              painter: MosqueSilhouettePainter(palette: palette),
            ),

            // طبقة محتوى الهيدر
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 16),
              child: Column(
                children: [
                  // الشريط العلوي النظيف (بدون أي إعلانات أو عروض)
                  Row(
                    children: [
                      // شارة اسم التطبيق القابل للتغيير
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.pillBackground,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.nights_stay_rounded,
                              color: palette.mosqueAccentColor,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              AppBranding.appNameAr,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      _HeaderIconButton(
                        icon: isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        tooltip: isDark ? l10n.themeLight : l10n.themeDark,
                        background: palette.pillBackground,
                        onTap: onThemeToggle,
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        icon: Icons.notifications_active_outlined,
                        tooltip: l10n.sectionNotifications,
                        background: palette.pillBackground,
                        onTap: onNotificationsTap,
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // اسم الصلاة القادمة / المنقضية
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      shadows: const [
                        Shadow(
                          color: Colors.black38,
                          blurRadius: 8,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 2),

                  // العدّاد الرقمي الحي الكبير (ثابت العرض)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      timerText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        letterSpacing: 1.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                        shadows: [
                          Shadow(
                            color: Colors.black45,
                            blurRadius: 12,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // شارة الموقع الجغرافي القابلة للضغط لتغيير المدينة أو تحديث GPS
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onLocationTap,
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.pillBackground,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              location.isGps
                                  ? Icons.my_location_rounded
                                  : Icons.location_on_rounded,
                              color: AppColors.goldDark,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                location.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white.withValues(alpha: 0.85),
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const Spacer(),

                  // شارة العدّاد الموسمي لرمضان (مستوحاة من المصلي بشكل أنيق)
                  Align(
                    alignment: AlignmentDirectional.center,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onShareRamadan,
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.gold,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  ramadanNumber,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  ramadanLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.share_rounded,
                                color: AppColors.emerald,
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}
