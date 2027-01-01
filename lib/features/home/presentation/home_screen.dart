import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/services/app_update_service.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/home/presentation/widgets/app_update_banner.dart';
import 'package:islam/features/home/presentation/widgets/date_navigation_bar.dart';
import 'package:islam/features/home/presentation/widgets/home_quran_resume_card.dart';
import 'package:islam/features/home/presentation/widgets/mosque_hero_header.dart';
import 'package:islam/features/home/presentation/widgets/prayer_times_strip.dart';
import 'package:islam/features/home/presentation/widgets/quick_services_grid.dart';
import 'package:islam/features/home/presentation/widgets/streak_bar_widget.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/notifications/presentation/widgets/prayer_alert_mode_sheet.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/prayer_times/presentation/widgets/calculation_method_picker_sheet.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/tafsir_manager_sheet.dart';
import 'package:islam/features/streak/presentation/streak_provider.dart';
import 'package:islam/features/traveler/presentation/traveler_provider.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(remoteConfigProvider.notifier).syncSilently();
      ref.read(appUpdateProvider.notifier).checkSilentlyOnce();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final remoteState = ref.watch(remoteConfigProvider);
    final remoteConfig = remoteState.config;
    final calculator = ref.watch(prayerCalculatorProvider);
    final hijriService = ref.watch(hijriDateServiceProvider);
    final dayOffset = ref.watch(selectedDayOffsetProvider);
    final todaySchedule = ref.watch(todayScheduleProvider);
    final tomorrowSchedule = ref.watch(tomorrowScheduleProvider);
    final selectedSchedule = ref.watch(selectedDayScheduleProvider);
    final streak = ref.watch(streakProvider);
    final lastRead = ref.watch(lastReadProvider);
    final khatmah = ref.watch(khatmahProvider);
    final traveler = ref.watch(travelerProvider);

    final tickNow = ref.watch(liveClockProvider).asData?.value ?? DateTime.now();
    final cityNow = calculator.nowInLocation(settings.location, tickNow);
    final activeStatus = todaySchedule.statusAt(cityNow, tomorrowSchedule);

    final effectiveHijriOffset = remoteConfig.effectiveHijriOffset(
      userManualOffset: settings.hijriOffset,
      countryCode: settings.location.countryCode,
    );
    final selectedHijri = hijriService.fromGregorian(
      selectedSchedule.date,
      hijriOffsetDays: effectiveHijriOffset,
    );
    final ramadanInfo = hijriService.ramadanCountdown(
      cityNow,
      hijriOffsetDays: effectiveHijriOffset,
    );
    final announcement = remoteState.visibleAnnouncement;
    final adminAnnouncement =
        ref.watch(dynamicContentProvider).visibleHomeAnnouncement;

    void shareSchedule() {
      final hijriStr = selectedHijri.formatAr(
        useArabicDigits: settings.useArabicDigits,
      );
      final gregStr = ArabicFormatters.formatGregorianDate(
        selectedSchedule.date,
        useArabicDigits: settings.useArabicDigits,
      );
      final lines = [
        '🕌 مواقيت الصلاة — ${settings.location.displayLabel}',
        '📅 $hijriStr ($gregStr)',
        '🧭 ${settings.calculationMethod.arabicName}',
        '',
        for (final entry in selectedSchedule.entries)
          '• ${entry.prayer.arabicName}: ${ArabicFormatters.formatTime(entry.time, use24Hour: settings.use24Hour, useArabicDigits: settings.useArabicDigits)}',
        '',
        '🌙 ${l10n.midnight}: ${ArabicFormatters.formatTime(selectedSchedule.middleOfTheNight, use24Hour: settings.use24Hour, useArabicDigits: settings.useArabicDigits)}',
        '✨ ${l10n.lastThird}: ${ArabicFormatters.formatTime(selectedSchedule.lastThirdOfTheNight, use24Hour: settings.use24Hour, useArabicDigits: settings.useArabicDigits)}',
        '',
        'عبر تطبيق ${AppBranding.appNameAr} • ${AppBranding.developerNameAr}',
      ];
      SharePlus.instance.share(ShareParams(text: lines.join('\n')));
    }

    void shareRamadan() {
      final numStr = ArabicFormatters.formatInt(
        ramadanInfo.isInRamadan
            ? ramadanInfo.currentRamadanDay
            : ramadanInfo.daysRemaining,
        useArabicDigits: settings.useArabicDigits,
      );
      final text = ramadanInfo.isInRamadan
          ? '🌙 ${l10n.todayInRamadan(numStr)} — اللهم تقبّل صيامنا وقيامنا.\nعبر تطبيق ${AppBranding.appNameAr}'
          : '🌙 ${l10n.daysUntilRamadan(numStr)} — اللهم بلغنا رمضان لا فاقدين ولا مفقودين.\nعبر تطبيق ${AppBranding.appNameAr}';
      SharePlus.instance.share(ShareParams(text: text));
    }

    void handleServiceTap(IslamicServiceItem item) {
      switch (item.id) {
        case 'adhan':
          showAllPrayersAlertSheet(context);
          return;
        case 'reminders':
          context.push('/smart-reminders');
          return;
        case 'settings':
          context.go('/settings');
          return;
        case 'quran':
          context.go('/quran');
          return;
        case 'khatmah':
          context.push('/khatmah');
          return;
        case 'tajweed':
          context.push('/tajweed-book');
          return;
        case 'hifz':
          context.push('/hifz-recitation');
          return;
        case 'tafsirs':
          showTafsirManagerSheet(context);
          return;
        case 'library':
          context.push('/library');
          return;
        case 'kunooz':
          context.push('/adhkar/kunooz');
          return;
        case 'adhkar':
          context.go('/adhkar');
          return;
        case 'tasbih':
          context.push('/tasbih');
          return;
        case 'duas':
          context.push('/adhkar/duas');
          return;
        case 'hisn':
          context.push('/adhkar/hisn');
          return;
        case 'qibla':
          context.go('/qibla');
          return;
        case 'calendar':
          context.push('/calendar');
          return;
        case 'zakat':
          context.push('/zakat');
          return;
        case 'taatak':
          context.push('/taatak');
          return;
        case 'traveler':
          context.push('/traveler');
          return;
        case 'search':
          context.push('/search');
          return;
      }
    }

    final showResumeCard =
        (khatmah != null && !khatmah.isCompleted) || lastRead != null;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: MosqueHeroHeader(
              status: activeStatus,
              location: settings.location,
              ramadanInfo: ramadanInfo,
              useArabicDigits: settings.useArabicDigits,
              onLocationTap: () => showCityPickerSheet(context),
              onThemeToggle: () => ref
                  .read(settingsProvider.notifier)
                  .toggleDarkLight(Theme.of(context).brightness),
              onNotificationsTap: () => showAllPrayersAlertSheet(context),
              onShareRamadan: shareRamadan,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            sliver: SliverList.list(
              children: [
                // تبويب التحديث التلقائي الذكي (يظهر تلقائياً فقط عند وجود إصدار أحدث وإنترنت)
                const AppUpdateBanner(),

                // بطاقة إشعار الإدارة الأحدث (عام أو إشعار تحديث — قابلة للإغلاق)
                if (adminAnnouncement != null) ...[
                  Card(
                    color: (adminAnnouncement.type == 'update'
                            ? AppColors.gold
                            : AppColors.emerald)
                        .withValues(alpha: 0.12),
                    child: ListTile(
                      dense: true,
                      onTap: adminAnnouncement.type == 'update'
                          ? () => ref
                              .read(appUpdateProvider.notifier)
                              .checkForUpdates(manual: true)
                          : null,
                      leading: Icon(
                        adminAnnouncement.type == 'update'
                            ? Icons.system_update_rounded
                            : Icons.notifications_active_rounded,
                        color: adminAnnouncement.type == 'update'
                            ? AppColors.gold
                            : AppColors.emerald,
                      ),
                      title: Text(
                        adminAnnouncement.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: adminAnnouncement.body.isNotEmpty
                          ? Text(
                              adminAnnouncement.body,
                              style: const TextStyle(fontSize: 11.8),
                            )
                          : null,
                      trailing: IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => ref
                            .read(dynamicContentProvider.notifier)
                            .dismissAnnouncementBanner(adminAnnouncement.id),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // بطاقة تنبيه/تهنئة فورية سحابية (بالكيلوبايت — لا تظهر إلا عند تفعيل إعلان موسمي)
                if (announcement != null) ...[
                  Card(
                    color: AppColors.emerald.withValues(alpha: 0.10),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.campaign_rounded,
                        color: AppColors.emerald,
                      ),
                      title: Text(
                        announcement.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: announcement.body.isNotEmpty
                          ? Text(
                              announcement.body,
                              style: const TextStyle(fontSize: 11.8),
                            )
                          : null,
                      trailing: announcement.dismissible
                          ? IconButton(
                              tooltip: 'إغلاق',
                              onPressed: () => ref
                                  .read(remoteConfigProvider.notifier)
                                  .dismissAnnouncement(announcement.id),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                if (traveler.isTravelerMode) ...[
                  Card(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    child: ListTile(
                      dense: true,
                      onTap: () => context.push('/traveler'),
                      leading: const Icon(
                        Icons.luggage_rounded,
                        color: AppColors.gold,
                      ),
                      title: Text(
                        l10n.travelerModeActive,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: const Text(
                        'تذكير برخصة قصر الرباعية وجمع الصلوات',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // 1. شريط «تابع تطورك» (نقاط الأيام 1–7) — يفتح صفحة «طاعاتك» مباشرة
                StreakBarWidget(
                  streak: streak,
                  useArabicDigits: settings.useArabicDigits,
                  onTap: () => context.push('/taatak'),
                ),
                const SizedBox(height: 10),

                // 2. شريط التاريخ الهجري والميلادي مع التنقل والمشاركة
                DateNavigationBar(
                  selectedDate: selectedSchedule.date,
                  hijriInfo: selectedHijri,
                  isToday: dayOffset == 0,
                  useArabicDigits: settings.useArabicDigits,
                  onPreviousDay: () => ref
                      .read(selectedDayOffsetProvider.notifier)
                      .previousDay(),
                  onNextDay: () =>
                      ref.read(selectedDayOffsetProvider.notifier).nextDay(),
                  onResetToday: () => ref
                      .read(selectedDayOffsetProvider.notifier)
                      .resetToToday(),
                  onShare: shareSchedule,
                ),
                const SizedBox(height: 10),

                // 3. شريط الصلوات الستة + منتصف الليل والثلث الأخير + شارة التقويم المفعّل
                PrayerTimesStrip(
                  schedule: selectedSchedule,
                  highlightedPrayer:
                      dayOffset == 0 ? activeStatus.nextPrayer : null,
                  alertModes: settings.alertModes,
                  use24Hour: settings.use24Hour,
                  useArabicDigits: settings.useArabicDigits,
                  onPrayerTap: (prayer) =>
                      showSinglePrayerAlertSheet(context, prayer),
                  calculationMethod: settings.calculationMethod,
                  onCalculationMethodTap: () =>
                      showCalculationMethodPickerSheet(context),
                ),

                // 4. بطاقة ذكية لمتابعة القراءة أو ورد الختمة اليوم
                if (showResumeCard) ...[
                  const SizedBox(height: 10),
                  HomeQuranResumeCard(
                    lastRead: lastRead,
                    khatmah: khatmah,
                    useArabicDigits: settings.useArabicDigits,
                    onResumeTap: () {
                      if (khatmah != null && !khatmah.isCompleted) {
                        context.push(
                          Uri(
                            path: '/quran/read',
                            queryParameters: {
                              'page': khatmah.todayStartPage.toString(),
                              'wirdEnd': khatmah.todayEndPage.toString(),
                            },
                          ).toString(),
                        );
                      } else if (lastRead != null) {
                        context.push(
                          Uri(
                            path: '/quran/read',
                            queryParameters: {
                              'page': lastRead.page.toString(),
                              'surah': lastRead.surahNumber.toString(),
                              'ayah': lastRead.ayahNumber.toString(),
                            },
                          ).toString(),
                        );
                      }
                    },
                  ),
                ],
                const SizedBox(height: 12),

                // 5. شبكة الخدمات الإسلامية السريعة بأيقوناتها المخصصة
                QuickServicesGrid(onServiceTap: handleServiceTap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
