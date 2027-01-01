import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/admin/presentation/admin_panel_screen.dart';
import 'package:islam/features/quran/data/gharib_repository.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v1.5.0 Gharib al-Quran (Al-Siraj)', () {
    test('loads offline Al-Siraj bundle and matches Surah 3 Ayah 7 words', () async {
      final gharib = await GharibRepository().loadGharib();
      final quran = await QuranRepository().loadQuran();

      expect(gharib.entriesByAyahKey.length, greaterThan(3500));
      final entries37 = gharib.forAyah(3, 7);
      expect(entries37, isNotEmpty);

      final mutashabihat = entries37.firstWhere(
        (e) => e.word.contains('مُتَشَابِهَات'),
      );
      expect(
        mutashabihat.meaning,
        contains('خَفِيَّاتٌ'),
      );

      final ayah37 = quran.ayahByKey(3, 7)!;
      final matches = GharibMatcher.findMatches(ayah37.uthmaniText, entries37);
      expect(
        matches.any((m) => m.entry.word == mutashabihat.word),
        isTrue,
      );
      // Multi-word phrase match (أم الكتاب)
      expect(
        matches.any((m) => m.entry.word.contains('الْكِتَابِ')),
        isTrue,
      );

      // Word-list matcher used by Tajweed views
      final words = ayah37.uthmaniText.split(RegExp(r'\s+'));
      final byWordIdx = GharibMatcher.matchWordList(words, entries37);
      expect(byWordIdx.values.any((e) => e.word == mutashabihat.word), isTrue);
    });
  });

  group('v1.5.0 Verse-level Audio Scope', () {
    test('toggles scope and guards full-surah reciters in single-ayah mode', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(quranAudioProvider.notifier);
      expect(
        container.read(quranAudioProvider).playbackScope,
        QuranPlaybackScope.continuous,
      );

      notifier.togglePlaybackScope();
      expect(
        container.read(quranAudioProvider).playbackScope,
        QuranPlaybackScope.singleAyah,
      );

      // Select a full-surah reciter and request single ayah
      final fullSurahReciter = QuranReciter.catalog.firstWhere(
        (r) => r.mode == ReciterAudioMode.fullSurah,
      );
      await notifier.selectReciter(fullSurahReciter);
      final quran = await QuranRepository().loadQuran();
      await notifier.playSingleAyah(
        dataset: quran,
        surahNumber: 2,
        ayahNumber: 23,
      );

      final audioState = container.read(quranAudioProvider);
      expect(audioState.needsAyahByAyahReciter, isTrue);
      expect(audioState.pendingSingleSurah, 2);
      expect(audioState.pendingSingleAyah, 23);
      expect(audioState.errorMessage, isNotNull);
    });
  });

  group('v1.5.0 Dynamic Adhkar KB Merge & Admin Gating', () {
    test('merges dynamic Adhkar into existing daily category and dynamic section', () {
      const base = AdhkarBundle(
        daily: [
          DhikrCategory(
            id: 'morning',
            title: 'أذكار الصباح',
            iconKey: 'wb_sunny',
            items: [
              DhikrItem(
                id: 'm1',
                text: 'ذكر صباح أصلي',
                repeatCount: 1,
                evidence: 'دليل أصلي',
              ),
            ],
          ),
        ],
        hisnGroups: [],
        kunooz: [],
        quranicDuas: [],
        prophetsDuas: [],
        propheticDuas: [],
        tasbihPresets: [],
      );

      final merged = DynamicContentNotifier.mergeIntoBundle(base, const [
        DynamicDhikrItem(
          id: 'd1',
          categoryId: 'morning',
          text: 'ذكر صباحي مضاف سحابياً',
          count: 3,
          virtue: 'فضل عظيم',
        ),
        DynamicDhikrItem(
          id: 'd2',
          categoryId: 'dynamic',
          text: 'ذكر متجدد خاص',
          count: 1,
        ),
      ]);

      expect(merged.daily.length, 2);
      expect(merged.daily.first.items.length, 2);
      expect(merged.daily.first.items.last.text, 'ذكر صباحي مضاف سحابياً');
      expect(merged.daily.last.id, 'dynamic');
      expect(merged.daily.last.title, 'أذكار متجدّدة');
      expect(merged.daily.last.items.single.text, 'ذكر متجدد خاص');
    });

    testWidgets('AdminPanelScreen blocks non-admin users cleanly', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: AdminPanelScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('المسؤول الموثّق فقط'), findsOneWidget);
    });

    test('QuranReaderSettings defaults showGharibWords to true', () {
      final defaults = QuranReaderSettings.defaults();
      expect(defaults.showGharibWords, isTrue);
      expect(defaults.fontSize, 22.0);
      expect(defaults.mushafEdition, MushafEdition.flexibleText);
      expect(defaults.readingMode, MushafReadingMode.continuousSurah);
      expect(defaults.themePreset, MushafThemePreset.sepia);
    });
  });

  group('v1.5.1 Announcement Sync & Notification Reliability', () {
    test(
      'first sync with empty announcements initializes seen key so first added announcement fires notification',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        // Sync #1 on fresh install when server has 0 announcements
        final firstPass = await DynamicContentNotifier.collectUnseenAnnouncements(
          prefs,
          const [],
        );
        expect(firstPass, isEmpty);
        expect(prefs.containsKey(DynamicContentNotifier.kSeenAnnCsvKey), isTrue);

        // Sync #2 after admin publishes their first announcement
        const ann1 = AdminAnnouncement(
          id: 'ann_001',
          type: 'general',
          title: 'تجريبي',
          body: 'رسالة ترحيبية للمستخدمين',
        );
        final secondPass =
            await DynamicContentNotifier.collectUnseenAnnouncements(
          prefs,
          const [ann1],
        );
        expect(secondPass.length, 1);
        expect(secondPass.first.id, 'ann_001');

        // Sync #3 with same announcement must not duplicate
        final thirdPass =
            await DynamicContentNotifier.collectUnseenAnnouncements(
          prefs,
          const [ann1],
        );
        expect(thirdPass, isEmpty);
      },
    );

    test('visibleHomeAnnouncement hides dismissed banners cleanly', () {
      const a1 = AdminAnnouncement(
        id: 'ann_1',
        type: 'update',
        title: 'تحديث 1.5.1',
        body: 'تحسينات مهمة',
      );
      const a2 = AdminAnnouncement(
        id: 'ann_2',
        type: 'general',
        title: 'إشعار عام',
        body: 'السلام عليكم',
      );
      const state = DynamicContentState(
        announcements: [a1, a2],
        dismissedBannerIds: {'ann_1'},
      );
      expect(state.visibleHomeAnnouncement?.id, 'ann_2');
    });
  });
}
