import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/services/app_update_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_theme.dart';
import 'package:islam/features/home/presentation/widgets/app_update_banner.dart';
import 'package:islam/features/home/presentation/widgets/islamic_service_icons.dart';
import 'package:islam/features/home/presentation/widgets/quick_services_grid.dart';
import 'package:islam/features/library/data/library_download_service.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/domain/hifz_matcher.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:islam/features/quran/domain/tajweed_parser.dart';
import 'package:islam/features/quran/presentation/hifz_recitation_screen.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/tajweed/data/tajweed_book_data.dart';
import 'package:islam/features/tajweed/presentation/tajweed_book_screen.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepository quranRepo;
  late QuranDataset dataset;

  setUpAll(() async {
    quranRepo = QuranRepository();
    dataset = await quranRepo.loadQuran();
  });

  group('v1.3 Tajweed offline bundle, parser & Tajweed Book', () {
    test('loads full 114 surahs / 6236 ayahs of offline Tajweed markup cleanly', () async {
      final matrix = await quranRepo.loadTajweedMatrix();
      expect(matrix.length, 114);
      final totalAyahs = matrix.fold<int>(0, (sum, s) => sum + s.length);
      expect(totalAyahs, 6236);

      // التحقق من دعم الوسوم المتداخلة (مثل البقرة 2:190) وتنظيف خطأ السجدة 32:3
      final baqarah190 = TajweedParser.parse(matrix[1][189]);
      expect(baqarah190, isNotEmpty);
      expect(baqarah190.any((s) => s.category != null), isTrue);

      final sajdah3 = matrix[31][2];
      expect(sajdah3.contains('فْتَرَ>ٮٰ'), isFalse);
      final parsedSajdah3 = TajweedParser.parse(sajdah3);
      expect(parsedSajdah3.map((e) => e.text).join(), isNot(contains('<')));

      // التحقق من خلو جميع الآيات الـ 6236 من رموز Tanzil التي تظهر كدوائر منقطة في خط مجمع الملك فهد
      for (final surah in matrix) {
        for (final ayah in surah) {
          expect(ayah.contains('\u0672'), isFalse);
          expect(ayah.contains('\u066E'), isFalse);
          expect(ayah.contains('\u200C'), isFalse);
        }
      }

      // التحقق من استبعاد رمز الحزب المنفصل ۞ في parseWords لضمان تطابق 1:1 مع الأسطر الـ 15
      final baqarah124Words = TajweedParser.parseWords(matrix[1][123]);
      expect(baqarah124Words.first.map((s) => s.text).join().trim(), isNot('۞'));

      // التحقق من التخزين المؤقت في TajweedParser لضمان سلاسة 120Hz أثناء التمرير مع التجويد
      expect(
        identical(
          TajweedParser.parse(matrix[1][189]),
          TajweedParser.parse(matrix[1][189]),
        ),
        isTrue,
      );
      expect(
        identical(
          TajweedParser.parseWords(matrix[1][123]),
          TajweedParser.parseWords(matrix[1][123]),
        ),
        isTrue,
      );
    });

    test('TajweedBookData covers 8 chapters and uses Cairo/KFGQPC-safe diacritics', () {
      expect(TajweedBookData.chapters.length, 8);
      final makharijChapter = TajweedBookData.chapters.firstWhere(
        (c) => c.id == 'makharij',
      );
      final totalRows = makharijChapter.lessons
          .expand((l) => l.tables)
          .fold<int>(0, (sum, t) => sum + t.rows.length);
      expect(totalRows, greaterThanOrEqualTo(15));

      // منع علامة U+06E1 / U+065E / U+0657 التي تقطع الحروف العربية عند التبديل لخط بديل
      for (final ch in TajweedBookData.chapters) {
        for (final ls in ch.lessons) {
          for (final p in ls.paragraphs) {
            expect(p.contains('\u06E1'), isFalse);
            expect(p.contains('\u065E'), isFalse);
            expect(p.contains('\u0657'), isFalse);
          }
          for (final ex in ls.examples) {
            final full = '${ex.before}${ex.highlighted}${ex.after}';
            expect(full.contains('\u06E1'), isFalse);
            expect(full.contains('\u065E'), isFalse);
          }
        }
      }
    });
  });

  group('v1.3 21 Quran Reciters & Library Downloads', () {
    test('includes 21 reciters with Islam Sobhi (109) and Al-Luhaidan (114)', () {
      expect(QuranReciter.catalog.length, 21);

      final sobhi = QuranReciter.byId('islam_sobhi');
      expect(sobhi.mode, ReciterAudioMode.fullSurah);
      expect(sobhi.availableSurahCount, 109);
      expect(sobhi.supportsSurah(1), isTrue);
      expect(sobhi.supportsSurah(37), isFalse);
      expect(sobhi.remoteUrlFor(18, 1), endsWith('/018.mp3'));

      final luhaidan = QuranReciter.byId('muhammad_luhaidan');
      expect(luhaidan.mode, ReciterAudioMode.fullSurah);
      expect(luhaidan.availableSurahCount, 114);
      expect(luhaidan.supportsSurah(37), isTrue);

      final husary = QuranReciter.byId('husary');
      expect(husary.mode, ReciterAudioMode.ayahByAyah);
      expect(husary.remoteUrlFor(2, 255), endsWith('/002255.mp3'));
    });

    test('DownloadableLibraryBook catalog has 10 books and parser builds valid LibraryBook', () {
      expect(DownloadableLibraryBook.catalog.length, 10);

      final sampleMap = <String, dynamic>{
        'chapters': [
          {'id': 1, 'arabic': 'كتاب الإخلاص'},
          {'id': 2, 'arabic': 'كتاب التوبة'},
        ],
        'hadiths': [
          {
            'idInBook': 1,
            'chapterId': 1,
            'arabic': 'إنما الأعمال بالنيات وإنما لكل امرئ ما نوى.',
          },
          {
            'idInBook': 2,
            'chapterId': 2,
            'arabic': 'والله إني لأستغفر الله وأتوب إليه في اليوم أكثر من سبعين مرة.',
          },
        ],
      };

      final parsed = LibraryDownloadService.parseAhmedBasetHadithJson(
        DownloadableLibraryBook.catalog.first,
        sampleMap,
      );
      expect(parsed.sections.length, 2);
      expect(parsed.itemCount, 2);
      expect(parsed.sections.first.title, 'كتاب الإخلاص');
    });
  });

  group('v1.3 In-App Auto-Updater logic', () {
    test('normalizes Flutter split-ABI version codes accurately', () {
      expect(AppUpdateService.normalizeBaseVersionCode(2011), 11);
      expect(AppUpdateService.normalizeBaseVersionCode(1011), 11);
      expect(AppUpdateService.normalizeBaseVersionCode(11), 11);
      expect(AppUpdateService.normalizeBaseVersionCode(2012), 12);

      expect(
        AppUpdateService.isNewerVersion(
          installedBaseCode: AppUpdateService.normalizeBaseVersionCode(2011),
          latestBaseCode: 12,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          installedBaseCode: AppUpdateService.normalizeBaseVersionCode(2012),
          latestBaseCode: 12,
        ),
        isFalse,
      );
    });

    test('selects matching APK URL based on device ABIs', () {
      final info = AppUpdateInfo.fromJson({
        'version': '1.4.0',
        'baseVersionCode': 13,
        'arm64Url': 'https://islam-app.cloud.run/downloads/islam-android-arm64.apk',
        'armv7Url': 'https://islam-app.cloud.run/downloads/islam-android-armv7.apk',
        'universalUrl': 'https://islam-app.cloud.run/downloads/islam-android-universal.apk',
        'arm64SizeMb': 31.2,
        'armv7SizeMb': 29.5,
      });

      expect(
        AppUpdateService.pickDownloadForAbis(info, const ['arm64-v8a', 'armeabi-v7a']).url,
        info.arm64Url,
      );
      expect(
        AppUpdateService.pickDownloadForAbis(info, const ['armeabi-v7a']).url,
        info.armv7Url,
      );
      expect(
        AppUpdateService.pickDownloadForAbis(info, const ['x86_64']).url,
        info.universalUrl,
      );
    });
  });

  group('v1.3 Voice Hifz Recitation matcher & UI', () {
    test('normalizes Uthmani orthography and marks mistakes/skips in red', () {
      expect(HifzWordMatcher.normalizeWord('ٱلصَّلَوٰةَ'), 'الصلاه');
      expect(HifzWordMatcher.normalizeWord('مَٰلِكِ'), 'مالك');
      expect(HifzWordMatcher.normalizeWord('ٱلۡعَٰلَمِينَ'), 'العالمين');

      final fatihahAyahs = dataset.surahByNumber(1).ayahs.take(3).toList();
      final targets = HifzWordMatcher.buildTargets(fatihahAyahs);
      expect(targets.length, greaterThanOrEqualTo(10));

      // 1. تلاوة صحيحة للبسملة: بسم الله الرحمن الرحيم
      final step1 = HifzWordMatcher.applySpokenTokens(
        currentWords: targets,
        currentCursor: 0,
        newSpokenTokens: HifzWordMatcher.tokenizeSpoken('بسم الله الرحمن الرحيم'),
      );
      expect(step1.cursor, 4);
      expect(step1.hadNewMistake, isFalse);
      expect(step1.words[0].status, HifzWordStatus.correct);
      expect(step1.words[3].status, HifzWordStatus.correct);

      // 2. خطأ في الكلمة الخامسة (الحمد) -> تُلوّن بالأحمر (mistake)
      final step2 = HifzWordMatcher.applySpokenTokens(
        currentWords: step1.words,
        currentCursor: step1.cursor,
        newSpokenTokens: HifzWordMatcher.tokenizeSpoken('سبحان'),
      );
      expect(step2.hadNewMistake, isTrue);
      expect(step2.words[4].status, HifzWordStatus.mistake);

      // 3. تجاوز كلمة (لله) وقراءة (رب العالمين) -> «لله» تُلوّن بالأحمر وتُكمل «رب العالمين» صحيحة
      final step3 = HifzWordMatcher.applySpokenTokens(
        currentWords: step2.words,
        currentCursor: 5,
        newSpokenTokens: HifzWordMatcher.tokenizeSpoken('رب العالمين'),
      );
      expect(step3.words[5].status, HifzWordStatus.mistake); // «لِلَّهِ» المتجاوَزة
      expect(step3.words[6].status, HifzWordStatus.correct); // «رَبِّ»
      expect(step3.words[7].status, HifzWordStatus.correct); // «الْعَالَمِينَ»

      final report = HifzWordMatcher.buildReport(step3.words);
      expect(report.correctWords, 6);
      expect(report.mistakeWords, 2);
      expect(report.ayahsNeedingReview, contains(2));
    });

    testWidgets('renders TajweedBookScreen, Voice Hifz UI, AppUpdateBanner, and 20 Islamic service icons cleanly', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Widget wrap(Widget child) => ProviderScope(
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
              theme: AppTheme.lightTheme,
              home: child,
            ),
          );

      // 1. شاشة كتاب التجويد الشامل
      await tester.pumpWidget(wrap(const TajweedBookScreen()));
      await tester.pumpAndSettle();
      expect(find.text('كتاب التجويد الشامل'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. شاشة التسميع الصوتي لطلاب التحفيظ (بطاقة التفعيل الاختياري ثم الشاشة النشطة)
      await tester.pumpWidget(wrap(const HifzRecitationScreen(initialSurah: 1)));
      await tester.pumpAndSettle();
      expect(find.text('التسميع الصوتي لطلاب التحفيظ'), findsOneWidget);
      await tester.tap(find.text('تفعيل الميزة وبدء التسميع الآن'));
      await tester.pumpAndSettle();
      expect(find.text('تغيير المقطع'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. شبكة الخدمات الـ 20 بالأيقونات المخصصة + شريط التحديث التلقائي
      final mockUpdate = AppUpdateState(
        installedVersion: '1.2.0',
        installedBaseCode: 11,
        latestInfo: AppUpdateInfo.fromJson({
          'version': '1.3.0',
          'baseVersionCode': 12,
          'arm64Url': 'https://islam-app.cloud.run/downloads/islam-android-arm64.apk',
          'armv7Url': 'https://islam-app.cloud.run/downloads/islam-android-armv7.apk',
          'universalUrl': 'https://islam-app.cloud.run/downloads/islam-android-arm64.apk',
          'changelogAr': ['مصحف التجويد الملوّن'],
        }),
      );
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  AppUpdateBanner(previewOverrideState: mockUpdate),
                  QuickServicesGrid(onServiceTap: (_) {}),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('تحديث جديد لتطبيق إسلام (1.3.0)'), findsOneWidget);
      expect(find.byType(IslamicServiceBadge), findsNWidgets(20));
      expect(tester.takeException(), isNull);
    });
  });
}
