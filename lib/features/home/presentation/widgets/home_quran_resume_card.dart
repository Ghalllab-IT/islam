import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/domain/khatmah_models.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/l10n/app_localizations.dart';

/// بطاقة ذكية مدمجة على الشاشة الرئيسية لمتابعة القراءة أو ورد الختمة بلمسة واحدة
class HomeQuranResumeCard extends StatelessWidget {
  const HomeQuranResumeCard({
    super.key,
    required this.lastRead,
    required this.khatmah,
    required this.useArabicDigits,
    required this.onResumeTap,
  });

  final LastReadPosition? lastRead;
  final KhatmahPlan? khatmah;
  final bool useArabicDigits;
  final VoidCallback onResumeTap;

  @override
  Widget build(BuildContext context) {
    final hasKhatmah = khatmah != null && !khatmah!.isCompleted;
    if (!hasKhatmah && lastRead == null) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    final String title;
    final String subtitle;
    final String buttonText;

    if (hasKhatmah) {
      final pStart = ArabicFormatters.formatInt(
        khatmah!.todayStartPage,
        useArabicDigits: useArabicDigits,
      );
      final pEnd = ArabicFormatters.formatInt(
        khatmah!.todayEndPage,
        useArabicDigits: useArabicDigits,
      );
      final perPrayer = ArabicFormatters.formatInt(
        khatmah!.pagesPerPrayer,
        useArabicDigits: useArabicDigits,
      );
      title = '${l10n.khatmahTodayWird} • ص $pStart–$pEnd';
      subtitle = l10n.khatmahPagesPerPrayer(perPrayer);
      buttonText = 'اقرأ';
    } else {
      final pStr = ArabicFormatters.formatInt(
        lastRead!.page,
        useArabicDigits: useArabicDigits,
      );
      title = '${l10n.continueReading} • ${lastRead!.uiSurahNameAr}';
      subtitle = l10n.pageNumber(pStr);
      buttonText = 'متابعة';
    }

    return Card(
      child: InkWell(
        onTap: onResumeTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  hasKhatmah
                      ? Icons.auto_stories_rounded
                      : Icons.menu_book_rounded,
                  color: primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  buttonText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.navyDeep : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
