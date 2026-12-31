import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/home/presentation/widgets/home_quran_resume_card.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/l10n/app_localizations.dart';

void main() {
  group('Cairo Arabic text shaping & surah name cleanup', () {
    test('cleanSurahNameForUi handles tricky Uthmani surah names accurately', () {
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ ٱلْفَاتِحَةِ'),
        'سورة الفاتحة',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ آلِ عِمۡرَانَ'),
        'سورة آل عمران',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ المَائـِدَةِ'),
        'سورة المائدة',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ سَبَإٍ'),
        'سورة سبأ',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ النَّجۡمِ'),
        'سورة النجم',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ الرَّحۡمَٰن'),
        'سورة الرحمن',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ النَّبَإِ'),
        'سورة النبأ',
      );
      expect(
        ArabicFormatters.cleanSurahNameForUi('سُورَةُ الأَعۡلَىٰ'),
        'سورة الأعلى',
      );
    });

    test('all 114 bundled surah names clean with zero Cairo-breaking marks', () {
      final bytes = File('assets/data/quran_uthmani.json.gz').readAsBytesSync();
      final decoded = jsonDecode(
        utf8.decode(const GZipDecoder().decodeBytes(bytes)),
      ) as List<dynamic>;

      expect(decoded.length, 114);
      final forbidden = RegExp(r'[\u0640\u064B-\u065F\u0670\u0671\u06D6-\u06ED]');
      for (final raw in decoded) {
        final name = (raw as Map<String, dynamic>)['ar'] as String;
        final cleaned = ArabicFormatters.cleanSurahNameForUi(name);
        expect(cleaned, isNotEmpty);
        expect(
          forbidden.hasMatch(cleaned),
          isFalse,
          reason: 'Surah "$name" cleaned to "$cleaned" still has unsupported marks',
        );
      }
    });

    test('sanitizeForCairoFont removes every U+06E1 from Tafsir Al-Saadi', () {
      final bytes = File('assets/data/tafsir_saadi.json.gz').readAsBytesSync();
      final decoded = jsonDecode(
        utf8.decode(const GZipDecoder().decodeBytes(bytes)),
      ) as List<dynamic>;

      var sanitizedCount = 0;
      for (final surahList in decoded) {
        for (final entry in (surahList as List<dynamic>)) {
          final raw = entry as String;
          if (raw.contains('\u06E1')) {
            sanitizedCount++;
            final safe = ArabicFormatters.sanitizeForCairoFont(raw);
            expect(safe.contains('\u06E1'), isFalse);
            expect(safe.contains('\u0652'), isTrue);
          }
        }
      }
      expect(sanitizedCount, greaterThan(1000));
    });

    test('legacy cached LastReadPosition and QuranBookmark expose clean uiSurahNameAr', () {
      final legacyRead = LastReadPosition.fromJson({
        'surahNumber': 53,
        'ayahNumber': 1,
        'page': 526,
        'surahNameAr': 'سُورَةُ النَّجۡمِ',
        'updatedAtIso': '2026-12-31T00:00:00Z',
      });
      expect(legacyRead.uiSurahNameAr, 'سورة النجم');

      final legacyBm = QuranBookmark.fromJson({
        'surahNumber': 55,
        'ayahNumber': 1,
        'page': 531,
        'surahNameAr': 'سُورَةُ الرَّحۡمَٰن',
        'snippet': 'ٱلرَّحۡمَٰنُ',
        'createdAtIso': '2026-12-31T00:00:00Z',
      });
      expect(legacyBm.uiSurahNameAr, 'سورة الرحمن');
    });

    testWidgets('HomeQuranResumeCard displays clean Cairo surah name for legacy cache', (tester) async {
      const legacyRead = LastReadPosition(
        surahNumber: 53,
        ayahNumber: 1,
        page: 526,
        surahNameAr: 'سُورَةُ النَّجۡمِ',
        updatedAtIso: '2026-12-31T00:00:00Z',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: HomeQuranResumeCard(
              lastRead: legacyRead,
              khatmah: null,
              useArabicDigits: false,
              onResumeTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('سورة النجم'), findsOneWidget);
      expect(find.textContaining('النَّجۡمِ'), findsNothing);
    });
  });
}
