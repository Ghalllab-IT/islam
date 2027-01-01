import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';
import 'package:islam/features/quran/domain/quran_models.dart';

/// بطاقة عائمة أنيقة لعرض معنى الكلمة الغريبة مباشرة فوق/أسفل موضع اللمس
/// مع زرّين صغيرين: «تفسير الآية» و«استمع للآية»
Future<void> showGharibWordPopover({
  required BuildContext context,
  required Offset? tapGlobalPosition,
  required GharibEntry entry,
  required MushafThemePreset preset,
  required QuranSurah surah,
  required QuranAyah ayah,
  required VoidCallback onOpenAyahTafsir,
  required VoidCallback onListenSingleAyah,
  String sourceLabel = 'السراج في بيان غريب القرآن',
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق معنى الكلمة',
    barrierColor: Colors.black.withValues(alpha: 0.14),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) {
      final size = MediaQuery.sizeOf(dialogContext);
      final padding = MediaQuery.paddingOf(dialogContext);
      final cardWidth = (size.width - 32).clamp(260.0, 360.0);

      // حساب الموضع المثالي للبطاقة فوق أو أسفل موضع اللمس دون الخروج من الشاشة
      const estimatedHeight = 190.0;
      final tapY = tapGlobalPosition?.dy ?? (size.height * 0.45);
      final showAbove = tapY > (padding.top + estimatedHeight + 56);
      final rawTop = showAbove
          ? (tapY - estimatedHeight - 16)
          : (tapY + 24);
      final clampedTop = rawTop.clamp(
        padding.top + 16.0,
        (size.height - padding.bottom - estimatedHeight - 20.0)
            .clamp(padding.top + 16.0, size.height),
      );
      final left = ((size.width - cardWidth) / 2).clamp(16.0, size.width - cardWidth - 16.0);

      final isDark = preset == MushafThemePreset.dark;
      final cardBg = isDark
          ? const Color(0xFF15252E)
          : (preset == MushafThemePreset.sepia
              ? const Color(0xFFFDF8EB)
              : Colors.white);
      final wordColor = isDark
          ? const Color(0xFF6CDAC0)
          : const Color(0xFF1A5A7A);

      return Stack(
        children: [
          Positioned(
            top: clampedTop,
            left: left,
            width: cardWidth,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.78),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '${entry.word}:',
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'KfgqpcHafs',
                              fontFamilyFallback: const ['AmiriQuran'],
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: wordColor,
                              height: 1.4,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.of(dialogContext).pop(),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: preset.mutedTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      entry.meaning,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.7,
                        fontWeight: FontWeight.w500,
                        color: preset.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: preset.borderColor.withValues(alpha: 0.75),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sourceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: preset.mutedTextColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _PopoverMiniAction(
                          icon: Icons.menu_book_rounded,
                          label: 'تفسير الآية',
                          color: preset.accentColor,
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            onOpenAyahTafsir();
                          },
                        ),
                        const SizedBox(width: 6),
                        _PopoverMiniAction(
                          icon: Icons.volume_up_rounded,
                          label: 'استمع للآية',
                          color: AppColors.gold,
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            onListenSingleAyah();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (_, anim, _, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      );
    },
  );
}

class _PopoverMiniAction extends StatelessWidget {
  const _PopoverMiniAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.32)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
