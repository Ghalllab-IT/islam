import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/domain/khatmah_models.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة الختمة الذكية: إنشاء الخطة (15/30/60/مخصص) + تقسيم الورد على الصلوات الخمس + التذكير اليومي
class KhatmahScreen extends ConsumerStatefulWidget {
  const KhatmahScreen({super.key});

  @override
  ConsumerState<KhatmahScreen> createState() => _KhatmahScreenState();
}

class _KhatmahScreenState extends ConsumerState<KhatmahScreen> {
  int _selectedDays = 30;

  Future<void> _pickReminderTime(KhatmahPlan plan) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: plan.reminderHour,
        minute: plan.reminderMinute,
      ),
    );
    if (picked == null) return;
    await ref.read(khatmahProvider.notifier).updateReminder(
          enabled: true,
          hour: picked.hour,
          minute: picked.minute,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = ref.watch(khatmahProvider);
    final settings = ref.watch(settingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.khatmahTitle),
        actions: [
          if (plan != null)
            IconButton(
              tooltip: l10n.khatmahRestart,
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(l10n.khatmahRestart),
                    content: const Text(
                      'هل تريد إنهاء خطة الختمة الحالية والبدء بخطة جديدة؟',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(l10n.close),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(l10n.khatmahRestart),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await ref.read(khatmahProvider.notifier).resetPlan();
                }
              },
              icon: const Icon(Icons.restart_alt_rounded),
            ),
        ],
      ),
      body: plan == null
          ? _CreateKhatmahView(
              selectedDays: _selectedDays,
              useArabicDigits: settings.useArabicDigits,
              primary: primary,
              secondaryText: secondaryText,
              onDaysChanged: (d) => setState(() => _selectedDays = d),
              onCreate: () => ref
                  .read(khatmahProvider.notifier)
                  .startNewPlan(totalDays: _selectedDays),
            )
          : (plan.isCompleted
              ? _CompletedKhatmahView(
                  primary: primary,
                  secondaryText: secondaryText,
                  onRestart: () => ref.read(khatmahProvider.notifier).resetPlan(),
                )
              : _ActiveKhatmahView(
                  plan: plan,
                  useArabicDigits: settings.useArabicDigits,
                  use24Hour: settings.use24Hour,
                  primary: primary,
                  secondaryText: secondaryText,
                  onReadWirdNow: () {
                    final uri = Uri(
                      path: '/quran/read',
                      queryParameters: {
                        'page': plan.todayStartPage.toString(),
                        'wirdEnd': plan.todayEndPage.toString(),
                      },
                    );
                    context.push(uri.toString());
                  },
                  onMarkDone: () async {
                    await ref.read(khatmahProvider.notifier).completeTodayWird();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('ما شاء الله! تم تسجيل إتمام ورد اليوم'),
                      ),
                    );
                  },
                  onToggleReminder: (enabled) => ref
                      .read(khatmahProvider.notifier)
                      .updateReminder(enabled: enabled),
                  onPickTime: () => _pickReminderTime(plan),
                )),
    );
  }
}

class _CreateKhatmahView extends StatelessWidget {
  const _CreateKhatmahView({
    required this.selectedDays,
    required this.useArabicDigits,
    required this.primary,
    required this.secondaryText,
    required this.onDaysChanged,
    required this.onCreate,
  });

  final int selectedDays;
  final bool useArabicDigits;
  final Color primary;
  final Color secondaryText;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preview = KhatmahPlan.create(totalDays: selectedDays);
    final pagesPerDayStr = ArabicFormatters.formatInt(
      preview.dailyTargetPages,
      useArabicDigits: useArabicDigits,
    );
    final pagesPerPrayerStr = ArabicFormatters.formatInt(
      preview.pagesPerPrayer,
      useArabicDigits: useArabicDigits,
    );
    final daysStr = ArabicFormatters.formatInt(
      selectedDays,
      useArabicDigits: useArabicDigits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.gold.withValues(alpha: 0.16),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    size: 28,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.khatmahEmptyTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.khatmahEmptyDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // خيارات سريعة للمدة
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'اختر مدة الختمة المناسبة لك:',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in [
                      (days: 15, label: l10n.khatmahDuration15),
                      (days: 30, label: l10n.khatmahDuration30),
                      (days: 60, label: l10n.khatmahDuration60),
                    ])
                      ChoiceChip(
                        label: Text(preset.label),
                        selected: selectedDays == preset.days,
                        onSelected: (_) => onDaysChanged(preset.days),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      l10n.khatmahDurationCustom,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      '$daysStr يوماً',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: selectedDays.toDouble(),
                  min: 7,
                  max: 120,
                  divisions: 113,
                  onChanged: (v) => onDaysChanged(v.round()),
                ),
                const Divider(),
                const SizedBox(height: 8),
                // ملخص ذكي لتقسيم الورد على الصلوات الخمس
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'الورد اليومي: $pagesPerDayStr صفحة يومياً',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'أي ما يعادل ${l10n.khatmahPagesPerPrayer(pagesPerPrayerStr)} فقط ✨',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: secondaryText,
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
        FilledButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.check_circle_outline_rounded),
          label: Text(l10n.khatmahCreateBtn),
        ),
      ],
    );
  }
}

