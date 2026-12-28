import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:islam/features/quran/domain/tafsir_book.dart';
import 'package:path_provider/path_provider.dart';

class TafsirFetchResult {
  const TafsirFetchResult({
    required this.text,
    required this.fromOffline,
    this.isNetworkError = false,
  });

  final String text;
  final bool fromOffline;
  final bool isNetworkError;
}

/// خدمة تحميل وحفظ التفاسير الموسوعية محلياً (114 سورة مضغوطة GZip للعمل بدون إنترنت للأبد)
class TafsirManagerService {
  TafsirManagerService();

  static const String _cdnBase =
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir';

  final Map<String, List<List<String>>> _downloadedMatrixCache = {};
  final Map<String, Map<int, String>> _onlineSurahPreviewCache = {};

  static String cleanTafsirText(String raw) {
    return raw
        .replaceAll('\ufdfa', 'صلى الله عليه وسلم')
        .replaceAll('\ufdfd', 'بسم الله الرحمن الرحيم')
        .replaceAll(RegExp(r'\(p-[٠-٩0-9]+\)\s*'), '')
        .replaceAll(RegExp(r'^صفحة\s+[٠-٩0-9]+\s*'), '')
        .trim();
  }

  Future<Directory?> _tafsirDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/tafsirs');
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _fileFor(TafsirBook book) async {
    if (book.isBundledOffline || book.remoteSlug == null) return null;
    final dir = await _tafsirDir();
    if (dir == null) return null;
    return File('${dir.path}/${book.id}.json.gz');
  }

  Future<Set<String>> getDownloadedIds() async {
    final ids = <String>{};
    for (final book in TafsirBook.values) {
      if (book.isBundledOffline) {
        ids.add(book.id);
        continue;
      }
      final file = await _fileFor(book);
      if (file != null && file.existsSync() && file.lengthSync() > 100) {
        ids.add(book.id);
      }
    }
    return ids;
  }

  Future<int?> getDownloadedSizeBytes(TafsirBook book) async {
    final file = await _fileFor(book);
    if (file == null || !file.existsSync()) return null;
    return file.lengthSync();
  }

  Future<void> deleteDownloaded(TafsirBook book) async {
    _downloadedMatrixCache.remove(book.id);
    final file = await _fileFor(book);
    if (file != null && file.existsSync()) {
      await file.delete();
    }
  }

