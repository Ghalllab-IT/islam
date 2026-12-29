import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/adhkar/data/adhkar_repository.dart';
import 'package:islam/features/adhkar/data/adhkar_storage_repository.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AdhkarRepository repo;
  late AdhkarBundle bundle;

  setUpAll(() async {
    repo = AdhkarRepository();
    bundle = await repo.loadBundle();
  });

  group('AdhkarRepository offline bundle integrity', () {
    test('loads all daily categories, 132 Hisn chapters in 13 groups, 10 Kunooz, Duas, and Tasbih presets', () {
      expect(bundle.daily.length, 5);
      for (final cat in bundle.daily) {
        expect(cat.items, isNotEmpty, reason: 'Category ${cat.id} must have items');
      }

      expect(bundle.hisnGroups.length, 13);
      expect(bundle.allHisnChapters.length, 132);
      for (final ch in bundle.allHisnChapters) {
        expect(ch.items, isNotEmpty, reason: 'Hisn chapter ${ch.id} must have items');
      }

      expect(bundle.kunooz.length, 10);
      for (final k in bundle.kunooz) {
        expect(k.items, isNotEmpty);
      }

      expect(bundle.quranicDuas.length, 26);
      expect(bundle.prophetsDuas.length, 13);
      expect(bundle.propheticDuas.length, 10);
      expect(bundle.tasbihPresets.length, 8);
    });

    test('Morning and Evening categories support concise mode with fewer essential items', () {
      final morning = bundle.findCategoryById('morning')!;
      final evening = bundle.findCategoryById('evening')!;

      expect(morning.supportsConciseMode, isTrue);
      expect(evening.supportsConciseMode, isTrue);

      final morningFull = morning.itemsForMode(concise: false);
      final morningConcise = morning.itemsForMode(concise: true);
      expect(morningConcise.length, greaterThan(0));
      expect(morningConcise.length, lessThan(morningFull.length));

      final eveningFull = evening.itemsForMode(concise: false);
      final eveningConcise = evening.itemsForMode(concise: true);
      expect(eveningConcise.length, greaterThan(0));
      expect(eveningConcise.length, lessThan(eveningFull.length));
    });

    test('formattedWithoutTashkeel strips all Arabic diacritics cleanly', () {
      final morning = bundle.findCategoryById('morning')!;
      final first = morning.items.first;
      final clean = first.formattedWithoutTashkeel(morning.title);

      expect(clean.contains('\u064E'), isFalse); // فتحة
      expect(clean.contains('\u064F'), isFalse); // ضمة
      expect(clean.contains('\u0650'), isFalse); // كسرة
      expect(clean.contains('\u0651'), isFalse); // شدة
      expect(clean.contains('\u0652'), isFalse); // سكون
      expect(clean, contains('[${morning.title}]'));
    });

    test('Arabic-normalized search finds Sayyid al-Istighfar and Hisn chapters without Tashkeel', () {
      final istighfarHits = repo.search(bundle, 'اللهم انت ربي');
      expect(istighfarHits, isNotEmpty);

      final travelHits = repo.search(bundle, 'السفر');
      expect(travelHits, isNotEmpty);

      expect(repo.search(bundle, 'ا'), isEmpty); // أقل من حرفين
    });

    test('uses authentic Sahih Bukhari 6369 / Nasai 5503 wording for Al-Hamm wal-Hazan dhikr', () {
      final morning = bundle.findCategoryById('morning')!;
      final evening = bundle.findCategoryById('evening')!;

      for (final cat in [morning, evening]) {
        final weakMatches = cat.items.where(
          (item) => item.text.contains('قهر الرجال') || item.text.contains('قَهْرِ الرِّجَالِ'),
        );
        expect(weakMatches, isEmpty, reason: '${cat.id} must not contain weak wording');

        final authenticMatches = cat.items.where(
          (item) =>
              item.text.contains('وَضَلَعِ الدَّيْنِ') &&
              item.text.contains('وَغَلَبَةِ الرِّجَالِ'),
        );
        expect(authenticMatches, isNotEmpty, reason: '${cat.id} must include authentic Sahih wording');
        expect(authenticMatches.first.evidence, contains('٥٥٠٣'));
      }
    });
  });

  group('AdhkarStorageRepository persistence', () {
    test('persists preferences, daily progress, custom Adhkar, personal Duas, and reminders', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = AdhkarStorageRepository(prefs);

      // 1. Preferences
      final customPrefs = AdhkarPreferences.defaults().copyWith(
        viewMode: AdhkarViewMode.verticalList,
        conciseMode: true,
        showEvidence: false,
        fontSize: 24.0,
        hapticEnabled: false,
        dailyGoalCategories: 4,
      );
      await storage.savePreferences(customPrefs);
      final loadedPrefs = storage.loadPreferences();
      expect(loadedPrefs.viewMode, AdhkarViewMode.verticalList);
      expect(loadedPrefs.conciseMode, isTrue);
      expect(loadedPrefs.showEvidence, isFalse);
      expect(loadedPrefs.fontSize, 24.0);
      expect(loadedPrefs.hapticEnabled, isFalse);
      expect(loadedPrefs.dailyGoalCategories, 4);

      // 2. Daily progress resets on a new day
      final day1 = DateTime(2026, 12, 28, 10, 0);
      final day2 = DateTime(2026, 12, 29, 8, 0);
      await storage.saveDailyProgress(
        const DailyAdhkarProgress(
          dateKey: '2026-12-28',
          completedCategoryIds: {'morning', 'evening'},
          tapsToday: 42,
        ),
      );
      final loadedDay1 = storage.loadDailyProgress(day1);
      expect(loadedDay1.completedCount, 2);
      expect(loadedDay1.tapsToday, 42);
      final loadedDay2 = storage.loadDailyProgress(day2);
      expect(loadedDay2.completedCount, 0);
      expect(loadedDay2.tapsToday, 0);

      // 3. Custom Adhkar by category
      await storage.saveCustomAdhkarByCategory({
        'morning': const [
          DhikrItem(
            id: 'custom_1',
            text: 'اللهم بارك لنا في يومنا',
            repeatCount: 3,
            evidence: 'ذكر مخصّص',
            isCustom: true,
          ),
        ],
      });
      final loadedCustom = storage.loadCustomAdhkarByCategory();
      expect(loadedCustom['morning']?.length, 1);
      expect(loadedCustom['morning']?.first.repeatCount, 3);

      // 4. Personal Duas
      await storage.savePersonalDuas(const [
        DhikrItem(
          id: 'my_dua_1',
          text: 'اللهم ارزقني علماً نافعاً',
          repeatCount: 1,
          evidence: 'دعاء خاص',
          isCustom: true,
        ),
      ]);
      final loadedDuas = storage.loadPersonalDuas();
      expect(loadedDuas.length, 1);
      expect(loadedDuas.first.text, 'اللهم ارزقني علماً نافعاً');

      // 5. Reminders config
      final rem = AdhkarReminderConfig.defaults().copyWith(
        morningEnabled: true,
        morningAutoAfterFajr: false,
        morningHour: 5,
        morningMinute: 45,
        sleepEnabled: true,
      );
      await storage.saveReminderConfig(rem);
      final loadedRem = storage.loadReminderConfig();
      expect(loadedRem.morningEnabled, isTrue);
      expect(loadedRem.morningAutoAfterFajr, isFalse);
      expect(loadedRem.morningHour, 5);
      expect(loadedRem.morningMinute, 45);
      expect(loadedRem.sleepEnabled, isTrue);
    });
  });
}
