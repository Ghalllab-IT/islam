import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// نافذة ضبط تذكيرات الأذكار الذكية (الصباح / المساء / النوم) وهدف الورد اليومي
Future<void> showAdhkarRemindersSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const _AdhkarRemindersSheet(),
  );
}

class _AdhkarRemindersSheet extends ConsumerWidget {
  const _AdhkarRemindersSheet();

  Future<void> _pickTime(
    BuildContext context, {
    required int hour,
    required int minute,
    required void Function(int h, int m) onPicked,
  }) async {
    final res = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
    if (res != null) {
      onPicked(res.hour, res.minute);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(adhkarReminderProvider);
    final notifier = ref.read(adhkarReminderProvider.notifier);
    final prefs = ref.watch(adhkarPrefsProvider);
    final settings = ref.watch(settingsProvider);
    final schedule = ref.watch(todayScheduleProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    String fmtTime(int h, int m) => ArabicFormatters.formatTime(
          DateTime(2026, 1, 1, h, m),
          use24Hour: settings.use24Hour,
          useArabicDigits: settings.useArabicDigits,
        );

    final autoMorning = schedule.fajr.add(const Duration(minutes: 15));
    final autoEvening = schedule.maghrib.subtract(const Duration(minutes: 15));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adhkarRemindersTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          // اختصار شاشة التذكيرات الدورية والأدعية والسنن
          Card(
            color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
            child: ListTile(
              leading: Icon(Icons.auto_awesome_rounded, color: primary),
              title: const Text(
                'التذكيرات الدورية والسنن (التسبيح، الأدعية، الجمعة)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              subtitle: const Text(
                'إشعارات متجددة كل ساعتين + معاينة وتجربة شكل الإشعار',
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/smart-reminders');
              },
            ),
          ),
          const SizedBox(height: 10),

          // هدف ورد الأذكار اليومي
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.track_changes_rounded, color: primary),
                      const SizedBox(width: 8),
                      Text(
                        l10n.adhkarSetGoal,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Text(
                        '${ArabicFormatters.formatInt(prefs.dailyGoalCategories, useArabicDigits: settings.useArabicDigits)} أقسام يومياً',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: prefs.dailyGoalCategories.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    onChanged: (v) => ref
                        .read(adhkarPrefsProvider.notifier)
                        .setDailyGoalCategories(v.round()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 1. أذكار الصباح
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.wb_sunny_rounded,
                    color: AppColors.gold,
                  ),
                  title: Text(
                    l10n.adhkarMorning,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    config.morningEnabled
                        ? (config.morningAutoAfterFajr
                            ? 'تلقائي بعد الفجر بـ 15 دقيقة (${fmtTime(autoMorning.hour, autoMorning.minute)})'
                            : fmtTime(config.morningHour, config.morningMinute))
                        : 'إيقاف',
                  ),
                  value: config.morningEnabled,
                  onChanged: (v) =>
                      notifier.update(config.copyWith(morningEnabled: v)),
                ),
                if (config.morningEnabled) ...[
                  const Divider(),
                  CheckboxListTile(
                    title: const Text(
                      'تلقائي بعد أذان الفجر بـ 15 دقيقة',
                      style: TextStyle(fontSize: 13.5),
                    ),
                    value: config.morningAutoAfterFajr,
                    onChanged: (v) => notifier.update(
                      config.copyWith(morningAutoAfterFajr: v ?? true),
                    ),
                  ),
                  if (!config.morningAutoAfterFajr)
                    ListTile(
                      title: Text(l10n.adhkarCustomTime),
                      trailing: Text(
                        fmtTime(config.morningHour, config.morningMinute),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                      onTap: () => _pickTime(
                        context,
                        hour: config.morningHour,
                        minute: config.morningMinute,
                        onPicked: (h, m) => notifier.update(
                          config.copyWith(morningHour: h, morningMinute: m),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 2. أذكار المساء (قبل أذان المغرب بربع ساعة)
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.nights_stay_rounded, color: primary),
                  title: Text(
                    l10n.adhkarEvening,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    config.eveningEnabled
                        ? (config.eveningAutoBeforeMaghrib
                            ? 'تلقائي قبل المغرب بـ 15 دقيقة (${fmtTime(autoEvening.hour, autoEvening.minute)})'
                            : fmtTime(config.eveningHour, config.eveningMinute))
                        : 'إيقاف',
                  ),
                  value: config.eveningEnabled,
                  onChanged: (v) =>
                      notifier.update(config.copyWith(eveningEnabled: v)),
                ),
                if (config.eveningEnabled) ...[
                  const Divider(),
                  CheckboxListTile(
                    title: const Text(
                      'تلقائي قبل أذان المغرب بـ 15 دقيقة',
                      style: TextStyle(fontSize: 13.5),
                    ),
                    value: config.eveningAutoBeforeMaghrib,
                    onChanged: (v) => notifier.update(
                      config.copyWith(eveningAutoAfterAsr: v ?? true),
                    ),
                  ),
                  if (!config.eveningAutoBeforeMaghrib)
                    ListTile(
                      title: Text(l10n.adhkarCustomTime),
                      trailing: Text(
                        fmtTime(config.eveningHour, config.eveningMinute),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                      onTap: () => _pickTime(
                        context,
                        hour: config.eveningHour,
                        minute: config.eveningMinute,
                        onPicked: (h, m) => notifier.update(
                          config.copyWith(eveningHour: h, eveningMinute: m),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3. أذكار النوم
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.bedtime_rounded,
                    color: AppColors.serviceAdhkar,
                  ),
                  title: Text(
                    l10n.adhkarSleep,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    config.sleepEnabled
                        ? fmtTime(config.sleepHour, config.sleepMinute)
                        : 'إيقاف',
                  ),
                  value: config.sleepEnabled,
                  onChanged: (v) =>
                      notifier.update(config.copyWith(sleepEnabled: v)),
                ),
                if (config.sleepEnabled) ...[
                  const Divider(),
                  ListTile(
                    title: Text(l10n.adhkarCustomTime),
                    trailing: Text(
                      fmtTime(config.sleepHour, config.sleepMinute),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    onTap: () => _pickTime(
                      context,
                      hour: config.sleepHour,
                      minute: config.sleepMinute,
                      onPicked: (h, m) => notifier.update(
                        config.copyWith(sleepHour: h, sleepMinute: m),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
