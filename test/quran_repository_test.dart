import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepository repo;
  late QuranDataset dataset;

  setUpAll(() async {
    repo = QuranRepository();
    dataset = await repo.loadQuran();
  });

  group('QuranRepository integrity & offline Tafsirs', () {
    test('contains all 114 surahs, 6236 ayahs, 604 pages, and 30 juz', () {
      expect(dataset.surahs.length, 114);
      final totalAyahs =
          dataset.surahs.fold<int>(0, (sum, s) => sum + s.ayahCount);
      expect(totalAyahs, 6236);
      expect(dataset.juzList.length, 30);

      for (int p = 1; p <= 604; p++) {
        expect(
          dataset.ayahsOnPage(p),
          isNotEmpty,
          reason: 'Page $p must have at least one ayah',
        );
      }
    });

    test('verifies Al-Fatihah, Al-Baqarah, At-Tawbah, and Al-Ikhlas details', () {
      final fatiha = dataset.surahByNumber(1);
      expect(fatiha.ayahCount, 7);
      expect(fatiha.showsOpeningBismillah, isFalse);
      expect(fatiha.ayahs.first.cleanText, contains('بسم الله الرحمن الرحيم'));

      final baqarah = dataset.surahByNumber(2);
      expect(baqarah.ayahCount, 286);
      expect(baqarah.showsOpeningBismillah, isTrue);
      // تم فصل البسملة عن أول آية في البقرة حتى لا تتكرر
      expect(baqarah.ayahs.first.cleanText, 'الم');

      final tawbah = dataset.surahByNumber(9);
      expect(tawbah.showsOpeningBismillah, isFalse);

      final ikhlas = dataset.surahByNumber(112);
      expect(ikhlas.ayahCount, 4);
      expect(ikhlas.ayahs.first.cleanText, contains('قل هو الله'));
    });

    test('supports copy with Tashkeel vs clean copy without Tashkeel', () {
      final ikhlas = dataset.surahByNumber(112);
      final ayah1 = ikhlas.ayahs.first;
      final withTashkeel = ayah1.formattedWithTashkeel(ikhlas.nameAr);
      final withoutTashkeel = ayah1.formattedWithoutTashkeel(ikhlas.nameAr);

      expect(withTashkeel, contains('﴿'));
      expect(withTashkeel, contains(ayah1.uthmaniText));
      expect(withoutTashkeel, contains('قل هو الله'));
      expect(withoutTashkeel.contains('\u064E'), isFalse); // لا يوجد فتحة
    });

    test('searches across all 6236 ayahs without Tashkeel instantly', () {
      final hits = repo.search(dataset, 'الله لا اله الا هو الحي القيوم');
      expect(hits, isNotEmpty);
      expect(
        hits.any((h) => h.surah.number == 2 && h.ayah.ayahNumber == 255),
        isTrue,
      );
    });

    test('loads offline concise Ibn Kathir and Al-Muyassar tafsirs', () async {
      final ikKursi = await repo.getIbnKathir(2, 255);
      final muyKursi = await repo.getMuyassar(2, 255);

      expect(ikKursi.length, greaterThan(40));
      expect(muyKursi.length, greaterThan(40));

      final ikIkhlas = await repo.getIbnKathir(112, 1);
      final muyIkhlas = await repo.getMuyassar(112, 1);
      expect(ikIkhlas.isNotEmpty, isTrue);
      expect(muyIkhlas.isNotEmpty, isTrue);
    });
  });
}
