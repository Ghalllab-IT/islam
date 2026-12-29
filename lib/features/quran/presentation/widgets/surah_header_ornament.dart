import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/l10n/app_localizations.dart';

/// ترويسة السورة المزخرفة بهدوء وأناقة مع البسملة العثمانية
class SurahHeaderOrnament extends StatelessWidget {
  const SurahHeaderOrnament({
    super.key,
    required this.surah,
    required this.themePreset,
    required this.useArabicDigits,
    required this.fontSize,
  });

  final QuranSurah surah;
  final MushafThemePreset themePreset;
  final bool useArabicDigits;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = themePreset.accentColor;
    final ayahCountStr = ArabicFormatters.formatInt(
      surah.ayahCount,
      useArabicDigits: useArabicDigits,
    );

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: themePreset.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.72),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              _OrnamentBadge(
                label: surah.isMeccan
                    ? l10n.revelationMeccan
                    : l10n.revelationMedinan,
                color: accent,
              ),
              Expanded(
                child: Text(
                  surah.nameAr,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'KfgqpcHafs',
                    fontFamilyFallback: const ['AmiriQuran'],
                    fontSize: 22,
                    height: 1.5,
                    color: themePreset.textColor,
                  ),
                ),
              ),
              _OrnamentBadge(
                label: l10n.surahCountAyahs(ayahCountStr),
                color: accent,
              ),
            ],
          ),
        ),
        if (surah.showsOpeningBismillah)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 10),
            child: Text(
              QuranDataset.bismillahUthmani,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'KfgqpcHafs',
                fontFamilyFallback: const ['AmiriQuran'],
                fontSize: (fontSize * 0.92).clamp(18.0, 30.0),
                height: 1.85,
                color: themePreset.textColor,
              ),
            ),
          ),
      ],
    );
  }
}

class _OrnamentBadge extends StatelessWidget {
  const _OrnamentBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// تنسيق رقم الآية داخل رمز قرآني أنيق (مثلاً ﴿١﴾)
String formatAyahOrnament(int ayahNumber) {
  final arNum = ArabicFormatters.formatInt(ayahNumber, useArabicDigits: true);
  return ' ﴿$arNum﴾ ';
}
