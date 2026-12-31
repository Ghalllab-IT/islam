import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:islam/core/theme/prayer_sky_palette.dart';

/// الصلوات الست المعروضة في الشاشة الرئيسية
enum AppPrayer {
  fajr('fajr', 'الفجر', true),
  sunrise('sunrise', 'الشروق', false),
  dhuhr('dhuhr', 'الظهر', true),
  asr('asr', 'العصر', true),
  maghrib('maghrib', 'المغرب', true),
  isha('isha', 'العشاء', true);

  const AppPrayer(this.storageKey, this.arabicName, this.isObligatory);

  final String storageKey;
  final String arabicName;
  final bool isObligatory;

  adhan.Prayer toAdhanPrayer() {
    switch (this) {
      case AppPrayer.fajr:
        return adhan.Prayer.fajr;
      case AppPrayer.sunrise:
        return adhan.Prayer.sunrise;
      case AppPrayer.dhuhr:
        return adhan.Prayer.dhuhr;
      case AppPrayer.asr:
        return adhan.Prayer.asr;
      case AppPrayer.maghrib:
        return adhan.Prayer.maghrib;
      case AppPrayer.isha:
        return adhan.Prayer.isha;
    }
  }

  static AppPrayer fromKey(String key) {
    return AppPrayer.values.firstWhere(
      (p) => p.storageKey == key,
      orElse: () => AppPrayer.fajr,
    );
  }
}

/// أنماط التنبيه لكل صلاة
enum PrayerAlertMode {
  adhan('adhan', 'أذان كامل'),
  takbir('takbir', 'تكبيرة'),
  gentle('gentle', 'تنبيه لطيف'),
  silent('silent', 'صامت');

  const PrayerAlertMode(this.storageKey, this.arabicLabel);

  final String storageKey;
  final String arabicLabel;

  bool get isEnabled => this != PrayerAlertMode.silent;

  static PrayerAlertMode fromKey(String? key) {
    return PrayerAlertMode.values.firstWhere(
      (m) => m.storageKey == key,
      orElse: () => PrayerAlertMode.adhan,
    );
  }
}

/// طرق حساب أوقات الصلاة المعتمدة
enum PrayerCalculationMethod {
  alJuaidi(
    'alJuaidi',
    'تقويم الجعيدي (اليمن)',
    'تقويم الجعيدي',
    'الفجر 16.5° • العشاء 17° • احتياط الظهر +2د والمغرب +1د (معيار الأوقاف اليمنية)',
  ),
  yemen(
    'yemen',
    'التقويم الفلكي اليمني (18° / 16°)',
    'التقويم الفلكي اليمني',
    'الفجر 18° • العشاء 16° بدون دقائق احتياط',
  ),
  ummAlQura(
    'ummAlQura',
    'أم القرى (مكة المكرمة / السعودية)',
    'تقويم أم القرى',
    'الفجر 18.5° • العشاء بعد المغرب بـ 90 دقيقة',
  ),
  egyptian(
    'egyptian',
    'الهيئة المصرية العامة للمساحة',
    'الهيئة المصرية',
    'الفجر 19.5° • العشاء 17.5°',
  ),
  muslimWorldLeague(
    'muslimWorldLeague',
    'رابطة العالم الإسلامي',
    'رابطة العالم الإسلامي',
    'الفجر 18° • العشاء 17°',
  ),
  dubai('dubai', 'دبي / الإمارات', 'تقويم دبي', 'الفجر 18.2° • العشاء 18.2°'),
  qatar('qatar', 'قطر', 'تقويم قطر', 'الفجر 18° • العشاء +90 دقيقة'),
  kuwait('kuwait', 'الكويت', 'تقويم الكويت', 'الفجر 18° • العشاء 17.5°'),
  jordan(
    'jordan',
    'وزارة الأوقاف الأردنية',
    'الأوقاف الأردنية',
    'الفجر 18° • العشاء 18°',
  ),
  karachi(
    'karachi',
    'جامعة العلوم الإسلامية بكراتشي',
    'تقويم كراتشي',
    'الفجر 18° • العشاء 18°',
  ),
  northAmerica(
    'northAmerica',
    'الجمعية الإسلامية بأمريكا الشمالية (ISNA)',
    'ISNA',
    'الفجر 15° • العشاء 15°',
  ),
  turkiye(
    'turkiye',
    'رئاسة الشؤون الدينية التركية',
    'الشؤون الدينية التركية',
    'الفجر 18° • العشاء 17°',
  ),
  morocco(
    'morocco',
    'وزارة الأوقاف المغربية',
    'الأوقاف المغربية',
    'الفجر 19° • العشاء 17°',
  ),
  algerian(
    'algerian',
    'وزارة الشؤون الدينية الجزائرية',
    'الشؤون الدينية الجزائرية',
    'الفجر 18° • العشاء 17°',
  ),
  tunisia('tunisia', 'تونس', 'تقويم تونس', 'الفجر 18° • العشاء 18°'),
  singapore(
    'singapore',
    'سنغافورة / ماليزيا',
    'سنغافورة / ماليزيا',
    'الفجر 20° • العشاء 18°',
  ),
  indonesian(
    'indonesian',
    'إندونيسيا (KEMENAG)',
    'إندونيسيا',
    'الفجر 20° • العشاء 18°',
  ),
  france(
    'france',
    'اتحاد المنظمات الإسلامية بفرنسا',
    'فرنسا (UOIF)',
    'الفجر 12° • العشاء 12°',
  );

