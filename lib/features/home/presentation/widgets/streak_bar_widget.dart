import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شريط «تابع تطورك» اليومي (سلسلة الأيام 1–7 + نجمة التميّز)
class StreakBarWidget extends StatelessWidget {
  const StreakBarWidget({
    super.key,
    required this.streak,
    required this.useArabicDigits,
    required this.onTap,
  });

  final StreakState streak;
  final bool useArabicDigits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = streak.cycleProgress;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              // زر "تابع تطورك"
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.emeraldLight.withValues(alpha: 0.16)
                      : AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.followProgress,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        isDark ? AppColors.emeraldLight : AppColors.emerald,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // دوائر الأيام 1..7
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int day = 1; day <= 7; day++) ...[
                        _DayCircle(
                          dayNumber: ArabicFormatters.formatInt(
                            day,
                            useArabicDigits: useArabicDigits,
                          ),
                          isCompleted: day <= progress,
                          isCurrent: day == progress,
                          isDark: isDark,
                        ),
                        if (day < 7) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // نجمة إكمال الأسبوع
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: streak.isWeekCompleted
                      ? AppColors.gold
                      : (isDark
                          ? AppColors.goldDark.withValues(alpha: 0.2)
                          : AppColors.goldSoft),
                  border: Border.all(
                    color: AppColors.gold,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: streak.isWeekCompleted
                      ? Colors.white
                      : AppColors.gold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCircle extends StatelessWidget {
  const _DayCircle({
    required this.dayNumber,
    required this.isCompleted,
    required this.isCurrent,
    required this.isDark,
  });

  final String dayNumber;
  final bool isCompleted;
  final bool isCurrent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bgColor = isCompleted
        ? (isDark ? AppColors.emeraldLight : AppColors.emerald)
        : (isDark ? AppColors.navySurfaceElevated : const Color(0xFFF0F4F3));
    final textColor = isCompleted
        ? (isDark ? AppColors.navyDeep : Colors.white)
        : (isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary);

    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: isCurrent
            ? Border.all(color: AppColors.gold, width: 1.8)
            : null,
      ),
      child: Text(
        dayNumber,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}
