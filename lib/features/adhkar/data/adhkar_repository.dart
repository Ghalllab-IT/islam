import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';

/// مستودع الأذكار وحصن المسلم وكنوز الذكر والأدعية 100% محلي بدون إنترنت
class AdhkarRepository {
  AdhkarRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  AdhkarBundle? _cache;

  Future<AdhkarBundle> loadBundle() async {
    if (_cache != null) return _cache!;

    final byteData = await _bundle.load('assets/data/adhkar_bundle.json.gz');
    final compressed = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final decompressed = const GZipDecoder().decodeBytes(compressed);
    final raw = jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;

    final daily = (raw['daily'] as List<dynamic>).map((e) {
      final m = e as Map<String, dynamic>;
      final items = (m['items'] as List<dynamic>)
          .map((i) => DhikrItem.fromBundleJson(i as Map<String, dynamic>))
          .toList(growable: false);
      final id = m['id'] as String;
      return DhikrCategory(
        id: id,
        title: m['title'] as String,
        iconKey: m['icon'] as String? ?? 'wb_sunny',
        items: List<DhikrItem>.unmodifiable(items),
        supportsConciseMode: items.any((i) => !i.isEssential),
      );
    }).toList(growable: false);

    final hisnGroups = (raw['hisnGroups'] as List<dynamic>).map((e) {
      final g = e as Map<String, dynamic>;
      final chapters = (g['chapters'] as List<dynamic>).map((c) {
        final cm = c as Map<String, dynamic>;
        final items = (cm['items'] as List<dynamic>)
            .map((i) => DhikrItem.fromBundleJson(i as Map<String, dynamic>))
            .toList(growable: false);
        return DhikrCategory(
          id: cm['id'] as String,
          title: cm['title'] as String,
          iconKey: g['icon'] as String? ?? 'shield',
          items: List<DhikrItem>.unmodifiable(items),
        );
      }).toList(growable: false);
      return HisnThemeGroup(
        id: g['id'] as String,
        title: g['title'] as String,
        iconKey: g['icon'] as String? ?? 'shield',
        chapters: List<DhikrCategory>.unmodifiable(chapters),
      );
    }).toList(growable: false);

    final kunooz = (raw['kunooz'] as List<dynamic>).map((e) {
      final m = e as Map<String, dynamic>;
      final items = (m['items'] as List<dynamic>)
          .map((i) => DhikrItem.fromBundleJson(i as Map<String, dynamic>))
          .toList(growable: false);
      return DhikrCategory(
        id: m['id'] as String,
        title: m['title'] as String,
        subtitle: m['subtitle'] as String? ?? '',
        iconKey: m['icon'] as String? ?? 'star',
        items: List<DhikrItem>.unmodifiable(items),
      );
    }).toList(growable: false);

    final duasMap = raw['duas'] as Map<String, dynamic>;
    List<DhikrItem> parseDuas(String key) =>
        (duasMap[key] as List<dynamic>? ?? const [])
            .map((i) => DhikrItem.fromBundleJson(i as Map<String, dynamic>))
            .toList(growable: false);

    final tasbihPresets = (raw['tasbih'] as List<dynamic>).map((e) {
      final m = e as Map<String, dynamic>;
      return (
        id: m['id'] as String,
        text: m['t'] as String,
        target: ((m['target'] as num?) ?? 33).toInt(),
        virtue: m['e'] as String? ?? '',
      );
    }).toList(growable: false);

    _cache = AdhkarBundle(
      daily: List<DhikrCategory>.unmodifiable(daily),
      hisnGroups: List<HisnThemeGroup>.unmodifiable(hisnGroups),
      kunooz: List<DhikrCategory>.unmodifiable(kunooz),
      quranicDuas: List<DhikrItem>.unmodifiable(parseDuas('quranic')),
      prophetsDuas: List<DhikrItem>.unmodifiable(parseDuas('prophets')),
      propheticDuas: List<DhikrItem>.unmodifiable(parseDuas('prophetic')),
      tasbihPresets: List.unmodifiable(tasbihPresets),
    );
    return _cache!;
  }

  /// بحث عربي فوري في جميع الأذكار وأبواب حصن المسلم وكنوز الذكر بدون تشكيل
  List<AdhkarSearchHit> search(
    AdhkarBundle bundle,
    String query, {
    int maxResults = 60,
  }) {
    final normQ = CitiesRepository.normalizeArabic(query.trim().toLowerCase());
    if (normQ.length < 2) return const [];

    final hits = <AdhkarSearchHit>[];
    final allCategories = [
      ...bundle.daily,
      ...bundle.kunooz,
      ...bundle.allHisnChapters,
    ];

    for (final cat in allCategories) {
      final catMatch =
          CitiesRepository.normalizeArabic(cat.title.toLowerCase())
              .contains(normQ);
      for (final item in cat.items) {
        final textMatch = CitiesRepository.normalizeArabic(
          item.textWithoutTashkeel.toLowerCase(),
        ).contains(normQ);
        if (catMatch || textMatch) {
          hits.add(AdhkarSearchHit(category: cat, item: item));
          if (hits.length >= maxResults) return hits;
          if (catMatch && !textMatch) break; // يكفي نتيجة واحدة من الباب المطابق بالعنوان
        }
      }
    }
    return hits;
  }

  /// تطبيق تصحيحات النصوص والأسانيد السحابية (بالكيلوبايت) على حزمة الأذكار دون إعادة تحميل التطبيق
  static AdhkarBundle applyRemotePatches(
    AdhkarBundle base,
    Map<String, RemoteAdhkarPatch> patches,
  ) {
    if (patches.isEmpty) return base;

    DhikrItem patchItem(DhikrItem item) {
      final p = patches[item.id];
      if (p == null) return item;
      return DhikrItem(
        id: item.id,
        text: (p.text != null && p.text!.isNotEmpty) ? p.text! : item.text,
        repeatCount: p.repeat?.clamp(1, 1000) ?? item.repeatCount,
        evidence: (p.evidence != null && p.evidence!.isNotEmpty)
            ? p.evidence!
            : (p.reference != null && p.reference!.isNotEmpty)
                ? p.reference!
                : item.evidence,
        isEssential: item.isEssential,
        isCustom: item.isCustom,
      );
    }

    DhikrCategory patchCategory(DhikrCategory cat) {
      final updated = cat.items.map(patchItem).toList(growable: false);
      return DhikrCategory(
        id: cat.id,
        title: cat.title,
        subtitle: cat.subtitle,
        iconKey: cat.iconKey,
        items: List<DhikrItem>.unmodifiable(updated),
        supportsConciseMode: cat.supportsConciseMode,
      );
    }

    return AdhkarBundle(
      daily: List<DhikrCategory>.unmodifiable(base.daily.map(patchCategory)),
      hisnGroups: List<HisnThemeGroup>.unmodifiable(
        base.hisnGroups.map(
          (g) => HisnThemeGroup(
            id: g.id,
            title: g.title,
            iconKey: g.iconKey,
            chapters: List<DhikrCategory>.unmodifiable(
              g.chapters.map(patchCategory),
            ),
          ),
        ),
      ),
      kunooz: List<DhikrCategory>.unmodifiable(base.kunooz.map(patchCategory)),
      quranicDuas: List<DhikrItem>.unmodifiable(base.quranicDuas.map(patchItem)),
      prophetsDuas:
          List<DhikrItem>.unmodifiable(base.prophetsDuas.map(patchItem)),
      propheticDuas:
          List<DhikrItem>.unmodifiable(base.propheticDuas.map(patchItem)),
      tasbihPresets: base.tasbihPresets,
    );
  }
}
