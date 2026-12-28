import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:islam/features/streak/presentation/streak_provider.dart';
import 'package:islam/features/taatak/data/taatak_repository.dart';
import 'package:islam/features/taatak/domain/taatak_models.dart';
import 'package:islam/features/taatak/presentation/taatak_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// صفحة «طاعاتك» — توسعة شريط «تابع تطورك» لمتابعة الصلوات والسنن والأذكار مع رسم إنجاز أسبوعي
class TaatakScreen extends ConsumerStatefulWidget {
  const TaatakScreen({super.key});

  @override
  ConsumerState<TaatakScreen> createState() => _TaatakScreenState();
}

class _TaatakScreenState extends ConsumerState<TaatakScreen> {
  int _dayOffset = 0; // 0 = اليوم، -1 = أمس، ...

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final records = ref.watch(taatakProvider);
    final streak = ref.watch(streakProvider);
    final adhkarProgress = ref.watch(dailyAdhkarProgressProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDate = today.add(Duration(days: _dayOffset));
    final selectedKey = StreakRepository.formatDateKey(selectedDate);
    final baseRecord = records[selectedKey] ?? DailyTaatakRecord.empty(selectedKey);

    // مزامنة تلقائية مع أذكار الصباح والمساء المنجزة اليوم في قسم الأذكار
    final effectiveCompleted = Set<String>.from(baseRecord.completedIds);
    if (_dayOffset == 0 && adhkarProgress.dateKey == selectedKey) {
      if (adhkarProgress.completedCategoryIds.contains('morning')) {
        effectiveCompleted.add('wird_morning_adhkar');
      }
      if (adhkarProgress.completedCategoryIds.contains('evening')) {
        effectiveCompleted.add('wird_evening_adhkar');
      }
    }

    final totalCount = TaahDefinition.all.length;
    final doneCount = effectiveCompleted.length;
    final ratio = totalCount == 0 ? 0.0 : (doneCount / totalCount).clamp(0.0, 1.0);
    final percentStr = ArabicFormatters.formatInt(
      (ratio * 100).round(),
      useArabicDigits: useArabicDigits,
    );
    final doneStr = ArabicFormatters.formatInt(
      doneCount,
      useArabicDigits: useArabicDigits,
    );
    final totalStr = ArabicFormatters.formatInt(
      totalCount,
      useArabicDigits: useArabicDigits,
    );
    final streakStr = ArabicFormatters.formatInt(
      streak.currentStreak,
      useArabicDigits: useArabicDigits,
    );

    final weekly = TaatakRepository.buildLast7Days(records, today);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.taatakTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          // 1. بطاقة الإنجاز اليومي + السلسلة الأسبوعية + التنقل بين الأيام
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF0A4D40), Color(0xFF0D6E5B), Color(0xFF13314A)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'اليوم السابق',
                      onPressed: _dayOffset > -6
                          ? () => setState(() => _dayOffset -= 1)
                          : null,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            _dayOffset == 0
                                ? 'إنجاز اليوم'
                                : ArabicFormatters.weekdayAr(selectedDate),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            ArabicFormatters.formatGregorianDate(
                              selectedDate,
                              useArabicDigits: useArabicDigits,
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'اليوم التالي',
                      onPressed: _dayOffset < 0
                          ? () => setState(() => _dayOffset += 1)
                          : null,
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: _dayOffset < 0
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SizedBox(
                      width: 76,
                      height: 76,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 76,
                            height: 76,
                            child: CircularProgressIndicator(
                              value: ratio,
                              strokeWidth: 7,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.16),
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.goldDark,
                              ),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Text(
                            '$percentStr%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'أتممت $doneStr من $totalStr طاعات',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.goldDark.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.local_fire_department_rounded,
                                  color: AppColors.goldDark,
                                  size: 16,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'سلسلة المتابعة: $streakStr أيام',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.goldDark,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. رسم بياني أسبوعي لآخر 7 أيام
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bar_chart_rounded, color: primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.taatakWeeklyChart,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 112,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final day in weekly)
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${ArabicFormatters.formatInt((day.ratio * 100).round(), useArabicDigits: useArabicDigits)}%',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: day.isToday
                                        ? AppColors.gold
                                        : secondaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 22,
                                  height: 62,
                                  alignment: Alignment.bottomCenter,
                                  decoration: BoxDecoration(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.14 : 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 260),
                                    width: 22,
                                    height: (62 * day.ratio).clamp(4.0, 62.0),
                                    decoration: BoxDecoration(
                                      color: day.isToday
                                          ? AppColors.gold
                                          : primary,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  day.weekdayShort,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: day.isToday
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: day.isToday ? primary : secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. قوائم الطاعات اليومية المصنّفة
          for (final category in TaahCategory.values) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              child: Text(
                category.arabicTitle,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (final item in TaahDefinition.all
                      .where((t) => t.category == category)) ...[
                    _TaahRow(
                      item: item,
                      completed: effectiveCompleted.contains(item.id),
                      inCongregation:
                          baseRecord.congregationIds.contains(item.id),
                      primary: primary,
                      isDark: isDark,
                      onToggle: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(taatakProvider.notifier)
                            .toggleItem(selectedKey, item.id);
                      },
                      onToggleCongregation: item.supportsCongregation
                          ? () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(taatakProvider.notifier)
                                  .toggleCongregation(selectedKey, item.id);
                            }
                          : null,
                    ),
                    if (item !=
                        TaahDefinition.all
                            .where((t) => t.category == category)
                            .last)
                      const Divider(height: 1),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _TaahRow extends StatelessWidget {
  const _TaahRow({
    required this.item,
    required this.completed,
    required this.inCongregation,
    required this.primary,
    required this.isDark,
    required this.onToggle,
    this.onToggleCongregation,
  });

  final TaahDefinition item;
  final bool completed;
  final bool inCongregation;
  final Color primary;
  final bool isDark;
  final VoidCallback onToggle;
  final VoidCallback? onToggleCongregation;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onToggle,
      leading: Icon(
        completed
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: completed
            ? primary
            : (isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary),
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          decoration: completed ? TextDecoration.lineThrough : null,
          color: completed
              ? (isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary)
              : null,
        ),
      ),
      trailing: onToggleCongregation != null
          ? ActionChip(
              onPressed: onToggleCongregation,
              avatar: Icon(
                Icons.groups_rounded,
                size: 16,
                color: inCongregation ? AppColors.gold : null,
              ),
              label: Text(
                'جماعة',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: inCongregation ? AppColors.gold : null,
                ),
              ),
              backgroundColor: inCongregation
                  ? AppColors.gold.withValues(alpha: 0.16)
                  : null,
              side: BorderSide(
                color: inCongregation
                    ? AppColors.gold
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
            )
          : null,
    );
  }
}
