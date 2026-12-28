import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شريط التاريخ الهجري والميلادي مع أسهم التنقل بين الأيام ومشاركة المواقيت
class DateNavigationBar extends StatelessWidget {
  const DateNavigationBar({
    super.key,
    required this.selectedDate,
    required this.hijriInfo,
    required this.isToday,
    required this.useArabicDigits,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.onResetToday,
    required this.onShare,
  });

  final DateTime selectedDate;
  final HijriDateInfo hijriInfo;
  final bool isToday;
  final bool useArabicDigits;
  final VoidCallback onPreviousDay;
  final VoidCallback onNextDay;
  final VoidCallback onResetToday;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final hijriText = hijriInfo.formatAr(useArabicDigits: useArabicDigits);
    final gregorianText = ArabicFormatters.formatGregorianDate(
      selectedDate,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onPreviousDay,
                  tooltip: 'اليوم السابق',
                  icon: Icon(Icons.chevron_left_rounded, color: primary),
                  visualDensity: VisualDensity.compact,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        hijriText,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        gregorianText,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: secondaryText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onNextDay,
                  tooltip: 'اليوم التالي',
                  icon: Icon(Icons.chevron_right_rounded, color: primary),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: onShare,
                  tooltip: l10n.sharePrayerTimes,
                  icon: Icon(
                    Icons.share_outlined,
                    color: primary,
                    size: 20,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (!isToday) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: onResetToday,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'العودة إلى ${l10n.today}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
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
}
