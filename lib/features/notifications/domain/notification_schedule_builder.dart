import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

class NotificationChannelIds {
  const NotificationChannelIds._();

  static const String adhan = 'prayer_channel_adhan_v3';
  static const String takbir = 'prayer_channel_takbir_v3';
  static const String gentle = 'prayer_channel_gentle_v3';
  static const String reminder = 'prayer_channel_reminder_v3';
  static const String smartReminders = 'smart_reminders_v1';
}

class NotificationSoundResources {
  const NotificationSoundResources._();

  static const String adhanFull = 'adhan_full';
  static const String takbir = 'takbir';
  static const String gentleChime = 'gentle_chime';
}

class ScheduledPrayerAlert {
  const ScheduledPrayerAlert({
    required this.id,
    required this.prayer,
    required this.alertMode,
    required this.scheduledAt,
    required this.channelId,
    required this.soundResource,
    required this.title,
    required this.body,
    required this.isPreReminder,
  });

  final int id;
  final AppPrayer prayer;
  final PrayerAlertMode alertMode;
  final DateTime scheduledAt;
  final String channelId;
  final String soundResource;
  final String title;
  final String body;
  final bool isPreReminder;
}

/// مولّد خطة التنبيهات المتدحرجة لمدة 7 أيام (منطق نقي قابل للاختبار بالكامل بدون اعتماد على النظام)
class NotificationScheduleBuilder {
  const NotificationScheduleBuilder(this._calculator);

  final PrayerCalculatorService _calculator;

  List<ScheduledPrayerAlert> buildSchedule({
    required AppSettings settings,
    required DateTime now,
    int daysAhead = 7,
    RemotePrayerRule? remoteOverride,
  }) {
    final alerts = <ScheduledPrayerAlert>[];
    final cityNow = _calculator.nowInLocation(settings.location, now);
    final baseDay = DateTime(cityNow.year, cityNow.month, cityNow.day);

    for (int dayIndex = 0; dayIndex < daysAhead; dayIndex++) {
      final targetDate = baseDay.add(Duration(days: dayIndex));
      final schedule = _calculator.calculate(
        date: targetDate,
        location: settings.location,
        method: settings.calculationMethod,
        madhab: settings.madhab,
        minuteAdjustments: settings.minuteAdjustments,
        remoteOverride: remoteOverride,
      );

      for (final entry in schedule.entries) {
        final prayer = entry.prayer;
        final mode = settings.alertModeFor(prayer);
        if (!mode.isEnabled) continue;

        final prayerTime = entry.time;
        final baseId = 1000 + (dayIndex * 20) + (prayer.index * 2);

        // تنبيه وقت دخول الصلاة
        if (prayerTime.isAfter(now)) {
          final isSunrise = prayer == AppPrayer.sunrise;
          alerts.add(
            ScheduledPrayerAlert(
              id: baseId,
              prayer: prayer,
              alertMode: mode,
              scheduledAt: prayerTime,
              channelId: channelIdForMode(mode),
              soundResource: soundResourceForMode(mode),
              title: isSunrise ? 'وقت الشروق' : 'أذان ${prayer.arabicName}',
              body: isSunrise
                  ? 'أشرقت الشمس بتوقيت ${settings.location.nameAr}'
                  : 'حان الآن موعد صلاة ${prayer.arabicName} بتوقيت ${settings.location.nameAr}',
              isPreReminder: false,
            ),
          );
        }

        // تنبيه ما قبل الصلاة (للصلوات الخمس المفعّلة فقط)
        if (prayer.isObligatory && settings.prePrayerMinutes > 0) {
          final reminderTime = prayerTime.subtract(
            Duration(minutes: settings.prePrayerMinutes),
          );
          if (reminderTime.isAfter(now)) {
            alerts.add(
              ScheduledPrayerAlert(
                id: baseId + 1,
                prayer: prayer,
                alertMode: PrayerAlertMode.gentle,
                scheduledAt: reminderTime,
                channelId: NotificationChannelIds.reminder,
                soundResource: NotificationSoundResources.gentleChime,
                title: 'اقترب موعد صلاة ${prayer.arabicName}',
                body:
                    'متبقي ${settings.prePrayerMinutes} دقيقة على أذان ${prayer.arabicName}',
                isPreReminder: true,
              ),
            );
          }
        }
      }
    }

    alerts.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return alerts;
  }

  static String channelIdForMode(PrayerAlertMode mode) {
    switch (mode) {
      case PrayerAlertMode.adhan:
        return NotificationChannelIds.adhan;
      case PrayerAlertMode.takbir:
        return NotificationChannelIds.takbir;
      case PrayerAlertMode.gentle:
        return NotificationChannelIds.gentle;
      case PrayerAlertMode.silent:
        return NotificationChannelIds.gentle;
    }
  }

  static String soundResourceForMode(PrayerAlertMode mode) {
    switch (mode) {
      case PrayerAlertMode.adhan:
        return NotificationSoundResources.adhanFull;
      case PrayerAlertMode.takbir:
        return NotificationSoundResources.takbir;
      case PrayerAlertMode.gentle:
      case PrayerAlertMode.silent:
        return NotificationSoundResources.gentleChime;
    }
  }
}
