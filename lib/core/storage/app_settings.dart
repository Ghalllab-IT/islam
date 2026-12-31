import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    required this.onboardingCompleted,
    required this.location,
    required this.calculationMethod,
    required this.madhab,
    required this.minuteAdjustments,
    required this.hijriOffset,
    required this.alertModes,
    required this.prePrayerMinutes,
    required this.themeMode,
    required this.use24Hour,
    required this.useArabicDigits,
  });

  final bool onboardingCompleted;
  final CityLocation location;
  final PrayerCalculationMethod calculationMethod;
  final PrayerMadhab madhab;
  final Map<AppPrayer, int> minuteAdjustments;
  final int hijriOffset;
  final Map<AppPrayer, PrayerAlertMode> alertModes;
  final int prePrayerMinutes;
  final ThemeMode themeMode;
  final bool use24Hour;
  final bool useArabicDigits;

  static const Map<AppPrayer, PrayerAlertMode> defaultAlertModes = {
    AppPrayer.fajr: PrayerAlertMode.adhan,
    AppPrayer.sunrise: PrayerAlertMode.silent,
    AppPrayer.dhuhr: PrayerAlertMode.adhan,
    AppPrayer.asr: PrayerAlertMode.adhan,
    AppPrayer.maghrib: PrayerAlertMode.adhan,
    AppPrayer.isha: PrayerAlertMode.adhan,
  };

  static const Map<AppPrayer, int> defaultMinuteAdjustments = {
    AppPrayer.fajr: 0,
    AppPrayer.sunrise: 0,
    AppPrayer.dhuhr: 0,
    AppPrayer.asr: 0,
    AppPrayer.maghrib: 0,
    AppPrayer.isha: 0,
  };

  factory AppSettings.defaults() => const AppSettings(
        onboardingCompleted: false,
        location: CityLocation.defaultSanaa,
        calculationMethod: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
        minuteAdjustments: defaultMinuteAdjustments,
        hijriOffset: 0,
        alertModes: defaultAlertModes,
        prePrayerMinutes: 10,
        themeMode: ThemeMode.light,
        use24Hour: false,
        useArabicDigits: false,
      );

  PrayerAlertMode alertModeFor(AppPrayer prayer) =>
      alertModes[prayer] ??
      (prayer.isObligatory ? PrayerAlertMode.adhan : PrayerAlertMode.silent);

  int adjustmentFor(AppPrayer prayer) => minuteAdjustments[prayer] ?? 0;

  AppSettings copyWith({
    bool? onboardingCompleted,
    CityLocation? location,
    PrayerCalculationMethod? calculationMethod,
    PrayerMadhab? madhab,
    Map<AppPrayer, int>? minuteAdjustments,
    int? hijriOffset,
    Map<AppPrayer, PrayerAlertMode>? alertModes,
    int? prePrayerMinutes,
    ThemeMode? themeMode,
    bool? use24Hour,
    bool? useArabicDigits,
  }) {
    return AppSettings(
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      location: location ?? this.location,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      minuteAdjustments: minuteAdjustments ?? this.minuteAdjustments,
      hijriOffset: hijriOffset ?? this.hijriOffset,
      alertModes: alertModes ?? this.alertModes,
      prePrayerMinutes: prePrayerMinutes ?? this.prePrayerMinutes,
      themeMode: themeMode ?? this.themeMode,
      use24Hour: use24Hour ?? this.use24Hour,
      useArabicDigits: useArabicDigits ?? this.useArabicDigits,
    );
  }

  static const _kOnboarding = 'settings_onboarding_completed';
  static const _kLocation = 'settings_location_json';
  static const _kMethod = 'settings_calc_method';
  static const _kMadhab = 'settings_madhab';
  static const _kAdjustments = 'settings_minute_adjustments';
  static const _kHijriOffset = 'settings_hijri_offset';
  static const _kAlerts = 'settings_alert_modes';
  static const _kPrePrayer = 'settings_pre_prayer_minutes';
  static const _kThemeMode = 'settings_theme_mode';
  static const _kUse24h = 'settings_use_24h';
  static const _kUseArabicDigits = 'settings_use_arabic_digits';
  static const _kYemenMethodMigratedV132 = 'settings_migrated_yemen_method_v132';
  static const _kAlJuaidiMigratedV140 = 'settings_migrated_al_juaidi_v140';

  static AppSettings load(SharedPreferences prefs) {
    final defaults = AppSettings.defaults();

    CityLocation location = defaults.location;
    final locRaw = prefs.getString(_kLocation);
    if (locRaw != null && locRaw.isNotEmpty) {
      try {
        location = CityLocation.fromJson(
          jsonDecode(locRaw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final adjustments = Map<AppPrayer, int>.from(defaultMinuteAdjustments);
    final adjRaw = prefs.getString(_kAdjustments);
    if (adjRaw != null && adjRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(adjRaw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          adjustments[AppPrayer.fromKey(entry.key)] =
              (entry.value as num).toInt().clamp(-30, 30);
        }
      } catch (_) {}
    }

    final alerts = Map<AppPrayer, PrayerAlertMode>.from(defaultAlertModes);
    final alertsRaw = prefs.getString(_kAlerts);
    if (alertsRaw != null && alertsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(alertsRaw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          alerts[AppPrayer.fromKey(entry.key)] =
              PrayerAlertMode.fromKey(entry.value as String?);
        }
      } catch (_) {}
    }

    final themeRaw = prefs.getString(_kThemeMode);
    final themeMode = switch (themeRaw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };

    var method = PrayerCalculationMethod.fromKey(
      prefs.getString(_kMethod) ?? location.defaultMethod.storageKey,
    );

    // ترقية تلقائية لمرة واحدة لمستخدمي اليمن إلى «تقويم الجعيدي (اليمن)» (v1.4.0)
    // دون المساس بمن قام بتعديل الدقائق يدوياً أو اختار تقويماً دولياً آخر
    final alreadyMigratedV140 = prefs.getBool(_kAlJuaidiMigratedV140) ?? false;
    if (!alreadyMigratedV140) {
      final hasNoManualAdjustments = adjustments.values.every((v) => v == 0);
      if (location.countryCode.toUpperCase() == 'YE' &&
          (method == PrayerCalculationMethod.yemen ||
              method == PrayerCalculationMethod.ummAlQura) &&
          hasNoManualAdjustments) {
        method = PrayerCalculationMethod.alJuaidi;
        prefs.setString(_kMethod, method.storageKey);
      }
      prefs.setBool(_kYemenMethodMigratedV132, true);
      prefs.setBool(_kAlJuaidiMigratedV140, true);
    }

    return AppSettings(
      onboardingCompleted: prefs.getBool(_kOnboarding) ?? false,
      location: location,
      calculationMethod: method,
      madhab: PrayerMadhab.fromKey(prefs.getString(_kMadhab)),
      minuteAdjustments: Map.unmodifiable(adjustments),
      hijriOffset: (prefs.getInt(_kHijriOffset) ?? 0).clamp(-2, 2),
      alertModes: Map.unmodifiable(alerts),
      prePrayerMinutes: prefs.getInt(_kPrePrayer) ?? 10,
      themeMode: themeMode,
      use24Hour: prefs.getBool(_kUse24h) ?? false,
      useArabicDigits: prefs.getBool(_kUseArabicDigits) ?? false,
    );
  }

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setBool(_kOnboarding, onboardingCompleted);
    await prefs.setString(_kLocation, jsonEncode(location.toJson()));
    await prefs.setString(_kMethod, calculationMethod.storageKey);
    await prefs.setString(_kMadhab, madhab.storageKey);
    await prefs.setString(
      _kAdjustments,
      jsonEncode({
        for (final entry in minuteAdjustments.entries)
          entry.key.storageKey: entry.value,
      }),
    );
    await prefs.setInt(_kHijriOffset, hijriOffset);
    await prefs.setString(
      _kAlerts,
      jsonEncode({
        for (final entry in alertModes.entries)
          entry.key.storageKey: entry.value.storageKey,
      }),
    );
    await prefs.setInt(_kPrePrayer, prePrayerMinutes);
    await prefs.setString(_kThemeMode, switch (themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    await prefs.setBool(_kUse24h, use24Hour);
    await prefs.setBool(_kUseArabicDigits, useArabicDigits);
  }
}
