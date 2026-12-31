import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/mushaf_reader_screen.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_paper_page_view.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranDataset dataset;

  setUpAll(() async {
    dataset = await QuranRepository().loadQuran();
  });

  group('Madinah 15-line Mushaf data integrity (KFGQPC Hafs V22)', () {
    test('loads exact 604 page layouts (8 lines on p1-2, 15 lines on p3-604)', () {
      expect(dataset.pageLayouts.length, 604);
      for (int p = 1; p <= 604; p++) {
        final layout = dataset.layoutForPage(p);
        expect(layout, isNotNull, reason: 'Missing layout for page $p');
        final expectedLines = p <= 2 ? 8 : 15;
        expect(
          layout!.lines.length,
          expectedLines,
          reason: 'Page $p should have exactly $expectedLines lines',
        );
      }
    });

    test('fixes KFGQPC Hafs V22 glyphs on Page 19 (Al-Baqarah 120-126)', () {
      final p19 = dataset.layoutForPage(19)!;
      expect(p19.juzNumber, 1);
      expect(p19.rubElHizb, 8);
      expect(p19.primarySurahNumber, 2);
      expect(p19.lines.length, 15);

      final allText = p19.lines
          .expand((l) => l.runs)
          .map((r) => r.text)
          .join(' ');

      // التحقق من استخدام حرف الياء المتصل الصحيح (ـۧ) في إبراهيم بدلاً من الحرف المنفصل القديم
      expect(allText, contains('إِبۡرَٰهِـۧمَ'));
      expect(allText, contains('إِبۡرَٰهِـۧمُ'));
      expect(allText, contains('إِلَىٰٓ'));
      expect(allText, contains('ٱلظَّٰلِمِينَ'));
      expect(allText, isNot(contains('إِبۡرَٰهِۦم')));

      // التحقق من التطابق في نص الآيات المفهرسة أيضاً (لوضع الخط المكبّر والبحث)
      final ayah125 = dataset.ayahByKey(2, 125)!;
      expect(ayah125.uthmaniText, contains('إِبۡرَٰهِـۧمَ'));
      expect(ayah125.uthmaniText, contains('إِلَىٰٓ'));
    });

    test('verifies cross-page Surah header (p76/p77), At-Tawbah (p187), and Page 604', () {
      final p76 = dataset.layoutForPage(76)!;
      expect(p76.lines.last.type, MushafLineType.surahHeader);
      expect(p76.lines.last.surahNumber, 4);

      final p77 = dataset.layoutForPage(77)!;
      expect(p77.lines.first.type, MushafLineType.basmalah);
      expect(p77.lines.first.surahNumber, 4);

      final p187 = dataset.layoutForPage(187)!;
      expect(p187.lines.first.type, MushafLineType.surahHeader);
      expect(p187.lines.first.surahNumber, 9);
      expect(
        p187.lines.any((l) => l.type == MushafLineType.basmalah),
        isFalse,
      );

      final p604 = dataset.layoutForPage(604)!;
      final headerSurahs = p604.lines
          .where((l) => l.type == MushafLineType.surahHeader)
          .map((l) => l.surahNumber)
          .toList();
      expect(headerSurahs, [112, 113, 114]);
      expect(
        p604.lines.where((l) => l.type == MushafLineType.basmalah).length,
        3,
      );
    });

    test('formats Madinah Juz, Hizb, and Quarter header accurately', () {
      expect(
        formatMadinahJuzHizb(1, 8, useArabicDigits: true),
        'الجزء الأول، ثلاثة أرباع الحزب ٢',
      );
      expect(
        formatMadinahJuzHizb(1, 1, useArabicDigits: true),
        'الجزء الأول، الحزب ١',
      );
      expect(
        formatMadinahJuzHizb(1, 2, useArabicDigits: true),
        'الجزء الأول، ربع الحزب ١',
      );
      expect(
        formatMadinahJuzHizb(1, 3, useArabicDigits: true),
        'الجزء الأول، نصف الحزب ١',
      );
      expect(
        formatMadinahJuzHizb(30, 240, useArabicDigits: true),
        'الجزء الثلاثون، ثلاثة أرباع الحزب ٦٠',
      );
    });
  });

  group('MushafReaderScreen 15-line Paper & Large-Font UI', () {
    Future<Widget> buildReaderApp({
      required int initialPage,
      required SharedPreferences prefs,
    }) async {
      return ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          quranDatasetProvider.overrideWith((ref) async => dataset),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MushafReaderScreen(
              key: ValueKey(initialPage),
              initialPage: initialPage,
            ),
          ),
        ),
      );
    }

    testWidgets('renders Page 19 in 15-line Paper mode and toggles to Large-Font mode without overflow', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        await buildReaderApp(initialPage: 19, prefs: prefs),
      );
      await tester.pumpAndSettle();

      // 1. الافتراضي: وضع المصحف الورقي (15 سطراً) مع ترويسة الجزء والحزب بالأرقام العربية
      expect(find.byType(MadinahPaperPageView), findsOneWidget);
      expect(find.text('الجزء الأول، ثلاثة أرباع الحزب ٢'), findsOneWidget);
      expect(find.text('١٩'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. لمسة واحدة على الشاشة تُظهر القائمة السفلية الذكية (القراء + التمرير + التجويد)
      await tester.tap(find.byType(MadinahPaperPageView));
      await tester.pumpAndSettle();
      expect(find.text('تمرير تلقائي'), findsOneWidget);
      expect(find.text('تجويد مكبّر'), findsOneWidget);
      expect(find.text('التسميع الصوتي'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. التبديل إلى وضع «تجويد مكبّر» من القائمة السفلية
      await tester.ensureVisible(find.text('تجويد مكبّر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تجويد مكبّر'));
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsNothing);
      expect(tester.takeException(), isNull);

      // 4. التبديل عبر شاشة الإعدادات إلى «النصّي المرن» ثم العودة إلى «المدينة ١٤٠٥هـ»
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('النصّي المرن'));
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsNothing);

      await tester.tap(find.text('المدينة ١٤٠٥هـ'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders Page 1, Page 604, and Landscape Page 19 cleanly without overflow', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. الصفحة الأولى (الفاتحة - 8 أسطر بإطار زخرفي)
      await tester.pumpWidget(
        await buildReaderApp(initialPage: 1, prefs: prefs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsOneWidget);
      expect(find.text('١'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. الصفحة 604 (3 سور في صفحة واحدة — الإخلاص والفلق والناس)
      await tester.pumpWidget(
        await buildReaderApp(initialPage: 604, prefs: prefs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsOneWidget);
      expect(find.text('٦٠٤'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. الوضع الأفقي على صفحة 19
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpWidget(
        await buildReaderApp(initialPage: 19, prefs: prefs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MadinahPaperPageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
