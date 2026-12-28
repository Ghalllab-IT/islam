import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

class TravelerState {
  const TravelerState({
    required this.isTravelerMode,
    this.homeCity,
  });

  final bool isTravelerMode;
  final CityLocation? homeCity;

  TravelerState copyWith({
    bool? isTravelerMode,
    CityLocation? homeCity,
    bool clearHomeCity = false,
  }) =>
      TravelerState(
        isTravelerMode: isTravelerMode ?? this.isTravelerMode,
        homeCity: clearHomeCity ? null : (homeCity ?? this.homeCity),
      );
}

class TravelerNotifier extends Notifier<TravelerState> {
  static const _kEnabled = 'traveler_mode_enabled';
  static const _kHomeCity = 'traveler_saved_home_city_json';

  @override
  TravelerState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool(_kEnabled) ?? false;
    CityLocation? home;
    final raw = prefs.getString(_kHomeCity);
    if (raw != null && raw.isNotEmpty) {
      try {
        home = CityLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return TravelerState(isTravelerMode: enabled, homeCity: home);
  }

  Future<void> setTravelerMode(bool enabled) async {
    final prefs = ref.read(sharedPreferencesProvider);
    CityLocation? home = state.homeCity;

    // عند تفعيل وضع المسافر لأول مرة نحفظ المدينة الحالية كـ «مدينتي الأصلية»
    if (enabled && home == null) {
      home = ref.read(settingsProvider).location;
      await prefs.setString(_kHomeCity, jsonEncode(home.toJson()));
    }

    await prefs.setBool(_kEnabled, enabled);
    state = state.copyWith(isTravelerMode: enabled, homeCity: home);
  }

  Future<void> returnToHomeCity() async {
    final home = state.homeCity;
    if (home != null) {
      await ref.read(settingsProvider.notifier).setLocation(home);
    }
    await ref.read(sharedPreferencesProvider).setBool(_kEnabled, false);
    state = state.copyWith(isTravelerMode: false);
  }
}

final travelerProvider = NotifierProvider<TravelerNotifier, TravelerState>(
  TravelerNotifier.new,
);
