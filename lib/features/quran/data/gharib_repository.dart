import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';

/// مستودع معجم «السراج في بيان غريب القرآن» المدمج 100% بدون إنترنت
class GharibRepository {
  static GharibDataset? _cache;

  Future<GharibDataset> loadGharib() async {
    if (_cache != null) return _cache!;
    final data = await rootBundle.load('assets/data/quran_gharib_siraj.json.gz');
    final decodedBytes = gzip.decode(data.buffer.asUint8List());
    final root = jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
    final rawEntries = root['entries'] as Map<String, dynamic>? ?? const {};

    final map = <String, List<GharibEntry>>{};
    rawEntries.forEach((ayahKey, rawList) {
      if (rawList is! List) return;
      final list = <GharibEntry>[];
      for (final pair in rawList) {
        if (pair is List && pair.length >= 2) {
          final w = (pair[0] as String? ?? '').trim();
          final m = (pair[1] as String? ?? '').trim();
          if (w.isNotEmpty && m.isNotEmpty) {
            list.add(GharibEntry(word: w, meaning: m));
          }
        }
      }
      if (list.isNotEmpty) {
        map[ayahKey] = List.unmodifiable(list);
      }
    });

    _cache = GharibDataset(
      sourceName:
          root['source'] as String? ?? 'السراج في بيان غريب القرآن',
      authorName:
          root['author'] as String? ?? 'د. محمد بن عبد العزيز الخضيري',
      entriesByAyahKey: Map.unmodifiable(map),
    );
    return _cache!;
  }
}
