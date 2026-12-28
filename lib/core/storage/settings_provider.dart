import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يُحقن عند بدء التطبيق في main.dart لضمان قراءة الإعدادات فورياً بدون وميض
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in ProviderScope',
  );
});

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return AppSettings.load(prefs);
  }

  Future<void> _update(AppSettings next) async {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await next.save(prefs);
  }

  Future<void> completeOnboarding() =>
      _update(state.copyWith(onboardingCompleted: true));

  Future<void> setLocation(
    CityLocation location, {
    bool updateDefaultMethod = true,
  }) {
    return _update(
      state.copyWith(
        location: location,
        calculationMethod:
            updateDefaultMethod ? location.defaultMethod : null,
      ),
    );
  }

  Future<void> setCalculationMethod(PrayerCalculationMethod method) =>
      _update(state.copyWith(calculationMethod: method));

  Future<void> setMadhab(PrayerMadhab madhab) =>
      _update(state.copyWith(madhab: madhab));

  Future<void> setMinuteAdjustment(AppPrayer prayer, int minutes) {
    final nextMap = Map<AppPrayer, int>.from(state.minuteAdjustments);
    nextMap[prayer] = minutes.clamp(-30, 30);
    return _update(state.copyWith(minuteAdjustments: Map.unmodifiable(nextMap)));
  }

  Future<void> resetMinuteAdjustments() => _update(
        state.copyWith(
          minuteAdjustments: AppSettings.defaultMinuteAdjustments,
        ),
      );

  Future<void> setHijriOffset(int days) =>
      _update(state.copyWith(hijriOffset: days.clamp(-2, 2)));

  Future<void> setAlertMode(AppPrayer prayer, PrayerAlertMode mode) {
    final nextMap = Map<AppPrayer, PrayerAlertMode>.from(state.alertModes);
    nextMap[prayer] = mode;
    return _update(state.copyWith(alertModes: Map.unmodifiable(nextMap)));
  }

  Future<void> setPrePrayerMinutes(int minutes) =>
      _update(state.copyWith(prePrayerMinutes: minutes.clamp(0, 30)));

  Future<void> setThemeMode(ThemeMode mode) =>
      _update(state.copyWith(themeMode: mode));

  Future<void> toggleDarkLight(Brightness currentBrightness) {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    return setThemeMode(next);
  }

  Future<void> setUse24Hour(bool value) =>
      _update(state.copyWith(use24Hour: value));

  Future<void> setUseArabicDigits(bool value) =>
      _update(state.copyWith(useArabicDigits: value));
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