  const PrayerCalculationMethod(
    this.storageKey,
    this.arabicName,
    this.shortArabicName,
    this.descriptionAr,
  );

  final String storageKey;
  final String arabicName;
  final String shortArabicName;
  final String descriptionAr;

  adhan.CalculationParameters toAdhanParameters() {
    switch (this) {
      case PrayerCalculationMethod.alJuaidi:
        // تقويم الجعيدي / المعيار اليمني المعتمد (وزارة الأوقاف والإرشاد اليمنية):
        // الفجر 16.5°، العشاء 17.0°، احتياط الظهر +2 دقيقة، احتياط المغرب +1 دقيقة
        return adhan.CalculationParameters(
          method: adhan.CalculationMethod.other,
          fajrAngle: 16.5,
          ishaAngle: 17.0,
          methodAdjustments: {
            adhan.Prayer.dhuhr: 2,
            adhan.Prayer.maghrib: 1,
          },
        );
      case PrayerCalculationMethod.yemen:
        // الزاوية الفلكية اليمنية البديلة: الفجر 18°، والعشاء 16°
        return adhan.CalculationParameters(
          method: adhan.CalculationMethod.other,
          fajrAngle: 18.0,
          ishaAngle: 16.0,
        );
      case PrayerCalculationMethod.ummAlQura:
        return adhan.CalculationMethodParameters.ummAlQura();
      case PrayerCalculationMethod.egyptian:
        return adhan.CalculationMethodParameters.egyptian();
      case PrayerCalculationMethod.muslimWorldLeague:
        return adhan.CalculationMethodParameters.muslimWorldLeague();
      case PrayerCalculationMethod.dubai:
        return adhan.CalculationMethodParameters.dubai();
      case PrayerCalculationMethod.qatar:
        return adhan.CalculationMethodParameters.qatar();
      case PrayerCalculationMethod.kuwait:
        return adhan.CalculationMethodParameters.kuwait();
      case PrayerCalculationMethod.jordan:
        return adhan.CalculationMethodParameters.jordan();
      case PrayerCalculationMethod.karachi:
        return adhan.CalculationMethodParameters.karachi();
      case PrayerCalculationMethod.northAmerica:
        return adhan.CalculationMethodParameters.northAmerica();
      case PrayerCalculationMethod.turkiye:
        return adhan.CalculationMethodParameters.turkiye();
      case PrayerCalculationMethod.morocco:
        return adhan.CalculationMethodParameters.morocco();
      case PrayerCalculationMethod.algerian:
        return adhan.CalculationMethodParameters.algerian();
      case PrayerCalculationMethod.tunisia:
        return adhan.CalculationMethodParameters.tunisia();
      case PrayerCalculationMethod.singapore:
        return adhan.CalculationMethodParameters.singapore();
      case PrayerCalculationMethod.indonesian:
        return adhan.CalculationMethodParameters.indonesian();
      case PrayerCalculationMethod.france:
        return adhan.CalculationMethodParameters.france();
    }
  }

  static PrayerCalculationMethod fromKey(String? key) {
    return PrayerCalculationMethod.values.firstWhere(
      (m) => m.storageKey == key,
      orElse: () => PrayerCalculationMethod.alJuaidi,
    );
  }

