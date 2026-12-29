import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/domain/quran_models.dart';

/// مستودع المصحف الشريف والتفسيرَين (ابن كثير المختصر + الميسّر) 100% بدون إنترنت
class QuranRepository {
  QuranRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  QuranDataset? _quranCache;
  List<List<String>>? _muyassarCache;
  List<List<String>>? _ibnKathirCache;
  List<List<String>>? _saadiCache;

  Future<QuranDataset> loadQuran() async {
    if (_quranCache != null) return _quranCache!;

    final loaded = await Future.wait<dynamic>([
      _loadGzippedJson('assets/data/quran_uthmani.json.gz'),
      _loadGzippedJson('assets/data/quran_mushaf_lines.json.gz'),
    ]);
    final data = loaded[0] as List<dynamic>;
    final rawPages = loaded[1] as List<dynamic>;

    final surahs = <QuranSurah>[];
    final ayahsByPage = <int, List<QuranAyah>>{};
    final firstJuzAyah = <int, ({QuranSurah surah, QuranAyah ayah})>{};

    for (final item in data) {
      final map = item as Map<String, dynamic>;
      final surahNum = (map['n'] as num).toInt();
      final nameAr = map['ar'] as String;
      final nameEn = map['en'] as String;
      final isMeccan = (map['t'] as num).toInt() == 1;
      final rawAyahs = map['a'] as List<dynamic>;

      final ayahs = <QuranAyah>[];
      for (final row in rawAyahs) {
        final arr = row as List<dynamic>;
        final ayah = QuranAyah(
          surahNumber: surahNum,
          ayahNumber: (arr[0] as num).toInt(),
          uthmaniText: arr[1] as String,
          cleanText: arr[2] as String,
          page: (arr[3] as num).toInt(),
          juz: (arr[4] as num).toInt(),
          hizbQuarter: (arr[5] as num).toInt(),
          hasSajdah: (arr[6] as num).toInt() == 1,
        );
        ayahs.add(ayah);
        ayahsByPage.putIfAbsent(ayah.page, () => <QuranAyah>[]).add(ayah);
      }

      final surah = QuranSurah(
        number: surahNum,
        nameAr: nameAr,
        nameEn: nameEn,
        isMeccan: isMeccan,
        ayahs: List.unmodifiable(ayahs),
      );
      surahs.add(surah);

      for (final ayah in ayahs) {
        firstJuzAyah.putIfAbsent(
          ayah.juz,
          () => (surah: surah, ayah: ayah),
        );
      }
    }

    final juzList = <JuzMeta>[];
    for (int j = 1; j <= QuranDataset.totalJuz; j++) {
      final first = firstJuzAyah[j];
      if (first != null) {
        final rawSnippet = first.ayah.uthmaniText;
        final snippet = rawSnippet.length > 52
            ? '${rawSnippet.substring(0, 52)}…'
            : rawSnippet;
        juzList.add(
          JuzMeta(
            juzNumber: j,
            startSurah: first.surah.number,
            startAyah: first.ayah.ayahNumber,
            startPage: first.ayah.page,
            surahNameAr: first.surah.nameAr,
            snippet: snippet,
          ),
        );
      }
    }

    final pageLayouts = <int, MushafPageLayout>{};
    for (final rawPage in rawPages) {
      final map = rawPage as Map<String, dynamic>;
      final pageNum = (map['p'] as num).toInt();
      final juzNum = (map['j'] as num).toInt();
      final rubNum = (map['r'] as num).toInt();
      final primarySurah = (map['s'] as num).toInt();
      final rawLines = map['l'] as List<dynamic>;

      final lines = <MushafPageLine>[];
      for (final rawLine in rawLines) {
        final entry = rawLine as List<dynamic>;
        final tag = entry[0] as String;
        if (tag == 'H') {
          lines.add(
            MushafPageLine(
              type: MushafLineType.surahHeader,
              surahNumber: (entry[1] as num).toInt(),
            ),
          );
        } else if (tag == 'B') {
          lines.add(
            MushafPageLine(
              type: MushafLineType.basmalah,
              surahNumber: (entry[1] as num).toInt(),
            ),
          );
        } else {
          final rawRuns = entry[1] as List<dynamic>;
          final runs = <MushafLineRun>[
            for (final r in rawRuns)
              MushafLineRun(
                surahNumber: ((r as List<dynamic>)[0] as num).toInt(),
                ayahNumber: (r[1] as num).toInt(),
                text: r[2] as String,
                isEndMarker: (r[3] as num).toInt() == 1,
              ),
          ];
          lines.add(
            MushafPageLine(
              type: MushafLineType.text,
              runs: List<MushafLineRun>.unmodifiable(runs),
            ),
          );
        }
      }

      pageLayouts[pageNum] = MushafPageLayout(
        pageNumber: pageNum,
        juzNumber: juzNum,
        rubElHizb: rubNum,
        primarySurahNumber: primarySurah,
        lines: List<MushafPageLine>.unmodifiable(lines),
      );
    }

    _quranCache = QuranDataset(
      surahs: List<QuranSurah>.unmodifiable(surahs),
      ayahsByPage: Map<int, List<QuranAyah>>.unmodifiable({
        for (final e in ayahsByPage.entries)
          e.key: List<QuranAyah>.unmodifiable(e.value),
      }),
      juzList: List<JuzMeta>.unmodifiable(juzList),
      pageLayouts: Map<int, MushafPageLayout>.unmodifiable(pageLayouts),
    );
    return _quranCache!;
  }

