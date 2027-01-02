import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/services/app_update_service.dart';
import 'package:islam/core/services/auth_service.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/home/presentation/widgets/app_update_banner.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:islam/features/notifications/presentation/widgets/prayer_alert_mode_sheet.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/prayer_times/presentation/widgets/calculation_method_picker_sheet.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/features/quran/data/madinah_mushaf_service.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/madinah_mushaf_provider.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_download_manager_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  static const _launcherChannel =
      MethodChannel('com.ghallab.muslimcompanion/launcher');

  bool _refreshingGps = false;
  bool _awaitingGpsSettingsReturn = false;

  Future<void> _openExternalUrl(BuildContext context, String url) async {
    bool opened = false;
    try {
      opened = (await _launcherChannel.invokeMethod<bool>(
            'openExternalUrl',
            {'url': url},
          )) ??
          false;
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم نسخ الرابط: $url')),
      );
    }
  }

  Future<void> _backupToCloud(BuildContext context) async {
    final storage = ref.read(quranStorageRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    final payload = <String, dynamic>{
      'bookmarks': storage
          .loadBookmarks()
          .map((b) => b.toJson())
          .toList(growable: false),
      'lastRead': storage.loadLastRead()?.toJson(),
      'khatmahPlanJson': prefs.getString('khatmah_plan_json'),
      'savedAt': DateTime.now().toIso8601String(),
    };
    final ok = await ref.read(authProvider.notifier).uploadCloudBackup(payload);
    if (!context.mounted) return;
    final auth = ref.read(authProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (auth.statusMessage ?? 'تم حفظ النسخة السحابية بنجاح.')
              : (auth.errorMessage ?? 'تعذّر حفظ النسخة السحابية.'),
        ),
      ),
    );
  }

  Future<void> _restoreFromCloud(BuildContext context) async {
    final data = await ref.read(authProvider.notifier).downloadCloudBackup();
    if (!context.mounted) return;
    if (data == null) {
      final auth = ref.read(authProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ??
                auth.statusMessage ??
                'لا توجد نسخة احتياطية محفوظة بعد.',
          ),
        ),
      );
      return;
    }
    final storage = ref.read(quranStorageRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    final rawBookmarks = data['bookmarks'];
    if (rawBookmarks is List) {
      final restored = rawBookmarks
          .whereType<Map<String, dynamic>>()
          .map(QuranBookmark.fromJson)
          .toList(growable: false);
      await storage.saveBookmarks(restored);
      ref.invalidate(bookmarksProvider);
    }
    final rawLastRead = data['lastRead'];
    if (rawLastRead is Map<String, dynamic>) {
      await storage.saveLastRead(LastReadPosition.fromJson(rawLastRead));
      ref.invalidate(lastReadProvider);
    }
    final rawKhatmah = data['khatmahPlanJson'];
    if (rawKhatmah is String && rawKhatmah.isNotEmpty) {
      await prefs.setString('khatmah_plan_json', rawKhatmah);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تمت استعادة العلامات المرجعية وموضع القراءة والختمة بنجاح.'),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحساب والبيانات السحابية'),
        content: const Text(
          'سيتم مسح نسختك الاحتياطية السحابية وفصل حساب جوجل نهائياً وفوراً (تبقى بياناتك المحلية على جهازك دون تغيير). هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await ref.read(authProvider.notifier).deleteAccountAndCloudData();
    if (!context.mounted) return;
    final auth = ref.read(authProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (auth.statusMessage ?? 'تم حذف البيانات السحابية نهائياً.')
              : (auth.errorMessage ?? 'تعذّر حذف البيانات السحابية.'),
        ),
      ),
    );
  }

  Future<void> _openWhatsappSupport(BuildContext context) async {
    bool opened = false;
    try {
      opened = (await _launcherChannel.invokeMethod<bool>(
            'openExternalUrl',
            {'url': AppBranding.supportWhatsappUrl},
          )) ??
          false;
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      await Clipboard.setData(
        const ClipboardData(text: AppBranding.supportWhatsappDisplay),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تم نسخ رقم الواتساب (${AppBranding.supportWhatsappDisplay}) — يمكنك مراسلتنا مباشرة',
          ),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _awaitingGpsSettingsReturn &&
        !_refreshingGps) {
      _awaitingGpsSettingsReturn = false;
      _refreshGps();
    }
  }

  Future<void> _refreshGps() async {
    setState(() => _refreshingGps = true);
    final service = ref.read(locationServiceProvider);
    final result = await service.detectCurrentLocation();
    if (!mounted) return;
    setState(() => _refreshingGps = false);

    if (result.isSuccess && result.location != null) {
      await ref.read(settingsProvider.notifier).setLocation(result.location!);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'تم حفظ موقعك (${result.location!.displayLabel}) — يمكنك إغلاق GPS الآن بأمان.',
            ),
          ),
        );
    } else if (result.errorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(result.errorMessage!),
            action: (result.needsLocationService || result.needsAppSettings)
                ? SnackBarAction(
                    label: result.needsLocationService
                        ? 'تفعيل GPS'
                        : 'الإعدادات',
                    onPressed: () async {
                      _awaitingGpsSettingsReturn = true;
                      if (result.needsLocationService) {
                        await service.openLocationSettings();
                      } else {
                        await service.openAppSettings();
                      }
                    },
                  )
                : null,
          ),
        );
    }
  }

  void _showCalculationMethodPicker(PrayerCalculationMethod current) {
    showCalculationMethodPickerSheet(context);
  }

  void _showMinuteAdjustmentsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const _MinuteAdjustmentsSheet(),
    );
  }

  void _showPrePrayerPicker(int current) {
    const options = [0, 5, 10, 15, 20, 30];
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
        final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.prePrayerReminder,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (final minutes in options)
                ListTile(
                  onTap: () async {
                    await ref
                        .read(settingsProvider.notifier)
                        .setPrePrayerMinutes(minutes);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  title: Text(
                    minutes == 0
                        ? l10n.prePrayerOff
                        : l10n.prePrayerMinutes(
                            ArabicFormatters.formatInt(
                              minutes,
                              useArabicDigits: useArabicDigits,
                            ),
                          ),
                    style: TextStyle(
                      fontWeight: current == minutes
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: current == minutes ? primary : null,
                    ),
                  ),
                  trailing: current == minutes
                      ? Icon(Icons.check_circle_rounded, color: primary)
                      : null,
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final hasMinuteAdjustments =
        settings.minuteAdjustments.values.any((v) => v != 0);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // 1. قسم الموقع والمدينة
          _SectionTitle(title: l10n.sectionLocation),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.location_on_rounded, color: primary),
                  title: Text(
                    l10n.currentCity,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(settings.location.displayLabel),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showCityPickerSheet(context),
                ),
                const Divider(),
                ListTile(
                  leading: _refreshingGps
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: primary,
                          ),
                        )
                      : Icon(Icons.my_location_rounded, color: primary),
                  title: Text(
                    l10n.refreshGps,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: _refreshingGps ? null : _refreshGps,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. قسم حساب المواقيت والتقويم الهجري
          _SectionTitle(title: l10n.sectionCalculation),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.public_rounded, color: primary),
                  title: Text(
                    l10n.calculationMethod,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(settings.calculationMethod.arabicName),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      _showCalculationMethodPicker(settings.calculationMethod),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.madhabLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<PrayerMadhab>(
                          segments: const [
                            ButtonSegment(
                              value: PrayerMadhab.shafi,
                              label: Text('الجمهور'),
                            ),
                            ButtonSegment(
                              value: PrayerMadhab.hanafi,
                              label: Text('الحنفي'),
                            ),
                          ],
                          selected: {settings.madhab},
                          onSelectionChanged: (values) =>
                              notifier.setMadhab(values.first),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.tune_rounded, color: primary),
                  title: Text(
                    l10n.minuteAdjustments,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    hasMinuteAdjustments
                        ? 'تم تعديل بعض المواقيت يدوياً'
                        : 'الضبط الفلكي الافتراضي',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showMinuteAdjustmentsSheet,
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.calendar_today_rounded, color: primary),
                  title: Text(
                    l10n.hijriAdjustment,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: settings.hijriOffset > -2
                            ? () => notifier
                                .setHijriOffset(settings.hijriOffset - 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          ArabicFormatters.formatSignedOffset(
                            settings.hijriOffset,
                            useArabicDigits: settings.useArabicDigits,
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: settings.hijriOffset < 2
                            ? () => notifier
                                .setHijriOffset(settings.hijriOffset + 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 3. قسم الأذان والتنبيهات
          _SectionTitle(title: l10n.sectionNotifications),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.volume_up_rounded, color: primary),
                  title: Text(
                    l10n.prayerAlertsPerPrayer,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'أذان كامل، تكبيرة فقط، تنبيه لطيف، أو صامت',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showAllPrayersAlertSheet(context),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.auto_awesome_rounded, color: primary),
                  title: const Text(
                    'التذكيرات الدورية والسنن',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'التسبيح والأدعية الدورية، الجمعة، الضحى، ومعاينة شكل الإشعار',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/smart-reminders'),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.alarm_rounded, color: primary),
                  title: Text(
                    l10n.prePrayerReminder,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    settings.prePrayerMinutes == 0
                        ? l10n.prePrayerOff
                        : l10n.prePrayerMinutes(
                            ArabicFormatters.formatInt(
                              settings.prePrayerMinutes,
                              useArabicDigits: settings.useArabicDigits,
                            ),
                          ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showPrePrayerPicker(settings.prePrayerMinutes),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: primary,
                  ),
                  title: Text(
                    l10n.testNotification,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'تشغيل الأذان الكامل الآن للتأكد من الصوت (مع زر إيقاف)',
                  ),
                  onTap: () async {
                    final service =
                        ref.read(prayerNotificationServiceProvider);
                    final result = await service.sendTestNotification(
                      mode: PrayerAlertMode.adhan,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 5),
                          content: Text(
                            result.isSent
                                ? l10n.testNotificationSent
                                : (result.message ??
                                    'تعذّر إرسال التنبيه التجريبي'),
                          ),
                          action: result.isSent
                              ? null
                              : SnackBarAction(
                                  label: l10n.openAppSettings,
                                  onPressed: openAppSettings,
                                ),
                        ),
                      );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.campaign_outlined, color: primary),
                  title: const Text(
                    'تجربة التكبيرة فقط الآن',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'تشغيل تكبيرة الصلاة القصيرة للتأكد من الصوت',
                  ),
                  onTap: () async {
                    final service =
                        ref.read(prayerNotificationServiceProvider);
                    final result = await service.sendTestNotification(
                      mode: PrayerAlertMode.takbir,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 5),
                          content: Text(
                            result.isSent
                                ? 'تم إرسال تنبيه التكبيرة بنجاح'
                                : (result.message ??
                                    'تعذّر إرسال التنبيه التجريبي'),
                          ),
                          action: result.isSent
                              ? null
                              : SnackBarAction(
                                  label: l10n.openAppSettings,
                                  onPressed: openAppSettings,
                                ),
                        ),
                      );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.timer_outlined, color: primary),
                  title: const Text(
                    'تجربة تنبيه مجدول بعد 5 ثوانٍ',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'لاختبار عمل الجدولة بالخلفية حتى مع قفل الشاشة',
                  ),
                  onTap: () async {
                    final service =
                        ref.read(prayerNotificationServiceProvider);
                    final result = await service.scheduleTestIn5Seconds();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 5),
                          content: Text(
                            result.isSent
                                ? 'تم جدولة تنبيه تجريبي بعد 5 ثوانٍ — يمكنك قفل الشاشة الآن للتجربة'
                                : (result.message ??
                                    'تعذّر جدولة التنبيه التجريبي'),
                          ),
                          action: result.isSent
                              ? null
                              : SnackBarAction(
                                  label: l10n.openAppSettings,
                                  onPressed: openAppSettings,
                                ),
                        ),
                      );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.health_and_safety_outlined, color: primary),
                  title: const Text(
                    'فحص حالة التنبيهات المجدولة',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'عرض عدد التنبيهات النشطة وإعادة الجدولة فوراً',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final service =
                        ref.read(prayerNotificationServiceProvider);
                    final diag = await service.getDiagnostics();
                    if (!context.mounted) return;
                    showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (ctx) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'حالة نظام الإشعارات والأذان',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                diag.notificationsEnabled
                                    ? Icons.check_circle_rounded
                                    : Icons.error_outline_rounded,
                                color: diag.notificationsEnabled
                                    ? primary
                                    : Theme.of(ctx).colorScheme.error,
                              ),
                              title: const Text('إذن عرض الإشعارات'),
                              trailing: Text(
                                diag.notificationsEnabled ? 'مفعّل' : 'مغلق',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: diag.notificationsEnabled
                                      ? primary
                                      : Theme.of(ctx).colorScheme.error,
                                ),
                              ),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                diag.exactAlarmsEnabled
                                    ? Icons.check_circle_rounded
                                    : Icons.warning_amber_rounded,
                                color: diag.exactAlarmsEnabled
                                    ? primary
                                    : AppColors.gold,
                              ),
                              title: const Text('المنبّهات الدقيقة (Exact Alarm)'),
                              trailing: Text(
                                diag.exactAlarmsEnabled
                                    ? 'مفعّل'
                                    : 'مؤقّت مرن',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: diag.exactAlarmsEnabled
                                      ? primary
                                      : AppColors.gold,
                                ),
                              ),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.event_available_rounded,
                                  color: primary),
                              title: const Text('التنبيهات المجدولة حالياً'),
                              trailing: Text(
                                '${ArabicFormatters.formatInt(diag.pendingCount, useArabicDigits: settings.useArabicDigits)} تنبيه',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: openAppSettings,
                                    child: Text(l10n.openAppSettings),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () async {
                                      await service.requestPermissions();
                                      final remoteRule = ref
                                          .read(remoteConfigProvider)
                                          .config
                                          .resolvePrayerRule(
                                            method: settings.calculationMethod,
                                            location: settings.location,
                                          );
                                      final count = await service.rescheduleAll(
                                        settings,
                                        remoteOverride: remoteRule,
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.of(ctx).pop();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'تمت إعادة جدولة $count تنبيه بنجاح',
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Text('إعادة الجدولة'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(
                        alpha: isDark ? 0.14 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.battery_saver_rounded,
                              color: AppColors.gold,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.batteryOptimizationTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.batteryOptimizationDesc,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: secondaryText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: openAppSettings,
                            icon: const Icon(Icons.settings_outlined, size: 17),
                            label: Text(l10n.openAppSettings),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4. قسم المظهر والعرض
          _SectionTitle(title: l10n.sectionAppearance),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.themeModeLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text(l10n.themeSystem),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text(l10n.themeLight),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text(l10n.themeDark),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (values) =>
                              notifier.setThemeMode(values.first),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    l10n.use24HourFormat,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: settings.use24Hour,
                  onChanged: notifier.setUse24Hour,
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    l10n.useArabicDigits,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: settings.useArabicDigits,
                  onChanged: notifier.setUseArabicDigits,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4.5 حساب جوجل والمزامنة السحابية (اختياري بالكامل) + بوابة المسؤول المخفية
          const _SectionTitle(title: 'حساب جوجل والمزامنة (اختياري)'),
          Consumer(
            builder: (context, ref, _) {
              final auth = ref.watch(authProvider);
              final user = auth.user;
              return Card(
                child: Column(
                  children: [
                    if (user == null) ...[
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primary.withValues(alpha: 0.14),
                          child: Icon(Icons.account_circle_outlined, color: primary),
                        ),
                        title: const Text(
                          'ربط حساب جوجل (اختياري)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'احفظ علاماتك المرجعية وموضع القراءة والختمة واستعدها في أي وقت',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.8),
                        ),
                        trailing: auth.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.login_rounded),
                        onTap: auth.isLoading
                            ? null
                            : () => ref.read(authProvider.notifier).startGoogleSignIn(),
                      ),
                    ] else ...[
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primary.withValues(alpha: 0.16),
                          child: Icon(
                            auth.isAdmin
                                ? Icons.admin_panel_settings_rounded
                                : Icons.verified_user_rounded,
                            color: auth.isAdmin ? AppColors.gold : primary,
                          ),
                        ),
                        title: Text(
                          user.name.isNotEmpty ? user.name : user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          auth.isAdmin
                              ? '${user.email} • حساب المسؤول'
                              : user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: TextButton(
                          onPressed: () =>
                              ref.read(authProvider.notifier).signOut(),
                          child: const Text('خروج'),
                        ),
                      ),
                      if (auth.isAdmin) ...[
                        const Divider(),
                        ListTile(
                          leading: const Icon(
                            Icons.dashboard_customize_rounded,
                            color: AppColors.gold,
                          ),
                          title: const Text(
                            'لوحة المسؤول (الأذكار والإشعارات والإحصائيات)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'إضافة أذكار متجددة • إرسال إشعارات FCM • إشعار تحديث',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push('/admin'),
                        ),
                      ],
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: auth.isSyncingBackup
                                  ? null
                                  : () => _backupToCloud(context),
                              icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                              label: const Text('حفظ نسخة سحابية'),
                            ),
                            OutlinedButton.icon(
                              onPressed: auth.isSyncingBackup
                                  ? null
                                  : () => _restoreFromCloud(context),
                              icon: const Icon(Icons.cloud_download_outlined, size: 17),
                              label: const Text('استعادة النسخة'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                              ),
                              onPressed: auth.isLoading
                                  ? null
                                  : () => _confirmDeleteAccount(context),
                              icon: const Icon(Icons.delete_forever_outlined, size: 17),
                              label: const Text('حذف الحساب والبيانات السحابية'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (auth.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        child: Text(
                          auth.errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 18),

          // 5. عن التطبيق والمطوّر
          _SectionTitle(title: l10n.sectionAbout),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: primary.withValues(alpha: 0.14),
                    child: Icon(Icons.nights_stay_rounded, color: primary),
                  ),
                  title: const Text(
                    '${AppBranding.appNameAr} — ${AppBranding.phaseLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${l10n.appVersion} ${AppBranding.appVersion} • 100% محلياً بلا إنترنت أو إعلانات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.privacy_tip_outlined, color: primary),
                  title: const Text(
                    'سياسة الخصوصية وحذف البيانات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'عرض سياسة الخصوصية الكاملة المتوافقة مع Google Play',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () =>
                      _openExternalUrl(context, AppBranding.privacyPolicyUrl),
                ),
                const Divider(),
                Consumer(
                  builder: (context, ref, _) {
                    final madinah = ref.watch(madinahMushafProvider);
                    final downloadedStr = ArabicFormatters.formatInt(
                      madinah.downloadedCount,
                      useArabicDigits: settings.useArabicDigits,
                    );
                    final totalStr = ArabicFormatters.formatInt(
                      MadinahMushafService.totalPages,
                      useArabicDigits: settings.useArabicDigits,
                    );
                    final subtitle = madinah.isComplete
                        ? 'مكتمل بدون إنترنت ($totalStr/$totalStr صفحة • ${madinah.diskSizeLabel})'
                        : madinah.isBulkDownloading
                            ? 'جارٍ التحميل: $downloadedStr / $totalStr صفحة (${(madinah.progress * 100).round()}%)'
                            : 'محفوظ $downloadedStr / $totalStr صفحة — اضغط لتحميل المصحف كاملاً';
                    return ListTile(
                      leading: Icon(
                        madinah.isComplete
                            ? Icons.offline_pin_rounded
                            : Icons.download_for_offline_outlined,
                        color: primary,
                      ),
                      title: const Text(
                        'مصحف المدينة النبوية (تحميل كامل)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: madinah.isBulkDownloading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () => showMadinahDownloadManagerSheet(context),
                    );
                  },
                ),
                const Divider(),
                Consumer(
                  builder: (context, ref, _) {
                    final dyn = ref.watch(dynamicContentProvider);
                    return ListTile(
                      leading: Icon(Icons.auto_awesome_outlined, color: primary),
                      title: const Text(
                        'مزامنة الأذكار المتجددة (بالكيلوبايت)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.8, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        dyn.isSyncing
                            ? 'جارٍ فحص الأذكار الجديدة...'
                            : 'الأذكار المتجددة المحفوظة محلياً: ${dyn.adhkar.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: dyn.isSyncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 19),
                      onTap: dyn.isSyncing
                          ? null
                          : () async {
                              await ref
                                  .read(dynamicContentProvider.notifier)
                                  .syncNow(notifyNewAnnouncements: true);
                              if (!context.mounted) return;
                              final count =
                                  ref.read(dynamicContentProvider).adhkar.length;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تمت المزامنة بنجاح (الأذكار المتجددة: $count).',
                                  ),
                                ),
                              );
                            },
                    );
                  },
                ),
                const Divider(),
                Consumer(
                  builder: (context, ref, _) {
                    final update = ref.watch(appUpdateProvider);
                    final subtitle = update.isChecking
                        ? 'جارٍ التحقق من وجود إصدار أحدث...'
                        : update.isDownloading
                            ? 'جارٍ تنزيل التحديث (${(update.downloadProgress * 100).round()}%)...'
                            : update.hasUpdate
                                ? 'يتوفر تحديث جديد (${update.latestInfo!.version}) — اضغط للتحديث'
                                : (update.statusMessage ??
                                    'تحقق من التحديثات التلقائية دون إعادة تنزيل');
                    return ListTile(
                      leading: Icon(
                        Icons.system_update_rounded,
                        color: update.hasUpdate ? AppColors.gold : primary,
                      ),
                      title: const Text(
                        'التحقق من التحديثات التلقائية',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: update.isChecking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : (update.hasUpdate
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.gold,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'جديد',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.chevron_right_rounded)),
                      onTap: () async {
                        if (!update.hasUpdate) {
                          await ref
                              .read(appUpdateProvider.notifier)
                              .checkForUpdates(manual: true);
                        }
                        if (!context.mounted) return;
                        await showAppUpdateSheet(context);
                      },
                    );
                  },
                ),
                const Divider(),
                Consumer(
                  builder: (context, ref, _) {
                    final remote = ref.watch(remoteConfigProvider);
                    final rev = remote.config.revision;
                    final subtitle = remote.isSyncing
                        ? 'جارٍ مزامنة الإعدادات الفورية (بالكيلوبايت)...'
                        : (remote.statusMessage ??
                            (rev > 0
                                ? 'مزامنة فورية بالكيلوبايت (مراجعة #$rev) • بدون تحميل'
                                : 'تحديث فوري للمواقيت والهلال بالكيلوبايت بدون تحميل'));
                    return ListTile(
                      leading: Icon(Icons.sync_rounded, color: primary),
                      title: const Text(
                        'تحديث المواقيت والبيانات الفوري',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.2),
                      ),
                      trailing: remote.isSyncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 20),
                      onTap: () async {
                        await ref
                            .read(remoteConfigProvider.notifier)
                            .syncNow();
                        if (!context.mounted) return;
                        final msg =
                            ref.read(remoteConfigProvider).statusMessage;
                        if (msg != null && msg.isNotEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg)),
                          );
                        }
                      },
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.code_rounded, color: primary),
                  title: Text(
                    '${l10n.developerCreditLabel}: ${AppBranding.developerNameAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    '${AppBranding.developerNameEn} • © 2027',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.8),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.email_outlined, color: primary),
                  title: const Text(
                    'التواصل والدعم الفني',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    AppBranding.supportEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.8),
                  ),
                  trailing: const Icon(Icons.copy_rounded, size: 18),
                  onTap: () async {
                    await Clipboard.setData(
                      const ClipboardData(text: AppBranding.supportEmail),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تم نسخ البريد الإلكتروني للمطوّر'),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.chat_rounded,
                    color: Color(0xFF1EA952),
                  ),
                  title: const Text(
                    'التواصل المباشر عبر واتساب',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    '${AppBranding.supportWhatsappDisplay} • اضغط لبدء محادثة واتساب',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.2),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => _openWhatsappSupport(context),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.privacy_tip_outlined, color: primary),
                  title: const Text(
                    'سياسة الخصوصية',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'بياناتك 100% على جهازك بلا إعلانات أو تتبّع',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.2),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (ctx) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'سياسة الخصوصية — تطبيق ${AppBranding.appNameAr}',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '• لا نجمع أو نرسل أي بيانات شخصية إلى أي خادم خارجي.\n'
                              '• تُحفظ علامات المصحف والختمة وطاعاتك والسبحة محلياً على جهازك فقط.\n'
                              '• إذن الموقع (اختياري) يُستخدم محلياً لحساب مواقيت الصلاة والقبلة.\n'
                              '• التطبيق مجاني 100% وخالٍ تماماً من الإعلانات أو التتبّع.\n'
                              '• للتواصل: ${AppBranding.supportEmail} • واتساب: ${AppBranding.supportWhatsappDisplay}',
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.75,
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.share_rounded, color: primary),
                  title: const Text(
                    'مشاركة تطبيق إسلام مع الأصدقاء',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'الدالّ على الخير كفاعله — شارك رابط التحميل',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.2),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    SharePlus.instance.share(
                      ShareParams(
                        text: '🕌 تطبيق إسلام — مجاني 100% وبدون إعلانات ويعمل بدون إنترنت:\n'
                            'مواقيت الصلاة والأذان، المصحف بـ 9 تفاسير، الأذكار وحصن المسلم، السبحة، بوصلة القبلة، المكتبة العلمية، التقويم الهجري، والزكاة.\n\n'
                            '⬇️ رابط التحميل المباشر للأندرويد:\n${AppBranding.releasesPageUrl}\n\n'
                            'تطوير: ${AppBranding.developerNameAr}',
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.emeraldLight : AppColors.emerald,
        ),
      ),
    );
  }
}

class _MinuteAdjustmentsSheet extends ConsumerWidget {
  const _MinuteAdjustmentsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                l10n.minuteAdjustments,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: notifier.resetMinuteAdjustments,
                child: Text(l10n.resetAdjustments),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final prayer in AppPrayer.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                prayer.arabicName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: settings.adjustmentFor(prayer) > -30
                        ? () => notifier.setMinuteAdjustment(
                              prayer,
                              settings.adjustmentFor(prayer) - 1,
                            )
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      ArabicFormatters.formatSignedOffset(
                        settings.adjustmentFor(prayer),
                        useArabicDigits: settings.useArabicDigits,
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: settings.adjustmentFor(prayer) < 30
                        ? () => notifier.setMinuteAdjustment(
                              prayer,
                              settings.adjustmentFor(prayer) + 1,
                            )
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