class _ActiveKhatmahView extends StatelessWidget {
  const _ActiveKhatmahView({
    required this.plan,
    required this.useArabicDigits,
    required this.use24Hour,
    required this.primary,
    required this.secondaryText,
    required this.onReadWirdNow,
    required this.onMarkDone,
    required this.onToggleReminder,
    required this.onPickTime,
  });

  final KhatmahPlan plan;
  final bool useArabicDigits;
  final bool use24Hour;
  final Color primary;
  final Color secondaryText;
  final VoidCallback onReadWirdNow;
  final VoidCallback onMarkDone;
  final ValueChanged<bool> onToggleReminder;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final percentStr = ArabicFormatters.formatInt(
      plan.progressPercent,
      useArabicDigits: useArabicDigits,
    );
    final pagesReadStr = ArabicFormatters.formatInt(
      plan.pagesRead,
      useArabicDigits: useArabicDigits,
    );
    final totalPagesStr = ArabicFormatters.formatInt(
      KhatmahPlan.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final startPageStr = ArabicFormatters.formatInt(
      plan.todayStartPage,
      useArabicDigits: useArabicDigits,
    );
    final endPageStr = ArabicFormatters.formatInt(
      plan.todayEndPage,
      useArabicDigits: useArabicDigits,
    );
    final perPrayerStr = ArabicFormatters.formatInt(
      plan.pagesPerPrayer,
      useArabicDigits: useArabicDigits,
    );
    final daysLeftStr = ArabicFormatters.formatInt(
      plan.estimatedDaysRemaining,
      useArabicDigits: useArabicDigits,
    );

    final reminderTimeStr = ArabicFormatters.formatTime(
      DateTime(2026, 1, 1, plan.reminderHour, plan.reminderMinute),
      use24Hour: use24Hour,
      useArabicDigits: useArabicDigits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // بطاقة دائرة الإنجاز
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: plan.progress.clamp(0.02, 1.0),
                        strokeWidth: 9,
                        backgroundColor: primary.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(primary),
                        strokeCap: StrokeCap.round,
                      ),
                      Center(
                        child: Text(
                          '$percentStr%',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تقدّم الختمة الحالية',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'أنجزت $pagesReadStr من $totalPagesStr صفحة',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'متبقي نحو $daysLeftStr يوماً على الختم بإذن الله',
                        style: TextStyle(fontSize: 12.5, color: secondaryText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // بطاقة ورد اليوم المقسّم على الصلوات الخمس
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.auto_stories_rounded,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.khatmahTodayWird,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.khatmahPagesPerPrayer(perPrayerStr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.gold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'من صفحة $startPageStr إلى صفحة $endPageStr (${ArabicFormatters.formatInt(plan.todayWirdPages, useArabicDigits: useArabicDigits)} صفحة)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onReadWirdNow,
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(l10n.khatmahReadWirdNow),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onMarkDone,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(l10n.khatmahMarkDone),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // بطاقة التذكير اليومي بالورد
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: Icon(Icons.notifications_active_outlined, color: primary),
                title: Text(
                  l10n.khatmahReminderLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  plan.reminderEnabled
                      ? 'يومياً الساعة $reminderTimeStr'
                      : 'اضغط لتفعيل تذكير لطيف بموعد وردك',
                ),
                value: plan.reminderEnabled,
                onChanged: onToggleReminder,
              ),
              if (plan.reminderEnabled) ...[
                const Divider(),
                ListTile(
                  leading: Icon(Icons.schedule_rounded, color: primary),
                  title: const Text('وقت التذكير اليومي'),
                  trailing: Text(
                    reminderTimeStr,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                  onTap: onPickTime,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompletedKhatmahView extends StatelessWidget {
  const _CompletedKhatmahView({
    required this.primary,
    required this.secondaryText,
    required this.onRestart,
  });

  final Color primary;
  final Color secondaryText;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 40,
                  backgroundColor: Color(0x28D4A843),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    size: 46,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.khatmahCompletedTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.khatmahCompletedDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: onRestart,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(l10n.khatmahRestart),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
