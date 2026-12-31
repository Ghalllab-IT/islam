import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/quran/data/quran_storage_repository.dart';
import 'package:islam/features/quran/domain/madinah_1405_models.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Madinah 1405H Polygon Index & Dual-Format Parser', () {
    late MadinahPolygonIndex index;

    setUpAll(() {
      final file = File('assets/data/madinah_1405_polygons.json.gz');
      expect(file.existsSync(), isTrue);
      // التحقق من بقاء حجم الفهرس خفيفاً داخل حزمة الـ APK (< 250 كيلوبايت)
      expect(file.lengthSync(), lessThan(250 * 1024));
      index = MadinahPolygonIndex.fromGzippedBytes(file.readAsBytesSync());
    });

    test('contains all 604 pages and exact 6,236 ayahs with valid subpaths', () {
      expect(index.pages.length, 604);
      int totalAyahs = 0;
      for (int p = 1; p <= 604; p++) {
        final polys = index.polygonsOnPage(p);
        expect(polys, isNotEmpty, reason: 'Page $p must not be empty');
        for (final poly in polys) {
          expect(poly.subpaths, isNotEmpty);
          for (final sub in poly.subpaths) {
            expect(sub.length, greaterThanOrEqualTo(3));
          }
          totalAyahs++;
        }
      }
      expect(totalAyahs, 6236);
    });

    test('hit-tests Al-Fatihah page 1 (cropped opening spread) accurately', () {
      final ayah5 = index.polygonForAyah(1, 1, 5);
      expect(ayah5, isNotNull);
      expect(ayah5!.subpaths.length, 1);

      // مركز مضلّع الآية 5 من الفاتحة يجب أن يعيد 1:5
      final pts = ayah5.subpaths.first;
      final cx = pts.map((p) => p.dx).reduce((a, b) => a + b) / pts.length;
      final cy = pts.map((p) => p.dy).reduce((a, b) => a + b) / pts.length;

      final hit = index.hitTest(1, Offset(cx, cy));
      expect(hit, isNotNull);
      expect(hit!.key, '1:5');
    });

    test('hit-tests multi-line ayah 2:7 on page 3 across BOTH separate lines', () {
      final ayah7 = index.polygonForAyah(3, 2, 7);
      expect(ayah7, isNotNull);
      expect(ayah7!.subpaths.length, 2);

      for (final sub in ayah7.subpaths) {
        final cx = sub.map((p) => p.dx).reduce((a, b) => a + b) / sub.length;
        final cy = sub.map((p) => p.dy).reduce((a, b) => a + b) / sub.length;
        final hit = index.hitTest(3, Offset(cx, cy));
        expect(hit, isNotNull);
        expect(hit!.key, '2:7');
      }
    });

    test('parseRawPolygonString parses both bare point list and SVG M/L/Z subpaths without welding', () {
      final bare = MadinahPolygonIndex.parseRawPolygonString(
        '244.24,157.50 244.24,191.50 97.50,191.50 97.50,157.50',
      );
      expect(bare.length, 1);
      expect(bare.first.length, 4);

      final multi = MadinahPolygonIndex.parseRawPolygonString(
        'M 0.76 58.0 L 240.97 58.0 L 240.97 91.0 L 0.76 91.0 Z '
        'M 82.76 91.0 L 345.0 91.0 L 345.0 123.5 L 82.76 123.5 Z',
      );
      expect(multi.length, 2);
      expect(multi[0].length, 4);
      expect(multi[1].length, 4);
    });
  });

  group('MushafEdition persistence & defaults', () {
    test('defaults to flexibleText continuous sepia 22pt and persists edition choice', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = QuranStorageRepository(prefs);

      final initial = repo.loadReaderSettings();
      expect(initial.mushafEdition, MushafEdition.flexibleText);
      expect(initial.readingMode, MushafReadingMode.continuousSurah);
      expect(initial.themePreset, MushafThemePreset.sepia);
      expect(initial.fontSize, 22.0);
      expect(initial.isAuthenticMadinahActive, isFalse);

      await repo.saveReaderSettings(
        initial.copyWith(mushafEdition: MushafEdition.madinah1405),
      );
      final madinah = repo.loadReaderSettings();
      expect(madinah.mushafEdition, MushafEdition.madinah1405);
      expect(madinah.isAuthenticMadinahActive, isTrue);

      await repo.saveReaderSettings(
        initial.copyWith(mushafEdition: MushafEdition.tajweedColored),
      );
      final reloaded = repo.loadReaderSettings();
      expect(reloaded.mushafEdition, MushafEdition.tajweedColored);
      expect(reloaded.isAuthenticMadinahActive, isFalse);
    });
  });
}
