import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';

void main() {
  group('CitiesRepository', () {
    final repo = CitiesRepository();
    const cities = CitiesRepository.fallbackCities;

    test('normalizes Arabic hamza/alef so "اب" matches "إب"', () {
      final results = repo.search(cities, 'اب');
      expect(results.any((c) => c.id == 'ye_ibb'), isTrue);
    });

    test('matches English names as well as Arabic country names', () {
      final makkah = repo.search(cities, 'makkah');
      expect(makkah.length, 1);
      expect(makkah.first.id, 'sa_makkah');

      final yemen = repo.search(cities, 'اليمن');
      expect(yemen.length, 3);
    });

    test('finds nearest offline city via Haversine distance', () {
      // إحداثيات قريبة من حارة السبل - إب، اليمن
      final nearest = repo.findNearestCity(cities, 13.972, 44.178);
      expect(nearest.id, 'ye_ibb');
    });
  });
}
