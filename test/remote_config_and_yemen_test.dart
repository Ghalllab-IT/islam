import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/adhkar/data/adhkar_repository.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  const calculator = PrayerCalculatorService();

  const adenLocation = CityLocation(
    id: 'ye_aden',
    nameAr: 'عدن',
    nameEn: 'Aden',
    countryAr: 'اليمن',
    countryEn: 'Yemen',
    countryCode: 'YE',
    latitude: 12.7855,
    longitude: 45.0187,
    timezone: 'Asia/Aden',
    defaultMethod: PrayerCalculationMethod.alJuaidi,
  );

  group('Al-Juaidi Yemen Prayer Calendar (16.5° / 17.0° +2d +1m)', () {
    test('matches official Yemen Awqaf / Al-Juaidi standard for Aden Dec 23 2026',
        () {
      final schedule = calculator.calculate(
        date: DateTime(2026, 12, 23),
        location: adenLocation,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
      );

      // جدول وزارة الأوقاف والإرشاد اليمنية (23 ديسمبر 2026 - عدن):
      // الفجر 5:09، الشروق 6:18، الظهر 12:01، العصر 3:15، المغرب 5:41، العشاء 6:52
      expect(schedule.fajr.hour, 5);
      expect(schedule.fajr.minute, inInclusiveRange(8, 10));
      expect(schedule.sunrise.hour, 6);
      expect(schedule.sunrise.minute, inInclusiveRange(17, 19));
      expect(schedule.dhuhr.hour, 12);
      expect(schedule.dhuhr.minute, inInclusiveRange(0, 2));
      expect(schedule.asr.hour, 15);
      expect(schedule.asr.minute, inInclusiveRange(14, 16));
      expect(schedule.maghrib.hour, 17);
      expect(schedule.maghrib.minute, inInclusiveRange(40, 42));
      expect(schedule.isha.hour, 18);
      expect(schedule.isha.minute, inInclusiveRange(51, 53));
    });

    test('Al-Juaidi differs cleanly from 18°/16° Yemen alternative (+6-7m Fajr, +2m Dhuhr, +1m Maghrib)',
        () {
      final date = DateTime(2026, 12, 31);
      final alJuaidi = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
      );
      final altYemen = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );

      expect(alJuaidi.fajr.difference(altYemen.fajr).inMinutes, inInclusiveRange(6, 8));
      expect(alJuaidi.dhuhr.difference(altYemen.dhuhr).inMinutes, 2);
      expect(alJuaidi.maghrib.difference(altYemen.maghrib).inMinutes, 1);
      expect(alJuaidi.isha.difference(altYemen.isha).inMinutes, inInclusiveRange(4, 6));
    });

    test('YE country code and all bundled Yemeni cities default to alJuaidi', () {
      expect(
        PrayerCalculationMethod.forCountryCode('YE'),
        PrayerCalculationMethod.alJuaidi,
      );
      expect(
        CityLocation.defaultSanaa.defaultMethod,
        PrayerCalculationMethod.alJuaidi,
      );
      expect(
        AppSettings.defaults().calculationMethod,
        PrayerCalculationMethod.alJuaidi,
      );
      expect(
        PrayerCalculationMethod.forCountryCode('SA'),
        PrayerCalculationMethod.ummAlQura,
      );

      final rawCities = jsonDecode(
        File('assets/data/cities.json').readAsStringSync(),
      ) as List<dynamic>;
      final yemenCities = rawCities
          .cast<Map<String, dynamic>>()
          .where((c) => c['countryCode'] == 'YE')
          .toList();
      expect(yemenCities.length, 21);
      for (final city in yemenCities) {
        expect(city['defaultMethod'], 'alJuaidi');
      }
    });
  });

  group('Evening Adhkar Reminder (15 minutes before Maghrib)', () {
    test('defaults to enabled and auto-schedules 15 minutes before Maghrib', () {
      final defaults = AdhkarReminderConfig.defaults();
      expect(defaults.eveningEnabled, isTrue);
      expect(defaults.eveningAutoBeforeMaghrib, isTrue);

      final schedule = calculator.calculate(
        date: DateTime(2026, 12, 31),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
      );

      final reminderTime = AdhkarReminderNotifier.resolveEveningReminderTime(
        config: defaults,
        schedule: schedule,
      );
      expect(schedule.maghrib.difference(reminderTime).inMinutes, 15);
    });

    test('respects custom evening time when auto-link is disabled', () {
      final custom = AdhkarReminderConfig.defaults().copyWith(
        eveningAutoAfterAsr: false,
        eveningHour: 16,
        eveningMinute: 45,
      );
      final schedule = calculator.calculate(
        date: DateTime(2026, 12, 31),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
      );

      final reminderTime = AdhkarReminderNotifier.resolveEveningReminderTime(
        config: custom,
        schedule: schedule,
      );
      expect(reminderTime.hour, 16);
      expect(reminderTime.minute, 45);
    });
  });

  group('Yemen Astronomical Prayer Method (18° / 16° alternative)', () {
    test('Sanaa Dec 29 computes Isha ~68 minutes after Maghrib', () {
      final winter = calculator.calculate(
        date: DateTime(2026, 12, 29),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );

      final maghribToIshaMin = winter.isha.difference(winter.maghrib).inMinutes;
      expect(maghribToIshaMin, inInclusiveRange(67, 69));

      final ummAlQura = calculator.calculate(
        date: DateTime(2026, 12, 29),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.ummAlQura,
        madhab: PrayerMadhab.shafi,
      );
      final deltaVsUmmAlQura = ummAlQura.isha.difference(winter.isha).inMinutes;
      expect(deltaVsUmmAlQura, inInclusiveRange(20, 24));
    });

    test('Yemen Isha gap varies naturally across seasons (equinox vs winter)',
        () {
      final winter = calculator.calculate(
        date: DateTime(2026, 12, 29),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );
      final equinox = calculator.calculate(
        date: DateTime(2026, 3, 21),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );

      final winterGap = winter.isha.difference(winter.maghrib).inMinutes;
      final equinoxGap = equinox.isha.difference(equinox.maghrib).inMinutes;

      expect(equinoxGap, lessThan(winterGap));
      expect(equinoxGap, inInclusiveRange(60, 64));
    });
  });

  group('RemoteAppConfig KB OTA Engine', () {
    test('parses rules, layers method -> country -> city, and respects custom method',
        () {
      final config = RemoteAppConfig.fromJson({
        'revision': 5,
        'updatedAt': '2026-12-31T16:00:00Z',
        'prayerMethodOverrides': {
          'alJuaidi': {
            'fajrAngle': 16.5,
            'ishaAngle': 17.0,
            'adjustments': {'isha': -1},
          },
        },
        'countryPrayerOverrides': {
          'YE': {
            'ishaAngle': 16.8,
            'adjustments': {'maghrib': 1},
          },
        },
        'cityPrayerOverrides': {
          'ye_sanaa': {
            'adjustments': {'isha': -2},
          },
        },
        'hijriGlobalOffset': 0,
        'hijriCountryOffsets': {'YE': 1, 'SA': -1},
        'adhkarTextPatches': {
          'm1': {'t': 'نص مصحح', 'e': 'رواه البخاري', 'repeat': 3},
        },
        'announcement': {
          'id': 'ramadan_1448',
          'title': 'مبارك عليكم الشهر',
          'body': 'تقبل الله طاعاتكم.',
          'dismissible': true,
        },
      });

      expect(config.revision, 5);
      expect(config.announcement?.id, 'ramadan_1448');

      final sanaaRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.alJuaidi,
        location: CityLocation.defaultSanaa,
      );
      expect(sanaaRule, isNotNull);
      expect(sanaaRule!.fajrAngle, 16.5);
      expect(sanaaRule.ishaAngle, 16.8);
      expect(sanaaRule.adjustments[AppPrayer.maghrib], 1);
      expect(sanaaRule.adjustments[AppPrayer.isha], -3);

      final manualMethodRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.ummAlQura,
        location: CityLocation.defaultSanaa,
      );
      expect(manualMethodRule?.ishaAngle, isNull);
      expect(manualMethodRule?.adjustments[AppPrayer.maghrib], isNull);
      expect(manualMethodRule?.adjustments[AppPrayer.isha], -2);

      expect(
        config.effectiveHijriOffset(userManualOffset: 0, countryCode: 'YE'),
        1,
      );
      expect(
        config.effectiveHijriOffset(userManualOffset: -1, countryCode: 'YE'),
        -1,
      );
      expect(
        config.effectiveHijriOffset(userManualOffset: 0, countryCode: 'SA'),
        -1,
      );
    });

    test('PrayerCalculatorService stacks remoteOverride and manual adjustments on top of Al-Juaidi methodAdjustments',
        () {
      final date = DateTime(2026, 12, 31);
      final base = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
      );

      final withRemoteAndManual = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.alJuaidi,
        madhab: PrayerMadhab.shafi,
        remoteOverride: const RemotePrayerRule(
          adjustments: {AppPrayer.isha: -4},
        ),
        minuteAdjustments: const {AppPrayer.isha: 2},
      );

      expect(withRemoteAndManual.isha.difference(base.isha).inMinutes, -2);
    });

    test('AdhkarRepository.applyRemotePatches updates matching dhikr cleanly',
        () {
      const original = AdhkarBundle(
        daily: [
          DhikrCategory(
            id: 'morning',
            title: 'أذكار الصباح',
            iconKey: 'wb_sunny',
            items: [
              DhikrItem(
                id: 'm_target',
                text: 'نص قديم',
                repeatCount: 1,
                evidence: 'سند قديم',
              ),
              DhikrItem(
                id: 'm_keep',
                text: 'نص ثابت',
                repeatCount: 3,
                evidence: 'سند ثابت',
              ),
            ],
          ),
        ],
        hisnGroups: [],
        kunooz: [],
        quranicDuas: [],
        prophetsDuas: [],
        propheticDuas: [],
        tasbihPresets: [],
      );

      final patched = AdhkarRepository.applyRemotePatches(
        original,
        const {
          'm_target': RemoteAdhkarPatch(
            text: 'نص صحيح محدث',
            evidence: 'صحيح البخاري',
            repeat: 7,
          ),
        },
      );

      final target = patched.daily.first.items[0];
      final keep = patched.daily.first.items[1];
      expect(target.text, 'نص صحيح محدث');
      expect(target.evidence, 'صحيح البخاري');
      expect(target.repeatCount, 7);
      expect(keep.text, 'نص ثابت');
      expect(keep.repeatCount, 3);
    });

    test('live web-deploy/public/app-config.json is valid v2 and cleanly separates alJuaidi and yemen', () {
      final file = File('web-deploy/public/app-config.json');
      expect(file.existsSync(), isTrue);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(2048));

      final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final config = RemoteAppConfig.fromJson(decoded);
      expect(config.revision, greaterThanOrEqualTo(2));

      final alJuaidiRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.alJuaidi,
        location: CityLocation.defaultSanaa,
      );
      expect(alJuaidiRule, isNotNull);
      expect(alJuaidiRule!.fajrAngle, 16.5);
      expect(alJuaidiRule.ishaAngle, 17.0);

      final yemenRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.yemen,
        location: CityLocation.defaultSanaa,
      );
      expect(yemenRule, isNotNull);
      expect(yemenRule!.fajrAngle, 18.0);
      expect(yemenRule.ishaAngle, 16.0);
    });
  });

  group('AppSettings v1.4.0 Al-Juaidi Yemen auto-migration', () {
    test('upgrades existing Yemen yemen-method user with zero offsets to alJuaidi',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(CityLocation.defaultSanaa.toJson()),
        'settings_calc_method': 'yemen',
        'settings_minute_adjustments': jsonEncode({'isha': 0}),
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.alJuaidi);
      expect(prefs.getString('settings_calc_method'), 'alJuaidi');
    });

    test('upgrades existing Yemen ummAlQura user with zero offsets to alJuaidi',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(CityLocation.defaultSanaa.toJson()),
        'settings_calc_method': 'ummAlQura',
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.alJuaidi);
      expect(prefs.getString('settings_calc_method'), 'alJuaidi');
    });

    test('preserves Yemen user who manually customized any minute adjustment',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(CityLocation.defaultSanaa.toJson()),
        'settings_calc_method': 'yemen',
        'settings_minute_adjustments': jsonEncode({'maghrib': 3}),
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.yemen);
      expect(loaded.minuteAdjustments[AppPrayer.maghrib], 3);
    });

    test('does not touch Saudi user on ummAlQura', () async {
      const riyadh = CityLocation(
        id: 'sa_riyadh',
        nameAr: 'الرياض',
        nameEn: 'Riyadh',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        countryCode: 'SA',
        latitude: 24.7136,
        longitude: 46.6753,
        timezone: 'Asia/Riyadh',
        defaultMethod: PrayerCalculationMethod.ummAlQura,
      );
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(riyadh.toJson()),
        'settings_calc_method': 'ummAlQura',
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.ummAlQura);
    });
  });
}
