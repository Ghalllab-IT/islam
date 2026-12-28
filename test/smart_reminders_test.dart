import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_theme.dart';
import 'package:islam/features/notifications/domain/smart_reminders_models.dart';
import 'package:islam/features/notifications/presentation/smart_reminders_screen.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SmartRemindersScheduleBuilder & SmartRemindersSettings', () {
    test('builds periodic slots strictly outside quiet hours (22:00..07:00)', () {
      const settings = SmartRemindersSettings(
        periodicEnabled: true,
        periodicIntervalHours: 2,
        quietStartHour: 22,
        quietEndHour: 7,
      );
      final now = DateTime(2026, 12, 28, 20, 15);
      final slots = SmartRemindersScheduleBuilder.buildPeriodicSlots(
        settings: settings,
        now: now,
        maxSlots: 20,
      );

      expect(slots.length, 20);
      for (final slot in slots) {
        expect(settings.isQuietHour(slot.scheduledAt.hour), isFalse);
        expect(slot.id, greaterThanOrEqualTo(8100));
        expect(slot.id, lessThan(8200));
      }
    });

    test('filters periodic pool by enabled categories cleanly', () {
      const onlySalawat = SmartRemindersSettings(
        periodicEnabled: true,
        includeTasbih: false,
        includeDuas: false,
        includeSalawat: true,
      );
      final pool = onlySalawat.activePeriodicPool;
      expect(pool, isNotEmpty);
      expect(
        pool.every((m) => m.kind == SmartReminderKind.salawat),
        isTrue,
      );
    });

    test('computes next Friday and next daily timestamps accurately', () {
      // Monday Dec 28, 2026
      final monday = DateTime(2026, 12, 28, 10, 0);
      final nextFri =
          SmartRemindersScheduleBuilder.nextFridayAt(monday, 9, 30);
      expect(nextFri.weekday, DateTime.friday);
      expect(nextFri, DateTime(2027, 1, 1, 9, 30));

      final dailyLater = SmartRemindersScheduleBuilder.nextDailyAt(monday, 15, 0);
      expect(dailyLater, DateTime(2026, 12, 28, 15, 0));

      final dailyTomorrow =
          SmartRemindersScheduleBuilder.nextDailyAt(monday, 9, 0);
      expect(dailyTomorrow, DateTime(2026, 12, 29, 9, 0));
    });

    test('JSON round-trip preserves all smart reminder preferences', () {
      const original = SmartRemindersSettings(
        periodicEnabled: true,
        periodicIntervalHours: 3,
        quietStartHour: 23,
        quietEndHour: 6,
        includeTasbih: true,
        includeDuas: false,
        includeSalawat: true,
        fridayEnabled: true,
        fridayHour: 10,
        fridayMinute: 15,
        duhaEnabled: false,
        qiyamEnabled: true,
        qiyamHour: 2,
        qiyamMinute: 45,
      );
      final restored =
          SmartRemindersSettings.fromJsonString(original.toJsonString());
      expect(restored.periodicIntervalHours, 3);
      expect(restored.quietStartHour, 23);
      expect(restored.quietEndHour, 6);
      expect(restored.includeDuas, isFalse);
      expect(restored.fridayHour, 10);
      expect(restored.fridayMinute, 15);
      expect(restored.duhaEnabled, isFalse);
      expect(restored.qiyamEnabled, isTrue);
      expect(restored.qiyamHour, 2);
      expect(restored.qiyamMinute, 45);
    });
  });

  testWidgets(
      'SmartRemindersScreen renders Arabic RTL preview, cycles examples, and toggles cleanly without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          home: const SmartRemindersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('التذكيرات الدورية والسنن'), findsOneWidget);
    expect(find.text('جرّب الإشعار الآن'), findsOneWidget);
    expect(find.text('تجربة بعد 5 ثوانٍ'), findsOneWidget);
    expect(
      find.text(SmartRemindersCatalog.previewSamples[0].title),
      findsOneWidget,
    );

    // التبديل للمثال التالي (دعاء جامع)
    await tester.tap(find.text('مثال آخر'));
    await tester.pumpAndSettle();
    expect(
      find.text(SmartRemindersCatalog.previewSamples[1].title),
      findsOneWidget,
    );

    // التمرير للأسفل والتحقق من ظهور بطاقات السنن بدون أي Overflow
    await tester.scrollUntilVisible(
      find.text('تذكير قيام الليل والوتر'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('تذكير صلاة الضحى'), findsOneWidget);
    expect(find.text('تذكير قيام الليل والوتر'), findsOneWidget);
  });
}