  static PrayerCalculationMethod forCountryCode(String code) {
    switch (code.toUpperCase()) {
      case 'YE':
        return PrayerCalculationMethod.alJuaidi;
      case 'SA':
      case 'BH':
      case 'OM':
        return PrayerCalculationMethod.ummAlQura;
      case 'AE':
        return PrayerCalculationMethod.dubai;
      case 'QA':
        return PrayerCalculationMethod.qatar;
      case 'KW':
        return PrayerCalculationMethod.kuwait;
      case 'EG':
      case 'SD':
      case 'LY':
      case 'PS':
      case 'SY':
      case 'LB':
        return PrayerCalculationMethod.egyptian;
      case 'JO':
        return PrayerCalculationMethod.jordan;
      case 'TR':
        return PrayerCalculationMethod.turkiye;
      case 'MA':
        return PrayerCalculationMethod.morocco;
      case 'DZ':
        return PrayerCalculationMethod.algerian;
      case 'TN':
        return PrayerCalculationMethod.tunisia;
      case 'PK':
      case 'IN':
      case 'BD':
        return PrayerCalculationMethod.karachi;
      case 'US':
      case 'CA':
        return PrayerCalculationMethod.northAmerica;
      case 'FR':
        return PrayerCalculationMethod.france;
      case 'MY':
      case 'SG':
        return PrayerCalculationMethod.singapore;
      case 'ID':
        return PrayerCalculationMethod.indonesian;
      default:
        return PrayerCalculationMethod.muslimWorldLeague;
    }
  }
}

/// المذهب الفقهي لحساب وقت العصر
enum PrayerMadhab {
  shafi('shafi', 'الجمهور (الشافعي / المالكي / الحنبلي)'),
  hanafi('hanafi', 'المذهب الحنفي');

  const PrayerMadhab(this.storageKey, this.arabicName);

  final String storageKey;
  final String arabicName;

  adhan.Madhab toAdhanMadhab() {
    switch (this) {
      case PrayerMadhab.shafi:
        return adhan.Madhab.shafi;
      case PrayerMadhab.hanafi:
        return adhan.Madhab.hanafi;
    }
  }

  static PrayerMadhab fromKey(String? key) {
    return PrayerMadhab.values.firstWhere(
      (m) => m.storageKey == key,
      orElse: () => PrayerMadhab.shafi,
    );
  }
}

