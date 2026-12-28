import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

class LocationDetectResult {
  const LocationDetectResult.success(this.location) : errorMessage = null;
  const LocationDetectResult.failure(this.errorMessage) : location = null;

  final CityLocation? location;
  final String? errorMessage;

  bool get isSuccess => location != null;
}

/// خدمة تحديد الموقع عبر GPS مع تحويل اسم الحي/المدينة تلقائياً والرجوع لأقرب مدينة محلية عند انقطاع الإنترنت
class LocationService {
  LocationService(this._citiesRepository);

  final CitiesRepository _citiesRepository;

  Future<LocationDetectResult> detectCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationDetectResult.failure(
          'خدمة الموقع (GPS) مغلقة. يرجى تفعيلها أو اختيار مدينتك يدوياً.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationDetectResult.failure(
            'لم يتم منح إذن الموقع. يمكنك اختيار مدينتك يدوياً من القائمة.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationDetectResult.failure(
          'إذن الموقع مرفوض بشكل دائم. فعّله من إعدادات الهاتف أو اختر مدينتك يدوياً.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final cities = await _citiesRepository.loadCities();
      final nearest = _citiesRepository.findNearestCity(
        cities,
        position.latitude,
        position.longitude,
      );

      String nameAr = nearest.nameAr;
      String nameEn = nearest.nameEn;
      String countryAr = nearest.countryAr;
      String countryEn = nearest.countryEn;
      String countryCode = nearest.countryCode;

      // محاولة جلب اسم الحي/المدينة الفعلي إن توفر اتصال إنترنت (غير مدعوم على الويب)
      if (!kIsWeb) {
        try {
          final geocoding = geo.Geocoding(locale: const Locale('ar'));
          final placemarks = await geocoding.placemarkFromCoordinates(
            position.latitude,
            position.longitude,
          );
          if (placemarks.isNotEmpty) {
            final p = placemarks.first;
            final subLocality = (p.subLocality ?? '').trim();
            final locality = (p.locality ?? '').trim();
            final adminArea = (p.administrativeArea ?? '').trim();
            final country = (p.country ?? '').trim();
            final iso = (p.isoCountryCode ?? '').trim();

            if (subLocality.isNotEmpty && locality.isNotEmpty) {
              nameAr = '$subLocality، $locality';
            } else if (locality.isNotEmpty) {
              nameAr = locality;
            } else if (adminArea.isNotEmpty) {
              nameAr = adminArea;
            }
            if (country.isNotEmpty) {
              countryAr = country;
            }
            if (iso.isNotEmpty) {
              countryCode = iso.toUpperCase();
            }
          }
        } catch (_) {
          // في حالة العمل بدون إنترنت نكتفي باسم أقرب مدينة محلية مع إحداثيات GPS الدقيقة
        }
      }

      final method = PrayerCalculationMethod.forCountryCode(countryCode);
      final resolved = CityLocation(
        id: 'gps_${position.latitude.toStringAsFixed(3)}_${position.longitude.toStringAsFixed(3)}',
        nameAr: nameAr,
        nameEn: nameEn,
        countryAr: countryAr,
        countryEn: countryEn,
        countryCode: countryCode,
        latitude: position.latitude,
        longitude: position.longitude,
        timezone: nearest.timezone,
        defaultMethod: method,
        isGps: true,
      );

      return LocationDetectResult.success(resolved);
    } catch (_) {
      return const LocationDetectResult.failure(
        'تعذّر تحديد موقعك حالياً. يمكنك اختيار مدينتك من القائمة المحلية.',
      );
    }
  }
}
