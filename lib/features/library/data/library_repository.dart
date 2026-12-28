import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';

/// مستودع المكتبة العلمية والمتون (الجزرية، تحفة الأطفال، النووية، القدسية، البيقونية، الأصول الثلاثة، القواعد الأربع) 100% محلياً
class LibraryRepository {
  LibraryRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  List<LibraryBook>? _cache;

  Future<List<LibraryBook>> loadBooks() async {
    if (_cache != null) return _cache!;
    final byteData = await _bundle.load('assets/data/library_bundle.json.gz');
    final compressed = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final decompressed = const GZipDecoder().decodeBytes(compressed);
    final decoded = jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;
    final rawBooks = decoded['books'] as List<dynamic>? ?? const [];
    _cache = List.unmodifiable(
      rawBooks.map((e) => LibraryBook.fromJson(e as Map<String, dynamic>)),
    );
    return _cache!;
  }

  Future<LibraryBook?> getBookById(String id) async {
    final books = await loadBooks();
    for (final book in books) {
      if (book.id == id) return book;
    }
    return null;
  }

  /// بحث فوري بدون تشكيل عبر جميع المتون والأحاديث والفصول
  List<LibrarySearchHit> search(
    List<LibraryBook> books,
    String query, {
    int maxResults = 60,
  }) {
    final norm = CitiesRepository.normalizeArabic(query.trim().toLowerCase());
    if (norm.length < 2) return const [];

    final hits = <LibrarySearchHit>[];
    for (final book in books) {
      final bookMatch = CitiesRepository.normalizeArabic(
        '${book.title} ${book.author} ${book.subtitle}'.toLowerCase(),
      ).contains(norm);

      for (final section in book.sections) {
        final secNorm = CitiesRepository.normalizeArabic(
          section.title.toLowerCase(),
        );
        for (final item in section.items) {
          final itemNorm = CitiesRepository.normalizeArabic(
            item.searchableText.toLowerCase(),
          );
          if (itemNorm.contains(norm) ||
              secNorm.contains(norm) ||
              (bookMatch && item.number == 1)) {
            hits.add(
              LibrarySearchHit(
                book: book,
                sectionTitle: section.title,
                item: item,
              ),
            );
            if (hits.length >= maxResults) return hits;
          }
        }
      }
    }
    return hits;
  }
}
