import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';
import 'package:islam/features/prayer_times/data/location_service.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';

final citiesRepositoryProvider = Provider<CitiesRepository>(
  (ref) => CitiesRepository(),
);

final locationServiceProvider = Provider<LocationService>(
  (ref) => LocationService(ref.watch(citiesRepositoryProvider)),
);

final prayerCalculatorProvider = Provider<PrayerCalculatorService>(
  (ref) => const PrayerCalculatorService(),
);

final hijriDateServiceProvider = Provider<HijriDateService>(
  (ref) => const HijriDateService(),
);

final citiesListProvider = FutureProvider<List<CityLocation>>((ref) async {
  return ref.watch(citiesRepositoryProvider).loadCities();
});

/// إزاحة اليوم المعروض في شريط التاريخ بالصفحة الرئيسية (0 = اليوم)
class SelectedDayOffsetNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void nextDay() => state = state + 1;
  void previousDay() => state = state - 1;
  void resetToToday() => state = 0;
}

final selectedDayOffsetProvider =
    NotifierProvider<SelectedDayOffsetNotifier, int>(
  SelectedDayOffsetNotifier.new,
);

/// نبضة زمنية كل ثانية لتحديث عدّاد الصلاة الحي في الهيدر العلوي
final liveClockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  await for (final now in Stream<DateTime>.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now(),
  )) {
    yield now;
  }
});

/// جدول مواقيت اليوم الحقيقي (للمقارنة والعدّاد الحي) — يتأثر فوراً بأي تحديث سحابي بالكيلوبايت
final todayScheduleProvider = Provider<DailyPrayerSchedule>((ref) {
  final settings = ref.watch(settingsProvider);
  final remoteConfig = ref.watch(remoteConfigProvider).config;
  final calculator = ref.watch(prayerCalculatorProvider);
  final cityNow = calculator.nowInLocation(settings.location);
  return calculator.calculate(
    date: cityNow,
    location: settings.location,
    method: settings.calculationMethod,
    madhab: settings.madhab,
    minuteAdjustments: settings.minuteAdjustments,
    remoteOverride: remoteConfig.resolvePrayerRule(
      method: settings.calculationMethod,
      location: settings.location,
    ),
  );
});

/// جدول مواقيت الغد (لعدّاد صلاة الفجر بعد دخول العشاء)
final tomorrowScheduleProvider = Provider<DailyPrayerSchedule>((ref) {
  final settings = ref.watch(settingsProvider);
  final remoteConfig = ref.watch(remoteConfigProvider).config;
  final calculator = ref.watch(prayerCalculatorProvider);
  final cityTomorrow =
      calculator.nowInLocation(settings.location).add(const Duration(days: 1));
  return calculator.calculate(
    date: cityTomorrow,
    location: settings.location,
    method: settings.calculationMethod,
    madhab: settings.madhab,
    minuteAdjustments: settings.minuteAdjustments,
    remoteOverride: remoteConfig.resolvePrayerRule(
      method: settings.calculationMethod,
      location: settings.location,
    ),
  );
});

/// جدول مواقيت اليوم المختار في شريط التاريخ (قد يكون اليوم أو أي يوم سابق/لاحق)
final selectedDayScheduleProvider = Provider<DailyPrayerSchedule>((ref) {
  final settings = ref.watch(settingsProvider);
  final remoteConfig = ref.watch(remoteConfigProvider).config;
  final calculator = ref.watch(prayerCalculatorProvider);
  final offset = ref.watch(selectedDayOffsetProvider);
  final cityNow = calculator.nowInLocation(settings.location);
  final target = DateTime(
    cityNow.year,
    cityNow.month,
    cityNow.day,
  ).add(Duration(days: offset));

  return calculator.calculate(
    date: target,
    location: settings.location,
    method: settings.calculationMethod,
    madhab: settings.madhab,
    minuteAdjustments: settings.minuteAdjustments,
    remoteOverride: remoteConfig.resolvePrayerRule(
      method: settings.calculationMethod,
      location: settings.location,
    ),
  );
});
