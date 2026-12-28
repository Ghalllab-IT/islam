import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/app.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  Future<Widget> buildTestApp({
    required bool onboardingCompleted,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final initial = AppSettings.defaults().copyWith(
      onboardingCompleted: onboardingCompleted,
      themeMode: themeMode,
    );
    await initial.save(prefs);

    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        // تجميد الساعة الحية في اختبارات الواجهة لمنع انتظار المؤقت الدوري
        liveClockProvider.overrideWith(
          (ref) => Stream.value(DateTime.utc(2026, 12, 28, 15, 0)),
        ),
      ],
      child: const IslamApp(),
    );
  }

  testWidgets('Onboarding 2-step flow navigates to HomeScreen cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(await buildTestApp(onboardingCompleted: false));
    await tester.pumpAndSettle();

    expect(find.text('مرحباً بك في إسلام'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    expect(find.text('فعّل تنبيهات الأذان'), findsOneWidget);
    expect(find.text('ابدأ الاستخدام'), findsOneWidget);

    await tester.tap(find.text('ابدأ الاستخدام'));
    await tester.pumpAndSettle();

    expect(find.text('تابع تطورك'), findsOneWidget);
    expect(find.text('صنعاء، اليمن'), findsOneWidget);
  });

  testWidgets('HomeScreen renders Arabic RTL prayer times, streak, and date navigation without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    // التحقق من العناصر الأساسية في الشاشة الرئيسية
    expect(find.text('إسلام'), findsOneWidget);
    expect(find.text('صنعاء، اليمن'), findsOneWidget);
    expect(find.text('تابع تطورك'), findsOneWidget);
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('المغرب'), findsOneWidget);
    expect(find.text('العشاء'), findsOneWidget);
    expect(find.text('الخدمات الإسلامية'), findsOneWidget);

    // التنقل لليوم التالي يظهر زر العودة لليوم
    await tester.tap(find.byTooltip('اليوم التالي'));
    await tester.pumpAndSettle();
    expect(find.text('العودة إلى اليوم'), findsOneWidget);

    // العودة إلى اليوم
    await tester.tap(find.text('العودة إلى اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('العودة إلى اليوم'), findsNothing);
  });

  testWidgets('Dark mode and Settings navigation work smoothly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.dark),
    );
    await tester.pumpAndSettle();

    // الانتقال إلى تبويب الإعدادات في الشريط السفلي
    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();

    expect(find.text('حساب أوقات الصلاة والتقويم'), findsOneWidget);
    expect(find.text('طريقة الحساب'), findsOneWidget);
  });

  testWidgets('Quran tab loads Surahs, opens Mushaf reader, and Khatmah planner works', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    // الانتقال لتبويب المصحف في الشريط السفلي
    await tester.tap(find.text('المصحف').last);
    await tester.pumpAndSettle();

    expect(find.text('المصحف الشريف'), findsOneWidget);
    expect(find.text('سُورَةُ ٱلْفَاتِحَةِ'), findsOneWidget);

    // فتح شاشة الختمة الذكية وإنشاء ختمة 30 يوماً
    await tester.tap(find.text('الختمة').first);
    await tester.pumpAndSettle();

    expect(find.text('الختمة الذكية'), findsOneWidget);
    await tester.ensureVisible(find.text('إنشاء ختمة جديدة'));
    await tester.tap(find.text('إنشاء ختمة جديدة'));
    await tester.pumpAndSettle();

    expect(find.text('ورد اليوم'), findsOneWidget);
    expect(find.text('اقرأ ورد اليوم الآن'), findsOneWidget);

    // فتح قارئ المصحف مباشرة على ورد اليوم
    await tester.tap(find.text('اقرأ ورد اليوم الآن'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('النزول التلقائي'), findsOneWidget);
    expect(find.byTooltip('مراجعة الحفظ'), findsOneWidget);
  });
}
