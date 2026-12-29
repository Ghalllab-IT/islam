import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:path_provider/path_provider.dart';

/// خدمة تحميل الكتب الدينية الإضافية حسب الطلب وحفظها محلياً مضغوطة بـ GZip للعمل 100% بدون إنترنت
class LibraryDownloadService {
  LibraryDownloadService();

  final Map<String, LibraryBook> _loadedCache = {};

  Future<Directory?> _booksDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/library_books');
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _fileFor(String bookId) async {
    final dir = await _booksDir();
    if (dir == null) return null;
    return File('${dir.path}/$bookId.json.gz');
  }

  Future<Set<String>> getDownloadedBookIds() async {
    final ids = <String>{};
    for (final meta in DownloadableLibraryBook.catalog) {
      final f = await _fileFor(meta.id);
      if (f != null && f.existsSync() && f.lengthSync() > 100) {
        ids.add(meta.id);
      }
    }
    return ids;
  }

  Future<int?> getDownloadedSizeBytes(String bookId) async {
    final f = await _fileFor(bookId);
    if (f == null || !f.existsSync()) return null;
    return f.lengthSync();
  }

  Future<void> deleteDownloadedBook(String bookId) async {
    _loadedCache.remove(bookId);
    final f = await _fileFor(bookId);
    if (f != null && f.existsSync()) {
      await f.delete();
    }
  }

  Future<LibraryBook?> loadDownloadedBook(String bookId) async {
    final cached = _loadedCache[bookId];
    if (cached != null) return cached;

    final f = await _fileFor(bookId);
    if (f == null || !f.existsSync()) return null;
    try {
      final compressed = await f.readAsBytes();
      final raw = const GZipDecoder().decodeBytes(compressed);
      final decoded = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
      final book = LibraryBook.fromJson(decoded, isDownloadedExtra: true);
      _loadedCache[bookId] = book;
      return book;
    } catch (_) {
      return null;
    }
  }

  /// تحميل الكتاب من المصدر الموثّق، تحويله لصيغة المكتبة الموحّدة، وضغطه محلياً بـ GZip
  Future<LibraryBook> downloadBook({
    required DownloadableLibraryBook meta,
    required void Function(double progress) onProgress,
  }) async {
    final outFile = await _fileFor(meta.id);
    if (outFile == null) {
      throw StateError('التخزين المحلي غير متاح على هذه المنصة.');
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      onProgress(0.05);
      final req = await client.getUrl(Uri.parse(meta.remoteUrl));
      req.headers.set('User-Agent', 'IslamApp/1.3');
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }

      final totalBytes = res.contentLength;
      final builder = BytesBuilder(copy: false);
      int received = 0;
      await for (final chunk in res) {
        builder.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress((0.05 + 0.75 * (received / totalBytes)).clamp(0.05, 0.80));
        } else {
          onProgress((0.15 + (received / (4 * 1024 * 1024)) * 0.6).clamp(0.15, 0.78));
        }
      }

      onProgress(0.84);
      final decoded = jsonDecode(utf8.decode(builder.takeBytes()))
          as Map<String, dynamic>;

      final book = parseAhmedBasetHadithJson(meta, decoded);
      onProgress(0.92);

      final encodedBytes = utf8.encode(jsonEncode(book.toJson()));
      final gzipped = const GZipEncoder().encode(encodedBytes);
      await outFile.writeAsBytes(gzipped, flush: true);

      _loadedCache[meta.id] = book;
      onProgress(1.0);
      return book;
    } finally {
      client.close(force: true);
    }
  }

  /// محلّل موحّد لصيغة كتب الحديث العربية (رياض الصالحين، بلوغ المرام، البخاري، مسلم، السنن...)
  @visibleForTesting
  static LibraryBook parseAhmedBasetHadithJson(
    DownloadableLibraryBook meta,
    Map<String, dynamic> decoded,
  ) {
    final chapterNames = <int, String>{};
    final rawChapters = decoded['chapters'] as List<dynamic>? ?? const [];
    for (final ch in rawChapters) {
      if (ch is Map<String, dynamic>) {
        final id = (ch['id'] as num?)?.toInt();
        final ar = (ch['arabic'] as String? ?? '').trim();
        if (id != null && ar.isNotEmpty) {
          chapterNames[id] = ar;
        }
      }
    }

    final grouped = <int, List<LibraryItem>>{};
    final chapterOrder = <int>[];
    final rawHadiths = decoded['hadiths'] as List<dynamic>? ?? const [];

    int seq = 0;
    for (final h in rawHadiths) {
      if (h is! Map<String, dynamic>) continue;
      final arabic = (h['arabic'] as String? ?? '')
          .replaceAll('\u200f', '')
          .trim();
      if (arabic.isEmpty) continue;

      seq++;
      final number = (h['idInBook'] as num?)?.toInt() ?? seq;
      final chapterId = (h['chapterId'] as num?)?.toInt() ?? 0;

      if (!grouped.containsKey(chapterId)) {
        grouped[chapterId] = <LibraryItem>[];
        chapterOrder.add(chapterId);
      }
      grouped[chapterId]!.add(
        LibraryItem(
          number: number,
          title: 'حديث رقم $number',
          text: arabic,
        ),
      );
    }

    final sections = <LibrarySection>[];
    for (final cid in chapterOrder) {
      final items = grouped[cid]!;
      final secTitle = chapterNames[cid] ??
          (cid == 0 ? 'مقدمة وأحاديث عامة' : 'الباب $cid');
      sections.add(
        LibrarySection(
          title: secTitle,
          items: List.unmodifiable(items),
        ),
      );
    }

    return LibraryBook(
      id: meta.id,
      title: meta.title,
      subtitle: meta.subtitle,
      author: meta.author,
      category: meta.category,
      type: LibraryBookType.hadith,
      itemCount: seq,
      sections: List.unmodifiable(sections),
      isDownloadedExtra: true,
    );
  }
}
