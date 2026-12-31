import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

/// نافذة اختيار تقويم حساب مواقيت الصلاة (تُفتح من الشاشة الرئيسية ومن الإعدادات)
Future<void> showCalculationMethodPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const _CalculationMethodPickerSheet(),
  );
}

class _CalculationMethodPickerSheet extends ConsumerWidget {
  const _CalculationMethodPickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(
      settingsProvider.select((s) => s.calculationMethod),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      builder: (context, controller) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  Icon(Icons.calculate_rounded, color: primary, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'تقويم حساب أوقات الصلاة',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                itemCount: PrayerCalculationMethod.values.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final method = PrayerCalculationMethod.values[index];
                  final selected = method == current;
                  final isRecommended =
                      method == PrayerCalculationMethod.alJuaidi;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    tileColor: selected
                        ? primary.withValues(alpha: isDark ? 0.16 : 0.08)
                        : null,
                    onTap: () async {
                      await ref
                          .read(settingsProvider.notifier)
                          .setCalculationMethod(method);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            method.arabicName,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              fontSize: 14,
                              color: selected ? primary : null,
                            ),
                          ),
                        ),
                        if (isRecommended) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              'معتمد لليمن',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.gold
                                    : const Color(0xFF8A6516),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        method.descriptionAr,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ),
                    trailing: selected
                        ? Icon(Icons.check_circle_rounded, color: primary)
                        : null,
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
