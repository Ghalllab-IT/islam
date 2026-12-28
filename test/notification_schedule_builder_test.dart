import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/notifications/domain/notification_schedule_builder.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  const calculator = PrayerCalculatorService();
  const builder = NotificationScheduleBuilder(calculator);

  group('NotificationScheduleBuilder', () {
    test('builds 7-day schedule skipping silent prayers and past timestamps', () {
      final settings = AppSettings.defaults().copyWith(
        alertModes: const {
          AppPrayer.fajr: PrayerAlertMode.adhan,
          AppPrayer.sunrise: PrayerAlertMode.silent,
          AppPrayer.dhuhr: PrayerAlertMode.takbir,
          AppPrayer.asr: PrayerAlertMode.gentle,
          AppPrayer.maghrib: PrayerAlertMode.adhan,
          AppPrayer.isha: PrayerAlertMode.silent,
        },
        prePrayerMinutes: 10,
      );

      final now = DateTime.utc(2026, 12, 28, 0, 1); // 03:01 بتوقيت صنعاء
      final alerts = builder.buildSchedule(
        settings: settings,
        now: now,
        daysAhead: 7,
      );

      // 4 صلوات مفعّلة × (تنبيه دخول الوقت + تنبيه قبل 10 دقائق) × 7 أيام = 56 تنبيه
      expect(alerts.length, 56);

      // لا توجد تنبيهات للشروق أو العشاء (صامتة)
      expect(alerts.any((a) => a.prayer == AppPrayer.sunrise), isFalse);
      expect(alerts.any((a) => a.prayer == AppPrayer.isha), isFalse);

      // جميع التنبيهات في المستقبل ومرتبة زمنياً
      for (int i = 0; i < alerts.length; i++) {
        expect(alerts[i].scheduledAt.isAfter(now), isTrue);
        if (i > 0) {
          expect(
            alerts[i].scheduledAt.isBefore(alerts[i - 1].scheduledAt),
            isFalse,
          );
        }
      }

      // التحقق من ربط القنوات الصوتية الصحيحة
      final dhuhrMain = alerts.firstWhere(
        (a) => a.prayer == AppPrayer.dhuhr && !a.isPreReminder,
      );
      expect(dhuhrMain.channelId, NotificationChannelIds.takbir);
      expect(dhuhrMain.soundResource, NotificationSoundResources.takbir);

      final dhuhrPre = alerts.firstWhere(
        (a) => a.prayer == AppPrayer.dhuhr && a.isPreReminder,
      );
      expect(dhuhrPre.channelId, NotificationChannelIds.reminder);
      expect(dhuhrMain.scheduledAt.difference(dhuhrPre.scheduledAt).inMinutes, 10);
    });

    test('omits pre-prayer reminders when prePrayerMinutes is 0', () {
      final settings = AppSettings.defaults().copyWith(prePrayerMinutes: 0);
      final now = DateTime.utc(2026, 12, 28, 0, 1);

      final alerts = builder.buildSchedule(
        settings: settings,
        now: now,
        daysAhead: 3,
      );

      // 5 صلوات مفعّلة × 3 أيام = 15 تنبيه (بدون أي تنبيه مسبق)
      expect(alerts.length, 15);
      expect(alerts.any((a) => a.isPreReminder), isFalse);
    });
  });
}
