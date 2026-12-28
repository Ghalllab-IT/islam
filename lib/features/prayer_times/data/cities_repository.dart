import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

/// مستودع المدن المحلية بدون إنترنت (يدعم البحث العربي المرن وإيجاد أقرب مدينة بالإحداثيات)
class CitiesRepository {
  CitiesRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  List<CityLocation>? _cache;

  static const List<CityLocation> fallbackCities = [
    CityLocation.defaultSanaa,
    CityLocation(
      id: 'ye_ibb',
      nameAr: 'إب',
      nameEn: 'Ibb',
      countryAr: 'اليمن',
      countryEn: 'Yemen',
      countryCode: 'YE',
      latitude: 13.9667,
      longitude: 44.1833,
      timezone: 'Asia/Aden',
      defaultMethod: PrayerCalculationMethod.ummAlQura,
    ),
    CityLocation(
      id: 'ye_aden',
      nameAr: 'عدن',
      nameEn: 'Aden',
      countryAr: 'اليمن',
      countryEn: 'Yemen',
      countryCode: 'YE',
      latitude: 12.7855,
      longitude: 45.0187,
      timezone: 'Asia/Aden',
      defaultMethod: PrayerCalculationMethod.ummAlQura,
    ),
    CityLocation(
      id: 'sa_makkah',
      nameAr: 'مكة المكرمة',
      nameEn: 'Makkah',
      countryAr: 'السعودية',
      countryEn: 'Saudi Arabia',
      countryCode: 'SA',
      latitude: 21.4225,
      longitude: 39.8262,
      timezone: 'Asia/Riyadh',
      defaultMethod: PrayerCalculationMethod.ummAlQura,
    ),
  ];

  Future<List<CityLocation>> loadCities() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await _bundle.loadString('assets/data/cities.json');
      final list = jsonDecode(raw) as List<dynamic>;
      _cache = list
          .map((e) => CityLocation.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
      return _cache!;
    } catch (_) {
      return fallbackCities;
    }
  }

  List<CityLocation> search(List<CityLocation> cities, String query) {
    final normalizedQuery = normalizeArabic(query.trim().toLowerCase());
    if (normalizedQuery.isEmpty) return cities;

    return cities.where((city) {
      final arName = normalizeArabic(city.nameAr.toLowerCase());
      final arCountry = normalizeArabic(city.countryAr.toLowerCase());
      final enName = city.nameEn.toLowerCase();
      final enCountry = city.countryEn.toLowerCase();
      return arName.contains(normalizedQuery) ||
          arCountry.contains(normalizedQuery) ||
          enName.contains(normalizedQuery) ||
          enCountry.contains(normalizedQuery);
    }).toList(growable: false);
  }

  /// إيجاد أقرب مدينة في القاعدة المحلية باستخدام معادلة Haversine (للعمل 100% بدون إنترنت)
  CityLocation findNearestCity(
    List<CityLocation> cities,
    double latitude,
    double longitude,
  ) {
    if (cities.isEmpty) return CityLocation.defaultSanaa;
    CityLocation best = cities.first;
    double bestDistance = double.infinity;

    for (final city in cities) {
      final d = _haversineKm(latitude, longitude, city.latitude, city.longitude);
      if (d < bestDistance) {
        bestDistance = d;
        best = city;
      }
    }
    return best;
  }

  /// توحيد الحروف العربية المتشابهة لتسهيل البحث (مثل «اب» تجد «إب»)
  static String normalizeArabic(String input) {
    return input
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
  }

  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
