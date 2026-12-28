import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/home/presentation/widgets/date_navigation_bar.dart';
import 'package:islam/features/home/presentation/widgets/home_quran_resume_card.dart';
import 'package:islam/features/home/presentation/widgets/mosque_hero_header.dart';
import 'package:islam/features/home/presentation/widgets/prayer_times_strip.dart';
import 'package:islam/features/home/presentation/widgets/quick_services_grid.dart';
import 'package:islam/features/home/presentation/widgets/streak_bar_widget.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/notifications/presentation/widgets/prayer_alert_mode_sheet.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/streak/presentation/streak_provider.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final calculator = ref.watch(prayerCalculatorProvider);
    final hijriService = ref.watch(hijriDateServiceProvider);
    final dayOffset = ref.watch(selectedDayOffsetProvider);
    final todaySchedule = ref.watch(todayScheduleProvider);
    final tomorrowSchedule = ref.watch(tomorrowScheduleProvider);
    final selectedSchedule = ref.watch(selectedDayScheduleProvider);
    final streak = ref.watch(streakProvider);
    final lastRead = ref.watch(lastReadProvider);
    final khatmah = ref.watch(khatmahProvider);

    final tickNow = ref.watch(liveClockProvider).asData?.value ?? DateTime.now();
    final cityNow = calculator.nowInLocation(settings.location, tickNow);
    final activeStatus = todaySchedule.statusAt(cityNow, tomorrowSchedule);

    final selectedHijri = hijriService.fromGregorian(
      selectedSchedule.date,
      hijriOffsetDays: settings.hijriOffset,
    );
    final ramadanInfo = hijriService.ramadanCountdown(
      cityNow,
      hijriOffsetDays: settings.hijriOffset,
    );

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

    void showStreakDetails() {
      final countStr = ArabicFormatters.formatInt(
        streak.currentStreak,
        useArabicDigits: settings.useArabicDigits,
      );
      final headline = streak.isWeekCompleted
          ? l10n.streakCompletedWeek
          : (streak.currentStreak <= 1
              ? l10n.streakSingleDay
              : l10n.streakCurrentDays(countStr));

      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: AppColors.gold,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.streakDialogTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.streakPhase5Note,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.done),
                ),
              ],
            ),
          );
        },
      );
    }

    void handleServiceTap(IslamicServiceItem item) {
      switch (item.id) {
        case 'adhan':
          showAllPrayersAlertSheet(context);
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
        case 'adhkar':
          context.go('/adhkar');
          return;
        case 'tasbih':
          context.push('/tasbih');
          return;
        case 'duas':
          context.push('/adhkar/duas');
          return;
        case 'qibla':
          context.go('/qibla');
          return;
        default:
          showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            useSafeArea: true,
            builder: (context) => Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: item.color.withValues(alpha: 0.14),
                    child: Icon(item.icon, color: item.color, size: 30),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.comingSoonInPhase(
                      item.upcomingPhaseLabel ?? l10n.phase4Label,
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.done),
                  ),
                ],
              ),
            ),
          );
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
                // 1. شريط «تابع تطورك» (نقاط الأيام 1–7)
                StreakBarWidget(
                  streak: streak,
                  useArabicDigits: settings.useArabicDigits,
                  onTap: showStreakDetails,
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

                // 3. شريط الصلوات الستة + منتصف الليل والثلث الأخير
                PrayerTimesStrip(
                  schedule: selectedSchedule,
                  highlightedPrayer:
                      dayOffset == 0 ? activeStatus.nextPrayer : null,
                  alertModes: settings.alertModes,
                  use24Hour: settings.use24Hour,
                  useArabicDigits: settings.useArabicDigits,
                  onPrayerTap: (prayer) =>
                      showSinglePrayerAlertSheet(context, prayer),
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
                            },
                          ).toString(),
                        );
                      }
                    },
                  ),
                ],
                const SizedBox(height: 12),

                // 5. شبكة الخدمات الإسلامية السريعة
                QuickServicesGrid(onServiceTap: handleServiceTap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
