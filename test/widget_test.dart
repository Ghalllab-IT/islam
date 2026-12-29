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

    expect(find.byTooltip('أدوات المصحف والقراء'), findsOneWidget);
    expect(find.byTooltip('إعدادات القراءة'), findsOneWidget);
  });

  testWidgets('Adhkar Hub, interactive Reader, Tasbih, Kunooz, and Hisn al-Muslim render cleanly without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    // الانتقال إلى تبويب الأذكار من الشريط السفلي
    await tester.tap(find.text('الأذكار').last);
    await tester.pumpAndSettle();

    expect(find.text('الأذكار المنوّعة'), findsOneWidget);
    expect(find.text('ورد الأذكار اليومي'), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsOneWidget);

    // فتح أذكار الصباح في قارئ الأذكار التفاعلي
    await tester.tap(find.text('أذكار الصباح'));
    await tester.pumpAndSettle();

    expect(find.text('الأذكار الكاملة'), findsOneWidget);
    expect(find.text('الأذكار المختصرة'), findsOneWidget);

    // التبديل إلى الوضع المختصر ثم عرض القائمة الرأسية
    await tester.tap(find.text('الأذكار المختصرة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('قائمة رأسية'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('بطاقات'));
    await tester.pumpAndSettle();

    // الرجوع إلى شاشة الأذكار
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // فتح السبحة الإلكترونية والتبديل بين وضع السبحة والعدّاد
    await tester.ensureVisible(find.text('السبحة'));
    await tester.tap(find.text('السبحة'));
    await tester.pumpAndSettle();

    expect(find.text('السبحة الإلكترونية'), findsOneWidget);
    expect(find.text('السبحة'), findsWidgets);
    expect(find.text('العدّاد'), findsOneWidget);
    await tester.tap(find.text('العدّاد'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // فتح كنوز من الذكر
    await tester.ensureVisible(find.text('كنوز من الذكر'));
    await tester.tap(find.text('كنوز من الذكر'));
    await tester.pumpAndSettle();
    expect(find.text('كنوز من الذكر'), findsWidgets);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // فتح حصن المسلم
    await tester.ensureVisible(find.text('حصن المسلم'));
    await tester.tap(find.text('حصن المسلم'));
    await tester.pumpAndSettle();
    expect(find.text('حصن المسلم'), findsWidgets);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // فتح الأدعية المأثورة
    await tester.ensureVisible(find.text('الدعاء'));
    await tester.tap(find.text('الدعاء'));
    await tester.pumpAndSettle();
    expect(find.text('الأدعية المأثورة'), findsOneWidget);
    expect(find.text('قرآنية'), findsOneWidget);
    expect(find.text('الأنبياء'), findsOneWidget);
    expect(find.text('نبوية'), findsOneWidget);
    expect(find.text('أدعيتي'), findsOneWidget);
  });

  testWidgets('Default theme is Light and Mushaf reader renders cleanly in Landscape orientation', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final emptyPrefs = await SharedPreferences.getInstance();
    expect(AppSettings.defaults().themeMode, ThemeMode.light);
    expect(AppSettings.load(emptyPrefs).themeMode, ThemeMode.light);

    // اختبار القراءة الأفقية في المصحف بدون أي تداخل أو Overflow
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    // فتح المصحف ثم سورة الفاتحة في الوضع الأفقي
    await tester.tap(find.text('المصحف').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('سُورَةُ ٱلْفَاتِحَةِ'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('الوضع العمودي'), findsOneWidget);
    expect(find.byTooltip('أدوات المصحف والقراء'), findsOneWidget);
  });

  testWidgets('Phase 4 & 5 screens (Qibla, Calendar, Zakat, Taatak, Traveler) render cleanly without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      await buildTestApp(onboardingCompleted: true, themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    // 1. فتح تبويب القبلة والتحقق من أنماط البوصلة الثلاثة
    await tester.tap(find.text('القبلة').last);
    await tester.pumpAndSettle();
    expect(find.text('اتجاه القبلة'), findsOneWidget);
    expect(find.text('كلاسيكي زمردي'), findsOneWidget);
    expect(find.text('حديث هادئ'), findsOneWidget);
    expect(find.text('ليلي فلكي'), findsOneWidget);

    // العودة للرئيسية والتمرير لأسفل نحو شبكة الخدمات الإسلامية
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();

    // 2. التقويم الهجري والمناسبات والمحوّل
    await tester.tap(find.text('التقويم'));
    await tester.pumpAndSettle();
    expect(find.text('التقويم الهجري والمناسبات'), findsOneWidget);
    await tester.tap(find.text('المناسبات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المحوّل'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 3. حاسبة الزكاة
    await tester.tap(find.text('الزكاة'));
    await tester.pumpAndSettle();
    expect(find.text('حاسبة الزكاة'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 4. صفحة طاعاتك
    await tester.tap(find.text('طاعاتك'));
    await tester.pumpAndSettle();
    expect(find.text('طاعاتك اليومية'), findsOneWidget);
    expect(find.text('إنجازك خلال آخر 7 أيام'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 5. خدمة المسافر
    await tester.tap(find.text('المسافر'));
    await tester.pumpAndSettle();
    expect(find.text('خدمة المسافر'), findsOneWidget);
    expect(find.text('عدد ركعات الصلاة للمسافر (القصر)'), findsOneWidget);
  });
}

