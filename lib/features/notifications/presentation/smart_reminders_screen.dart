import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/notifications/data/smart_reminders_repository.dart';
import 'package:islam/features/notifications/domain/smart_reminders_models.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// شاشة التذكيرات الدورية (التسبيح، الأدعية، الصلاة على النبي ﷺ) وتذكيرات السنن مع معاينة حيّة لشكل الإشعار
class SmartRemindersScreen extends ConsumerStatefulWidget {
  const SmartRemindersScreen({super.key});

  @override
  ConsumerState<SmartRemindersScreen> createState() =>
      _SmartRemindersScreenState();
}

class _SmartRemindersScreenState extends ConsumerState<SmartRemindersScreen> {
  int _previewIndex = 0;

  SmartReminderMessage get _currentPreview =>
      SmartRemindersCatalog.previewSamples[_previewIndex];

  void _nextPreview() {
    setState(() {
      _previewIndex =
          (_previewIndex + 1) % SmartRemindersCatalog.previewSamples.length;
    });
  }

  Future<void> _pickTime(
    BuildContext context, {
    required int hour,
    required int minute,
    required Future<void> Function(int h, int m) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
    if (picked != null) {
      await onPicked(picked.hour, picked.minute);
    }
  }

  Future<void> _pickQuietHours(
    BuildContext context,
    SmartRemindersSettings smart,
  ) async {
    final presets = <(String, int, int)>[
      ('10:00 م ← 7:00 ص (الافتراضي)', 22, 7),
      ('11:00 م ← 6:00 ص', 23, 6),
      ('10:00 م ← 5:00 ص', 22, 5),
      ('12:00 ص ← 7:00 ص', 0, 7),
      ('إيقاف الهدوء الليلي (طوال اليوم)', 0, 0),
    ];

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                'ساعات الهدوء الليلي (إيقاف التذكيرات أثناء النوم)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            for (final preset in presets)
              ListTile(
                title: Text(preset.$1),
                trailing: (smart.quietStartHour == preset.$2 &&
                        smart.quietEndHour == preset.$3)
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.emerald,
                      )
                    : null,
                onTap: () async {
                  await ref
                      .read(smartRemindersProvider.notifier)
                      .setQuietHours(preset.$2, preset.$3);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendNow() async {
    final service = ref.read(prayerNotificationServiceProvider);
    final result = await service.sendSmartReminderPreview(_currentPreview);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            result.isSent
                ? 'تم إرسال إشعار المعاينة الآن — اسحب شريط الإشعارات لمشاهدته'
                : (result.message ?? 'تعذّر إرسال إشعار المعاينة'),
          ),
          action: result.isSent
              ? null
              : SnackBarAction(
                  label: 'إعدادات التطبيق',
                  onPressed: openAppSettings,
                ),
        ),
      );
  }

