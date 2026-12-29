import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';

/// مزامنة مواقيت الصلاة والتاريخ الهجري تلقائياً مع ويدجتَي الشاشة الرئيسية لأندرويد
class PrayerWidgetSyncService {
  const PrayerWidgetSyncService();

  static const MethodChannel _channel = MethodChannel(
    'com.ghallab.muslimcompanion/widgets',
  );

  Future<void> sync(Map<String, dynamic> payload) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('updatePrayerWidgets', payload);
    } catch (_) {
      // لا يوجد معالج قناة في الاختبارات أو المنصات غير الداعمة
    }
  }
}

final prayerWidgetSyncServiceProvider = Provider<PrayerWidgetSyncService>(
  (_) => const PrayerWidgetSyncService(),
);

/// يراقب تغيّر الموقع أو المواقيت ويحدّث ويدجتَي أندرويد تلقائياً بالخلفية
final prayerWidgetSyncProvider = Provider<void>((ref) {
  final settings = ref.watch(settingsProvider);
  if (!settings.onboardingCompleted) return;

  final remoteConfig = ref.watch(remoteConfigProvider).config;
  final todaySchedule = ref.watch(todayScheduleProvider);
  final tomorrowSchedule = ref.watch(tomorrowScheduleProvider);
  final calculator = ref.watch(prayerCalculatorProvider);
  final hijriService = ref.watch(hijriDateServiceProvider);
  final syncService = ref.watch(prayerWidgetSyncServiceProvider);

  final cityNow = calculator.nowInLocation(settings.location);
  final activeStatus = todaySchedule.statusAt(cityNow, tomorrowSchedule);
  final hijri = hijriService.fromGregorian(
    todaySchedule.date,
    hijriOffsetDays: remoteConfig.effectiveHijriOffset(
      userManualOffset: settings.hijriOffset,
      countryCode: settings.location.countryCode,
    ),
  );

  String fmt(DateTime t) => ArabicFormatters.formatTime(
        t,
        use24Hour: settings.use24Hour,
        useArabicDigits: settings.useArabicDigits,
      );

  final nextPrayerTime = todaySchedule.entries[activeStatus.nextPrayer.index]
      .time;

  syncService.sync({
    'city': settings.location.displayLabel,
    'hijriDate': hijri.formatAr(useArabicDigits: settings.useArabicDigits),
    'nextPrayerName': activeStatus.nextPrayer.arabicName,
    'nextPrayerTime': fmt(nextPrayerTime),
    'nextPrayerIndex': activeStatus.nextPrayer.index,
    'fajr': fmt(todaySchedule.fajr),
    'sunrise': fmt(todaySchedule.sunrise),
    'dhuhr': fmt(todaySchedule.dhuhr),
    'asr': fmt(todaySchedule.asr),
    'maghrib': fmt(todaySchedule.maghrib),
    'isha': fmt(todaySchedule.isha),
    'prayerEpochs': [
      todaySchedule.fajr.millisecondsSinceEpoch,
      todaySchedule.sunrise.millisecondsSinceEpoch,
      todaySchedule.dhuhr.millisecondsSinceEpoch,
      todaySchedule.asr.millisecondsSinceEpoch,
      todaySchedule.maghrib.millisecondsSinceEpoch,
      todaySchedule.isha.millisecondsSinceEpoch,
    ],
  });
});