  /// تحميل كامل التفسير (114 سورة) وحفظه مضغوطاً محلياً للعمل بدون إنترنت
  Future<void> downloadFullTafsir({
    required TafsirBook book,
    required List<int> surahAyahCounts,
    required void Function(double progress) onProgress,
  }) async {
    final slug = book.remoteSlug;
    final outFile = await _fileFor(book);
    if (slug == null || outFile == null) return;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final surahMaps = List<Map<int, String>>.filled(114, const {});
      var completed = 0;

      // تحميل على دفعات متوازية (6 سور في الدفعة) لسرعة واستقرار ممتازين
      const batchSize = 6;
      for (int start = 1; start <= 114; start += batchSize) {
        final end = (start + batchSize - 1).clamp(1, 114);
        final futures = <Future<void>>[];
        for (int s = start; s <= end; s++) {
          final surahNum = s;
          futures.add(() async {
            final map = await _fetchSurahMap(client, slug, surahNum);
            surahMaps[surahNum - 1] = map;
            completed++;
            onProgress((completed / 114.0).clamp(0.0, 0.96));
          }());
        }
        await Future.wait(futures);
      }

      // بناء مصفوفة مضغوطة بنفس صيغة التفاسير المحلية مع إلغاء التكرار بـ @ref:
      final matrix = <List<String>>[];
      for (int sIdx = 0; sIdx < 114; sIdx++) {
        final ayahCount = sIdx < surahAyahCounts.length
            ? surahAyahCounts[sIdx]
            : 286;
        final byNum = surahMaps[sIdx];
        final seen = <String, int>{};
        final row = <String>[];
        for (int a = 1; a <= ayahCount; a++) {
          final txt = byNum[a] ?? '';
          if (txt.isNotEmpty && seen.containsKey(txt)) {
            row.add('@ref:${seen[txt]}');
          } else {
            if (txt.isNotEmpty) seen[txt] = a;
            row.add(txt);
          }
        }
        matrix.add(row);
      }

      final jsonBytes = utf8.encode(jsonEncode(matrix));
      final gzBytes = GZipEncoder().encode(jsonBytes);
      final tmp = File('${outFile.path}.tmp');
      await tmp.writeAsBytes(gzBytes, flush: true);
      await tmp.rename(outFile.path);
      _downloadedMatrixCache[book.id] = matrix;
      onProgress(1.0);
    } finally {
      client.close(force: true);
    }
  }

  /// جلب نص تفسير لآية من نسخة محمّلة محلياً، أو عبر معاينة سريعة للسورة عند توفر الإنترنت
  Future<TafsirFetchResult> fetchDownloadedOrOnline({
    required TafsirBook book,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    // 1. محاولة القراءة من النسخة المحلية المحمّلة أولاً (فوري بدون إنترنت)
    final cached = _downloadedMatrixCache[book.id];
    if (cached != null) {
      return TafsirFetchResult(
        text: _lookup(cached, surahNumber, ayahNumber),
        fromOffline: true,
      );
    }

    final file = await _fileFor(book);
    if (file != null && file.existsSync() && file.lengthSync() > 100) {
      try {
        final bytes = await file.readAsBytes();
        final decoded = jsonDecode(
          utf8.decode(const GZipDecoder().decodeBytes(bytes)),
        ) as List<dynamic>;
        final matrix = decoded
            .map(
              (row) => (row as List<dynamic>)
                  .map((e) => e as String)
                  .toList(growable: false),
            )
            .toList(growable: false);
        _downloadedMatrixCache[book.id] = matrix;
        return TafsirFetchResult(
          text: _lookup(matrix, surahNumber, ayahNumber),
          fromOffline: true,
        );
      } catch (_) {
        // ملف تالف: نواصل للمعاينة عبر الإنترنت
      }
    }

    // 2. معاينة فورية عبر الإنترنت لهذه السورة إذا لم يُحمّل التفسير كاملاً بعد
    final slug = book.remoteSlug;
    if (slug == null) {
      return const TafsirFetchResult(text: '', fromOffline: true);
    }

    final cacheKey = '${book.id}:$surahNumber';
    final existing = _onlineSurahPreviewCache[cacheKey];
    if (existing != null) {
      return TafsirFetchResult(
        text: existing[ayahNumber] ?? '',
        fromOffline: false,
      );
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final surahMap = await _fetchSurahMap(client, slug, surahNumber);
      _onlineSurahPreviewCache[cacheKey] = surahMap;
      return TafsirFetchResult(
        text: surahMap[ayahNumber] ?? '',
        fromOffline: false,
      );
    } catch (_) {
      return const TafsirFetchResult(
        text: '',
        fromOffline: false,
        isNetworkError: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<int, String>> _fetchSurahMap(
    HttpClient client,
    String slug,
    int surahNumber,
  ) async {
    final uri = Uri.parse('$_cdnBase/$slug/$surahNumber.json');
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, 'IslamApp/1.0');
    final response = await request.close().timeout(const Duration(seconds: 18));
    if (response.statusCode == 404) {
      // بعض التفاسير مثل «أضواء البيان» لا تغطي كل السور بالكامل
      return const {};
    }
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    final body = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    final rawList = decoded is Map<String, dynamic>
        ? (decoded['ayahs'] as List<dynamic>? ?? const [])
        : (decoded as List<dynamic>);

    final result = <int, String>{};
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final num? ayahNum = item['ayah'] as num?;
      final text = cleanTafsirText(item['text'] as String? ?? '');
      if (ayahNum != null && ayahNum.toInt() > 0 && text.isNotEmpty) {
        result[ayahNum.toInt()] = text;
      }
    }
    return result;
  }

  String _lookup(List<List<String>> matrix, int surahNumber, int ayahNumber) {
    final sIdx = surahNumber - 1;
    final aIdx = ayahNumber - 1;
    if (sIdx < 0 || sIdx >= matrix.length) return '';
    final row = matrix[sIdx];
    if (aIdx < 0 || aIdx >= row.length) return '';
    final raw = row[aIdx];
    if (raw.startsWith('@ref:')) {
      final refAyah = int.tryParse(raw.substring(5));
      if (refAyah != null && refAyah >= 1 && refAyah <= row.length) {
        return row[refAyah - 1];
      }
    }
    return raw;
  }
}