  Future<void> _sendIn5Seconds() async {
    final service = ref.read(prayerNotificationServiceProvider);
    final result =
        await service.scheduleSmartReminderPreviewIn5Seconds(_currentPreview);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            result.isSent
                ? 'سيصلك إشعار الذِكر بعد 5 ثوانٍ — يمكنك قفل الشاشة الآن للتجربة'
                : (result.message ?? 'تعذّر جدولة إشعار التجربة'),
          ),
          action: result.isSent
              ? null
              : SnackBarAction(
                  label: 'إعدادات التطبيق',
                  onPressed: openAppSettings,
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final smart = ref.watch(smartRemindersProvider);
    final notifier = ref.read(smartRemindersProvider.notifier);
    final appSettings = ref.watch(settingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    String fmtTime(int h, int m) => ArabicFormatters.formatTime(
          DateTime(2026, 1, 1, h, m),
          use24Hour: appSettings.use24Hour,
          useArabicDigits: appSettings.useArabicDigits,
        );

    String fmtHour(int h) => fmtTime(h, 0);

    final quietSummary = smart.quietStartHour == smart.quietEndHour
        ? 'مغلق (التذكير يعمل طوال اليوم)'
        : 'من ${fmtHour(smart.quietStartHour)} إلى ${fmtHour(smart.quietEndHour)}';

    final preview = _currentPreview;

    return Scaffold(
      appBar: AppBar(
        title: const Text('التذكيرات الدورية والسنن'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // 1. بطاقة المعاينة الحية لشكل الإشعار + التجربة الفورية
          _SectionHeader(
            title: 'معاينة شكل الإشعار وتجربته على هاتفك',
            color: primary,
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            preview.kind.arabicLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _nextPreview,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('مثال آخر'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // محاكاة واقعية لشكل الإشعار في شريط إشعارات أندرويد (BigTextStyle)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF182A30)
                          : const Color(0xFFF3F8F6),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: primary.withValues(alpha: isDark ? 0.35 : 0.22),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.25 : 0.06,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.emerald,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                Icons.mosque_rounded,
                                size: 14,
                                color: AppColors.gold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'تطبيق إسلام • تذكير لطيف • الآن',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: secondaryText,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 18,
                              color: secondaryText,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          preview.title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preview.body,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.65,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (preview.virtue.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '— ${preview.virtue}',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _sendNow,
                          icon: const Icon(
                            Icons.notifications_active_rounded,
                            size: 18,
                          ),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('جرّب الإشعار الآن'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _sendIn5Seconds,
                          icon: const Icon(Icons.timer_outlined, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('تجربة بعد 5 ثوانٍ'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 2. التذكير الدوري بالتسبيح والأدعية والصلاة على النبي ﷺ
          _SectionHeader(
            title: 'التذكير الدوري المتجدد',
            color: primary,
          ),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.auto_awesome_rounded, color: primary),
                  title: const Text(
                    'إشعارات التسبيح والأدعية الدورية',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    smart.periodicEnabled
                        ? 'كل ${_intervalLabel(smart.periodicIntervalHours)} بأذكار وأدعية متجددة'
                        : 'متوقف حالياً',
                  ),
                  value: smart.periodicEnabled,
                  onChanged: notifier.setPeriodicEnabled,
                ),
                if (smart.periodicEnabled) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'معدل التكرار',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final hours
                                in SmartRemindersSettings.supportedIntervals)
                              ChoiceChip(
                                label: Text('كل ${_intervalLabel(hours)}'),
                                selected: smart.periodicIntervalHours == hours,
                                onSelected: (_) =>
                                    notifier.setPeriodicIntervalHours(hours),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'نوع المحتوى الذي يصلك',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('التسبيح والاستغفار'),
                              selected: smart.includeTasbih,
                              onSelected: (v) => notifier.setCategoryEnabled(
                                SmartReminderKind.tasbih,
                                v,
                              ),
                            ),
                            FilterChip(
                              label: const Text('الأدعية المأثورة'),
                              selected: smart.includeDuas,
                              onSelected: (v) => notifier.setCategoryEnabled(
                                SmartReminderKind.dua,
                                v,
                              ),
                            ),
                            FilterChip(
                              label: const Text('الصلاة على النبي ﷺ'),
                              selected: smart.includeSalawat,
                              onSelected: (v) => notifier.setCategoryEnabled(
                                SmartReminderKind.salawat,
                                v,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.bedtime_outlined, color: primary),
                    title: const Text(
                      'ساعات الهدوء الليلي',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(quietSummary),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _pickQuietHours(context, smart),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 3. تذكيرات السنن والأوقات المباركة
          _SectionHeader(
            title: 'تذكيرات السنن والأوقات المباركة',
            color: primary,
          ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.mosque_rounded,
                    color: AppColors.emerald,
                  ),
                  title: const Text(
                    'سنن يوم الجمعة (سورة الكهف والصلاة على النبي ﷺ)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    smart.fridayEnabled
                        ? 'كل جمعة الساعة ${fmtTime(smart.fridayHour, smart.fridayMinute)} + تذكير ساعة الاستجابة عصراً'
                        : 'متوقف',
                  ),
                  value: smart.fridayEnabled,
                  onChanged: notifier.setFridayEnabled,
                ),
                if (smart.fridayEnabled)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: const Text('وقت تذكير صباح الجمعة'),
                    trailing: Text(
                      fmtTime(smart.fridayHour, smart.fridayMinute),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    onTap: () => _pickTime(
                      context,
                      hour: smart.fridayHour,
                      minute: smart.fridayMinute,
                      onPicked: notifier.setFridayTime,
                    ),
                  ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.wb_sunny_rounded,
                    color: AppColors.gold,
                  ),
                  title: const Text(
                    'تذكير صلاة الضحى',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    smart.duhaEnabled
                        ? 'يومياً الساعة ${fmtTime(smart.duhaHour, smart.duhaMinute)}'
                        : 'متوقف',
                  ),
                  value: smart.duhaEnabled,
                  onChanged: notifier.setDuhaEnabled,
                ),
                if (smart.duhaEnabled)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: const Text('وقت تذكير صلاة الضحى'),
                    trailing: Text(
                      fmtTime(smart.duhaHour, smart.duhaMinute),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    onTap: () => _pickTime(
                      context,
                      hour: smart.duhaHour,
                      minute: smart.duhaMinute,
                      onPicked: notifier.setDuhaTime,
                    ),
                  ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.nights_stay_rounded,
                    color: Color(0xFF4A4E8A),
                  ),
                  title: const Text(
                    'تذكير قيام الليل والوتر',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    smart.qiyamEnabled
                        ? 'يومياً الساعة ${fmtTime(smart.qiyamHour, smart.qiyamMinute)}'
                        : 'متوقف',
                  ),
                  value: smart.qiyamEnabled,
                  onChanged: notifier.setQiyamEnabled,
                ),
                if (smart.qiyamEnabled)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: const Text('وقت تذكير قيام الليل'),
                    trailing: Text(
                      fmtTime(smart.qiyamHour, smart.qiyamMinute),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                    onTap: () => _pickTime(
                      context,
                      hour: smart.qiyamHour,
                      minute: smart.qiyamMinute,
                      onPicked: notifier.setQiyamTime,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _intervalLabel(int hours) => switch (hours) {
        1 => 'ساعة',
        2 => 'ساعتين',
        _ => '$hours ساعات',
      };
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
