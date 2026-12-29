import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/app.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/library/data/library_repository.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/data/tafsir_manager_service.dart';
import 'package:islam/features/quran/domain/tafsir_book.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  group('9 Tafsirs & offline Tafsir Al-Saadi', () {
    test('defines all 9 Tafsirs (3 bundled offline + 6 downloadable)', () {
      expect(TafsirBook.values.length, 9);
      final bundled = TafsirBook.values.where((b) => b.isBundledOffline).toList();
      final downloadable = TafsirBook.downloadable;
      expect(bundled.length, 3);
      expect(downloadable.length, 6);
      for (final b in downloadable) {
        expect(b.remoteSlug, isNotNull);
        expect(b.remoteSlug!.isNotEmpty, isTrue);
      }
    });

    test('loads offline Tafsir Al-Saadi accurately including @ref ayahs', () async {
      final repo = QuranRepository();
      final fatihah1 = await repo.getSaadi(1, 1);
      final kursi = await repo.getSaadi(2, 255);
      final ikhlas1 = await repo.getSaadi(112, 1);
      final ikhlas4 = await repo.getSaadi(112, 4);

      expect(fatihah1.length, greaterThan(40));
      expect(kursi.length, greaterThan(80));
      expect(ikhlas1.length, greaterThan(40));
      expect(ikhlas4.length, greaterThan(40));
      expect(fatihah1.contains('\ufdfa'), isFalse);
    });

    test('cleanTafsirText strips page markers and Cairo tofu glyphs', () {
      final cleaned = TafsirManagerService.cleanTafsirText(
        '(p-٥٨) قال رسول الله \ufdfa: إنما الأعمال بالنيات',
      );
      expect(cleaned.startsWith('قال رسول الله'), isTrue);
      expect(cleaned.contains('\ufdfa'), isFalse);
      expect(cleaned.contains('صلى الله عليه وسلم'), isTrue);
    });
  });

  group('Offline Classical Library bundle & search', () {
    test('loads all 7 verified books with exact item counts and zero tofu glyphs', () async {
      final repo = LibraryRepository();
      final books = await repo.loadBooks();
      expect(books.length, 7);

      final byId = {for (final b in books) b.id: b};
      expect(byId['al_jazariyyah']!.itemCount, 109);
      expect(byId['tuhfat_al_atfal']!.itemCount, 61);
      expect(byId['nawawi_40']!.itemCount, 42);
      expect(byId['qudsi_40']!.itemCount, 40);
      expect(byId['al_bayquniyyah']!.itemCount, 34);
      expect(byId['usool_al_thalatha']!.itemCount, 5);
      expect(byId['qawaid_al_arba']!.itemCount, 5);

      for (final book in books) {
        for (final sec in book.sections) {
          for (final item in sec.items) {
            expect(item.searchableText.contains('\ufdfa'), isFalse);
          }
        }
      }
    });

    test('searches across Mutun and Hadiths without Arabic Tashkeel', () async {
      final repo = LibraryRepository();
      final books = await repo.loadBooks();

      final jazariHits = repo.search(books, 'مخارج الحروف');
      expect(jazariHits.any((h) => h.book.id == 'al_jazariyyah'), isTrue);

      final tuhfaHits = repo.search(books, 'يرملون');
      expect(tuhfaHits.any((h) => h.book.id == 'tuhfat_al_atfal'), isTrue);

      final nawawiHits = repo.search(books, 'انما الاعمال بالنيات');
      expect(nawawiHits.any((h) => h.book.id == 'nawawi_40'), isTrue);
    });
  });

  testWidgets('Library Hub, Reader, Unified Search, and Tafsir Manager render cleanly without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await AppSettings.defaults()
        .copyWith(onboardingCompleted: true, themeMode: ThemeMode.light)
        .save(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          liveClockProvider.overrideWith(
            (ref) => Stream.value(DateTime.utc(2026, 12, 28, 15, 0)),
          ),
        ],
        child: const IslamApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll to Quick Services Grid on HomeScreen
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -520),
    );
    await tester.pumpAndSettle();

    // 1. Open Tafsir Manager (9 Tafsirs)
    await tester.tap(find.text('التفاسير'));
    await tester.pumpAndSettle();
    expect(find.text('إدارة التفاسير (9 تفاسير معتمدة)'), findsOneWidget);
    expect(find.text('تيسير الكريم الرحمن (تفسير السعدي)'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 2. Open Library Hub & read Al-Jazariyyah
    await tester.tap(find.text('المكتبة'));
    await tester.pumpAndSettle();
    expect(find.text('المكتبة العلمية والمتون'), findsOneWidget);
    expect(find.text('كتاب التجويد الشامل المصوّر'), findsOneWidget);
    expect(find.text('المقدمة الجزرية'), findsOneWidget);
    expect(find.text('تحفة الأطفال والغلمان'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('الأربعون النووية'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الأربعون النووية'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('المقدمة الجزرية'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('المقدمة الجزرية'));
    await tester.pumpAndSettle();
    expect(find.text('المقدمة'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 3. Open Unified Fast Search and tap a quick suggestion
    await tester.ensureVisible(find.text('بحث سريع'));
    await tester.tap(find.text('بحث سريع'));
    await tester.pumpAndSettle();
    expect(find.text('البحث السريع الشامل'), findsOneWidget);

    await tester.tap(find.text('مخارج الحروف'));
    await tester.pumpAndSettle();
    expect(find.text('المكتبة العلمية والمتون والأحاديث'), findsOneWidget);
  });
}