  /// البحث الفوري في كامل آيات القرآن الكريم وأسماء السور (بدون الحاجة للتشكيل)
  List<QuranSearchHit> search(
    QuranDataset dataset,
    String query, {
    int maxResults = 80,
  }) {
    final normalized = CitiesRepository.normalizeArabic(
      query.trim().toLowerCase(),
    );
    if (normalized.length < 2) return const [];

    final hits = <QuranSearchHit>[];
    for (final surah in dataset.surahs) {
      for (final ayah in surah.ayahs) {
        final cleanNorm = CitiesRepository.normalizeArabic(
          ayah.cleanText.toLowerCase(),
        );
        if (cleanNorm.contains(normalized)) {
          hits.add(QuranSearchHit(surah: surah, ayah: ayah));
          if (hits.length >= maxResults) return hits;
        }
      }
    }
    return hits;
  }

  /// جلب مختصر تفسير ابن كثير للآية (تحميل كسول محلي بدون إنترنت)
  Future<String> getIbnKathir(int surahNumber, int ayahNumber) async {
    _ibnKathirCache ??= await _loadTafsirMatrix(
      'assets/data/tafsir_ibn_kathir.json.gz',
    );
    return _lookupTafsir(_ibnKathirCache!, surahNumber, ayahNumber);
  }

  /// جلب التفسير الميسّر للآية (تحميل كسول محلي بدون إنترنت)
  Future<String> getMuyassar(int surahNumber, int ayahNumber) async {
    _muyassarCache ??= await _loadTafsirMatrix(
      'assets/data/tafsir_muyassar.json.gz',
    );
    return _lookupTafsir(_muyassarCache!, surahNumber, ayahNumber);
  }

  /// جلب تفسير السعدي للآية (تيسير الكريم الرحمن — 100% محلي بدون إنترنت)
  Future<String> getSaadi(int surahNumber, int ayahNumber) async {
    _saadiCache ??= await _loadTafsirMatrix(
      'assets/data/tafsir_saadi.json.gz',
    );
    return _lookupTafsir(_saadiCache!, surahNumber, ayahNumber);
  }

  List<List<String>>? _tajweedCache;

  /// تحميل مصفوفة أحكام التجويد الملوّنة الكاملة (6236 آية) محلياً بدون إنترنت
  Future<List<List<String>>> loadTajweedMatrix() async {
    _tajweedCache ??= await _loadTafsirMatrix(
      'assets/data/quran_tajweed.json.gz',
    );
    return _tajweedCache!;
  }

  String? lookupTajweedSync(int surahNumber, int ayahNumber) {
    final matrix = _tajweedCache;
    if (matrix == null) return null;
    final sIdx = surahNumber - 1;
    final aIdx = ayahNumber - 1;
    if (sIdx < 0 || sIdx >= matrix.length) return null;
    final row = matrix[sIdx];
    if (aIdx < 0 || aIdx >= row.length) return null;
    return row[aIdx];
  }

  Future<List<List<String>>> _loadTafsirMatrix(String assetPath) async {
    final decoded = await _loadGzippedJson(assetPath) as List<dynamic>;
    return decoded
        .map(
          (surahList) => (surahList as List<dynamic>)
              .map((e) => e as String)
              .toList(growable: false),
        )
        .toList(growable: false);
  }

  String _lookupTafsir(
    List<List<String>> matrix,
    int surahNumber,
    int ayahNumber,
  ) {
    final sIdx = surahNumber - 1;
    final aIdx = ayahNumber - 1;
    if (sIdx < 0 || sIdx >= matrix.length) return '';
    final surahEntries = matrix[sIdx];
    if (aIdx < 0 || aIdx >= surahEntries.length) return '';
    final raw = surahEntries[aIdx];
    if (raw.startsWith('@ref:')) {
      final refAyah = int.tryParse(raw.substring(5));
      if (refAyah != null && refAyah >= 1 && refAyah <= surahEntries.length) {
        return surahEntries[refAyah - 1];
      }
    }
    return raw;
  }

  Future<dynamic> _loadGzippedJson(String assetPath) async {
    final byteData = await _bundle.load(assetPath);
    final compressed = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final decompressed = const GZipDecoder().decodeBytes(compressed);
    final jsonStr = utf8.decode(decompressed);
    return jsonDecode(jsonStr);
  }
}
