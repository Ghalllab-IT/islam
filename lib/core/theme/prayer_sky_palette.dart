import 'package:flutter/material.dart';

/// حالة وقت اليوم التي تحدد ألوان سماء الهيدر والمسجد
enum DayPhase {
  fajr,
  sunrise,
  dhuhr,
  asr,
  maghrib,
  isha,
}

enum CelestialBody {
  crescentAndStars,
  risingSun,
  noonSun,
  afternoonSun,
  settingSun,
  fullMoonAndStars,
}

class PrayerSkyPalette {
  const PrayerSkyPalette({
    required this.skyColors,
    required this.mosqueFarColor,
    required this.mosqueNearColor,
    required this.mosqueAccentColor,
    required this.celestialColor,
    required this.celestialBody,
    required this.pillBackground,
  });

  final List<Color> skyColors;
  final Color mosqueFarColor;
  final Color mosqueNearColor;
  final Color mosqueAccentColor;
  final Color celestialColor;
  final CelestialBody celestialBody;
  final Color pillBackground;

  static PrayerSkyPalette forPhase(DayPhase phase) {
    switch (phase) {
      case DayPhase.fajr:
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF121C3A),
            Color(0xFF2B3568),
            Color(0xFF6A5C87),
            Color(0xFFC98B7C),
          ],
          mosqueFarColor: Color(0xFF2A325C),
          mosqueNearColor: Color(0xFF1A2242),
          mosqueAccentColor: Color(0xFFE7C57D),
          celestialColor: Color(0xFFFFF0C2),
          celestialBody: CelestialBody.crescentAndStars,
          pillBackground: Color(0x55121C3A),
        );
      case DayPhase.sunrise:
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF2F537B),
            Color(0xFF7B6B8D),
            Color(0xFFD98B6C),
            Color(0xFFF6C782),
          ],
          mosqueFarColor: Color(0xFF475775),
          mosqueNearColor: Color(0xFF263850),
          mosqueAccentColor: Color(0xFFF6D68E),
          celestialColor: Color(0xFFFFE6A0),
          celestialBody: CelestialBody.risingSun,
          pillBackground: Color(0x5522354D),
        );
      case DayPhase.dhuhr:
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF0A4F5C),
            Color(0xFF10727A),
            Color(0xFF2B9798),
            Color(0xFF7AC5B8),
          ],
          mosqueFarColor: Color(0xFF155E68),
          mosqueNearColor: Color(0xFF0D444E),
          mosqueAccentColor: Color(0xFFE8C974),
          celestialColor: Color(0xFFFFF6D1),
          celestialBody: CelestialBody.noonSun,
          pillBackground: Color(0x55083B45),
        );
      case DayPhase.asr:
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF144B63),
            Color(0xFF266F7B),
            Color(0xFF7FA087),
            Color(0xFFE4B972),
          ],
          mosqueFarColor: Color(0xFF235260),
          mosqueNearColor: Color(0xFF163B47),
          mosqueAccentColor: Color(0xFFF0CB7B),
          celestialColor: Color(0xFFFFE5A3),
          celestialBody: CelestialBody.afternoonSun,
          pillBackground: Color(0x55123442),
        );
      case DayPhase.maghrib:
        // تدرج الغروب الدافئ المستوحى مباشرة من روح صورة «المصلي»
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF5D1D4C),
            Color(0xFF8B365A),
            Color(0xFFC96A50),
            Color(0xFFF1AF62),
          ],
          mosqueFarColor: Color(0xFF512447),
          mosqueNearColor: Color(0xFF2B1732),
          mosqueAccentColor: Color(0xFFF3C86E),
          celestialColor: Color(0xFFFFD98A),
          celestialBody: CelestialBody.settingSun,
          pillBackground: Color(0x662B1732),
        );
      case DayPhase.isha:
        return const PrayerSkyPalette(
          skyColors: [
            Color(0xFF071324),
            Color(0xFF0D233B),
            Color(0xFF12374D),
            Color(0xFF194B57),
          ],
          mosqueFarColor: Color(0xFF0E2A3F),
          mosqueNearColor: Color(0xFF081B2B),
          mosqueAccentColor: Color(0xFFE5BE67),
          celestialColor: Color(0xFFFFF3CC),
          celestialBody: CelestialBody.fullMoonAndStars,
          pillBackground: Color(0x66071324),
        );
    }
  }
}