/// بيانات المدينة أو الموقع الجغرافي
class CityLocation {
  const CityLocation({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.countryAr,
    required this.countryEn,
    required this.countryCode,
    required this.latitude,
    required this.longitude,
    required this.timezone,
    required this.defaultMethod,
    this.isGps = false,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String countryAr;
  final String countryEn;
  final String countryCode;
  final double latitude;
  final double longitude;
  final String timezone;
  final PrayerCalculationMethod defaultMethod;
  final bool isGps;

  String get displayLabel =>
      countryAr.isEmpty ? nameAr : '$nameAr، $countryAr';

  static const CityLocation defaultSanaa = CityLocation(
    id: 'ye_sanaa',
    nameAr: 'صنعاء',
    nameEn: "Sana'a",
    countryAr: 'اليمن',
    countryEn: 'Yemen',
    countryCode: 'YE',
    latitude: 15.3694,
    longitude: 44.1910,
    timezone: 'Asia/Aden',
    defaultMethod: PrayerCalculationMethod.alJuaidi,
  );

  factory CityLocation.fromJson(Map<String, dynamic> json) {
    return CityLocation(
      id: json['id'] as String? ?? 'custom',
      nameAr: json['nameAr'] as String? ?? 'صنعاء',
      nameEn: json['nameEn'] as String? ?? "Sana'a",
      countryAr: json['countryAr'] as String? ?? 'اليمن',
      countryEn: json['countryEn'] as String? ?? 'Yemen',
      countryCode: json['countryCode'] as String? ?? 'YE',
      latitude: (json['lat'] as num).toDouble(),
      longitude: (json['lng'] as num).toDouble(),
      timezone: json['timezone'] as String? ?? 'Asia/Aden',
      defaultMethod: PrayerCalculationMethod.fromKey(
        json['defaultMethod'] as String?,
      ),
      isGps: json['isGps'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameAr': nameAr,
        'nameEn': nameEn,
        'countryAr': countryAr,
        'countryEn': countryEn,
        'countryCode': countryCode,
        'lat': latitude,
        'lng': longitude,
        'timezone': timezone,
        'defaultMethod': defaultMethod.storageKey,
        'isGps': isGps,
      };
}

/// جدول مواقيت الصلاة ليوم واحد مع أوقات الليل الشرعية
class DailyPrayerSchedule {
  const DailyPrayerSchedule({
    required this.date,
    required this.location,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.middleOfTheNight,
    required this.lastThirdOfTheNight,
  });

  final DateTime date;
  final CityLocation location;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final DateTime middleOfTheNight;
  final DateTime lastThirdOfTheNight;

  DateTime timeFor(AppPrayer prayer) {
    switch (prayer) {
      case AppPrayer.fajr:
        return fajr;
      case AppPrayer.sunrise:
        return sunrise;
      case AppPrayer.dhuhr:
        return dhuhr;
      case AppPrayer.asr:
        return asr;
      case AppPrayer.maghrib:
        return maghrib;
      case AppPrayer.isha:
        return isha;
    }
  }

  List<({AppPrayer prayer, DateTime time})> get entries => [
        (prayer: AppPrayer.fajr, time: fajr),
        (prayer: AppPrayer.sunrise, time: sunrise),
        (prayer: AppPrayer.dhuhr, time: dhuhr),
        (prayer: AppPrayer.asr, time: asr),
        (prayer: AppPrayer.maghrib, time: maghrib),
        (prayer: AppPrayer.isha, time: isha),
      ];

  /// تحديد حالة السماء الحالية (لألوان المسجد والتدرج اللوني)
  DayPhase dayPhaseAt(DateTime now) {
    if (now.isBefore(fajr)) return DayPhase.isha;
    if (now.isBefore(sunrise)) return DayPhase.fajr;
    if (now.isBefore(dhuhr)) return DayPhase.sunrise;
    if (now.isBefore(asr)) return DayPhase.dhuhr;
    if (now.isBefore(maghrib)) return DayPhase.asr;
    if (now.isBefore(isha)) return DayPhase.maghrib;
    return DayPhase.isha;
  }

  /// حساب الحالة الحالية للعدّاد في الهيدر العلوي:
  /// خلال أول 15 دقيقة بعد دخول أي صلاة مفروضة يعرض "المغرب منذ 00:14:07"
  /// وبعدها يعرض العدّاد التنازلي للصلاة القادمة.
  ActivePrayerStatus statusAt(
    DateTime now,
    DailyPrayerSchedule tomorrowSchedule, {
    Duration elapsedWindow = const Duration(minutes: 15),
  }) {
    final phase = dayPhaseAt(now);

    // تحديد الصلاة القادمة
    AppPrayer nextPrayer = AppPrayer.fajr;
    DateTime nextTime = tomorrowSchedule.fajr;
    AppPrayer? justPassedPrayer;
    DateTime? justPassedTime;

    for (final entry in entries) {
      if (entry.time.isAfter(now)) {
        nextPrayer = entry.prayer;
        nextTime = entry.time;
        break;
      }
      if (entry.prayer.isObligatory) {
        justPassedPrayer = entry.prayer;
        justPassedTime = entry.time;
      }
    }

    if (justPassedPrayer != null && justPassedTime != null) {
      final elapsed = now.difference(justPassedTime);
      if (!elapsed.isNegative && elapsed <= elapsedWindow) {
        return ActivePrayerStatus(
          isElapsedWindow: true,
          headerPrayer: justPassedPrayer,
          nextPrayer: nextPrayer,
          duration: elapsed,
          dayPhase: phase,
        );
      }
    }

    final remaining = nextTime.difference(now);
    return ActivePrayerStatus(
      isElapsedWindow: false,
      headerPrayer: nextPrayer,
      nextPrayer: nextPrayer,
      duration: remaining.isNegative ? Duration.zero : remaining,
      dayPhase: phase,
    );
  }
}

class ActivePrayerStatus {
  const ActivePrayerStatus({
    required this.isElapsedWindow,
    required this.headerPrayer,
    required this.nextPrayer,
    required this.duration,
    required this.dayPhase,
  });

  final bool isElapsedWindow;
  final AppPrayer headerPrayer;
  final AppPrayer nextPrayer;
  final Duration duration;
  final DayPhase dayPhase;
}
