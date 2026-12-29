import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/adhkar/data/adhkar_repository.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  const calculator = PrayerCalculatorService();

  group('Yemen Astronomical Prayer Method (18° / 16°)', () {
    test('Sanaa Dec 29 computes Isha ~68 minutes after Maghrib', () {
      final winter = calculator.calculate(
        date: DateTime(2026, 12, 29),
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );

      final maghribToIshaMin = winter.isha.difference(winter.maghrib).inMinutes;
      expect(maghribToIshaMin, inInclusiveRange(67, 69));

      // مقارنة بأم القرى (+90 دقيقة ثابتة): التوقيت اليمني أبكر بحوالي 21-23 دقيقة شتاءً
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

      // في الاعتدال الربيعي يقصر الشفق الفلكي مقارنة بالانقلاب الشتوي
      expect(equinoxGap, lessThan(winterGap));
      expect(equinoxGap, inInclusiveRange(60, 64));
    });

    test('YE country code defaults to Yemen calculation method', () {
      expect(
        PrayerCalculationMethod.forCountryCode('YE'),
        PrayerCalculationMethod.yemen,
      );
      expect(
        CityLocation.defaultSanaa.defaultMethod,
        PrayerCalculationMethod.yemen,
      );
      expect(
        PrayerCalculationMethod.forCountryCode('SA'),
        PrayerCalculationMethod.ummAlQura,
      );
    });
  });

  group('RemoteAppConfig KB OTA Engine', () {
    test('parses rules, layers method -> country -> city, and respects custom method',
        () {
      final config = RemoteAppConfig.fromJson({
        'revision': 5,
        'updatedAt': '2026-12-29T16:00:00Z',
        'prayerMethodOverrides': {
          'yemen': {
            'fajrAngle': 18.0,
            'ishaAngle': 16.0,
            'adjustments': {'isha': -1},
          },
        },
        'countryPrayerOverrides': {
          'YE': {
            'ishaAngle': 15.8,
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

      // 1. دمج الطريقة + الدولة + المدينة لمستخدم صنعاء على التقويم اليمني
      final sanaaRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.yemen,
        location: CityLocation.defaultSanaa,
      );
      expect(sanaaRule, isNotNull);
      expect(sanaaRule!.fajrAngle, 18.0);
      expect(sanaaRule.ishaAngle, 15.8); // دولة تغلب الطريقة
      expect(sanaaRule.adjustments[AppPrayer.maghrib], 1);
      expect(sanaaRule.adjustments[AppPrayer.isha], -3); // -1 + -2

      // 2. إذا اختار المستخدم طريقة أخرى يدوياً (مثلاً أم القرى) لا تُفرض قاعدة الدولة
      final manualMethodRule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.ummAlQura,
        location: CityLocation.defaultSanaa,
      );
      expect(manualMethodRule?.ishaAngle, isNull);
      expect(manualMethodRule?.adjustments[AppPrayer.maghrib], isNull);
      // بينما قاعدة المدينة المخصصة تبقى مطبّقة إن وُجدت
      expect(manualMethodRule?.adjustments[AppPrayer.isha], -2);

      // 3. الهجري: يحترم تعديل المستخدم اليدوي وإلا يستخدم إزاحة الدولة السحابية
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

    test('PrayerCalculatorService stacks remoteOverride and manual adjustments',
        () {
      final date = DateTime(2026, 12, 29);
      final base = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
      );

      final withRemoteAndManual = calculator.calculate(
        date: date,
        location: CityLocation.defaultSanaa,
        method: PrayerCalculationMethod.yemen,
        madhab: PrayerMadhab.shafi,
        remoteOverride: const RemotePrayerRule(
          adjustments: {AppPrayer.isha: -4},
        ),
        minuteAdjustments: const {AppPrayer.isha: 2},
      );

      // -4 (سحابي) + 2 (يدوي) = -2 دقيقة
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

    test('live web-deploy/public/app-config.json is valid and under 2 KB', () {
      final file = File('web-deploy/public/app-config.json');
      expect(file.existsSync(), isTrue);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(2048));

      final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final config = RemoteAppConfig.fromJson(decoded);
      expect(config.revision, greaterThanOrEqualTo(1));

      final rule = config.resolvePrayerRule(
        method: PrayerCalculationMethod.yemen,
        location: CityLocation.defaultSanaa,
      );
      expect(rule, isNotNull);
      expect(rule!.fajrAngle, 18.0);
      expect(rule.ishaAngle, 16.0);
    });
  });

  group('AppSettings v1.3.2 Yemen auto-migration', () {
    test('upgrades existing Yemen ummAlQura user with zero Isha offset to yemen',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(CityLocation.defaultSanaa.toJson()),
        'settings_calc_method': 'ummAlQura',
        'settings_minute_adjustments': jsonEncode({'isha': 0}),
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.yemen);
      expect(prefs.getString('settings_calc_method'), 'yemen');
    });

    test('preserves Yemen user who already manually customized Isha offset',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_location_json': jsonEncode(CityLocation.defaultSanaa.toJson()),
        'settings_calc_method': 'ummAlQura',
        'settings_minute_adjustments': jsonEncode({'isha': -20}),
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = AppSettings.load(prefs);

      expect(loaded.calculationMethod, PrayerCalculationMethod.ummAlQura);
      expect(loaded.minuteAdjustments[AppPrayer.isha], -20);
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
