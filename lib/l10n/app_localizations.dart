import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ar')];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'إسلام'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك الإسلامي اليومي بدون إنترنت'**
  String get appTagline;

  /// No description provided for @tabHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get tabHome;

  /// No description provided for @tabQuran.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get tabQuran;

  /// No description provided for @tabAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get tabAdhkar;

  /// No description provided for @tabQibla.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get tabQibla;

  /// No description provided for @tabSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get tabSettings;

  /// No description provided for @prayerFajr.
  ///
  /// In ar, this message translates to:
  /// **'الفجر'**
  String get prayerFajr;

  /// No description provided for @prayerSunrise.
  ///
  /// In ar, this message translates to:
  /// **'الشروق'**
  String get prayerSunrise;

  /// No description provided for @prayerDhuhr.
  ///
  /// In ar, this message translates to:
  /// **'الظهر'**
  String get prayerDhuhr;

  /// No description provided for @prayerAsr.
  ///
  /// In ar, this message translates to:
  /// **'العصر'**
  String get prayerAsr;

  /// No description provided for @prayerMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'المغرب'**
  String get prayerMaghrib;

  /// No description provided for @prayerIsha.
  ///
  /// In ar, this message translates to:
  /// **'العشاء'**
  String get prayerIsha;

  /// No description provided for @midnight.
  ///
  /// In ar, this message translates to:
  /// **'منتصف الليل'**
  String get midnight;

  /// No description provided for @lastThird.
  ///
  /// In ar, this message translates to:
  /// **'الثلث الأخير'**
  String get lastThird;

  /// No description provided for @timeRemainingFor.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي لصلاة {prayer}'**
  String timeRemainingFor(String prayer);

  /// No description provided for @timeElapsedSince.
  ///
  /// In ar, this message translates to:
  /// **'{prayer} منذ'**
  String timeElapsedSince(String prayer);

  /// No description provided for @daysUntilRamadan.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوماً متبقياً على رمضان'**
  String daysUntilRamadan(String days);

  /// No description provided for @todayInRamadan.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} من شهر رمضان المبارك'**
  String todayInRamadan(String day);

  /// No description provided for @ramadanTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'غداً بإذن الله أول أيام شهر رمضان'**
  String get ramadanTomorrow;

  /// No description provided for @followProgress.
  ///
  /// In ar, this message translates to:
  /// **'تابع تطورك'**
  String get followProgress;

  /// No description provided for @streakDialogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سلسلة تفاعلك اليومي'**
  String get streakDialogTitle;

  /// No description provided for @streakCurrentDays.
  ///
  /// In ar, this message translates to:
  /// **'حافظت على فتح التطبيق {count} أيام متتالية'**
  String streakCurrentDays(String count);

  /// No description provided for @streakSingleDay.
  ///
  /// In ar, this message translates to:
  /// **'بداية مباركة! يومك الأول في السلسلة الأسبوعية'**
  String get streakSingleDay;

  /// No description provided for @streakCompletedWeek.
  ///
  /// In ar, this message translates to:
  /// **'ما شاء الله! أتممت دورة 7 أيام كاملة'**
  String get streakCompletedWeek;

  /// No description provided for @streakPhase5Note.
  ///
  /// In ar, this message translates to:
  /// **'في المرحلة الخامسة سيتم توسعة هذا الشريط ليشمل صفحة «طاعاتك» لمتابعة الصلوات والأذكار والورد اليومي.'**
  String get streakPhase5Note;

  /// No description provided for @today.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get today;

  /// No description provided for @sharePrayerTimes.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة مواقيت الصلاة'**
  String get sharePrayerTimes;

  /// No description provided for @servicesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات الإسلامية'**
  String get servicesTitle;

  /// No description provided for @comingSoon.
  ///
  /// In ar, this message translates to:
  /// **'قريباً'**
  String get comingSoon;

  /// No description provided for @comingSoonInPhase.
  ///
  /// In ar, this message translates to:
  /// **'ستتوفر هذه الخدمة في {phase} بإذن الله.'**
  String comingSoonInPhase(String phase);

  /// No description provided for @phase2Label.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة الثانية'**
  String get phase2Label;

  /// No description provided for @phase3Label.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة الثالثة'**
  String get phase3Label;

  /// No description provided for @phase4Label.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة الرابعة'**
  String get phase4Label;

  /// No description provided for @phase5Label.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة الخامسة'**
  String get phase5Label;

  /// No description provided for @serviceQuran.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get serviceQuran;

  /// No description provided for @serviceAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get serviceAdhkar;

  /// No description provided for @serviceTasbih.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get serviceTasbih;

  /// No description provided for @serviceQibla.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get serviceQibla;

  /// No description provided for @serviceCalendar.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get serviceCalendar;

  /// No description provided for @serviceKhatmah.
  ///
  /// In ar, this message translates to:
  /// **'الختمة'**
  String get serviceKhatmah;

  /// No description provided for @serviceDuas.
  ///
  /// In ar, this message translates to:
  /// **'الدعاء'**
  String get serviceDuas;

  /// No description provided for @serviceZakat.
  ///
  /// In ar, this message translates to:
  /// **'الزكاة'**
  String get serviceZakat;

  /// No description provided for @serviceTaatak.
  ///
  /// In ar, this message translates to:
  /// **'طاعاتك'**
  String get serviceTaatak;

  /// No description provided for @serviceTraveler.
  ///
  /// In ar, this message translates to:
  /// **'المسافر'**
  String get serviceTraveler;

  /// No description provided for @serviceNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الأذان'**
  String get serviceNotifications;

  /// No description provided for @serviceSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get serviceSettings;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً بك في إسلام'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت صلاة دقيقة، أذان في وقته، وتقويم هجري — يعمل محلياً بالكامل بدون إنترنت وبدون إعلانات.'**
  String get onboardingWelcomeSubtitle;

  /// No description provided for @onboardingStep1Title.
  ///
  /// In ar, this message translates to:
  /// **'حدّد موقعك لمواقيت دقيقة'**
  String get onboardingStep1Title;

  /// No description provided for @onboardingStep1Desc.
  ///
  /// In ar, this message translates to:
  /// **'نستخدم موقعك محلياً فقط داخل هاتفك لحساب أوقات الصلاة بدقة ولا نشاركه مع أي جهة.'**
  String get onboardingStep1Desc;

  /// No description provided for @detectLocationGps.
  ///
  /// In ar, this message translates to:
  /// **'تحديد موقعي تلقائياً (GPS)'**
  String get detectLocationGps;

  /// No description provided for @chooseCityManually.
  ///
  /// In ar, this message translates to:
  /// **'اختيار المدينة يدوياً'**
  String get chooseCityManually;

  /// No description provided for @detectingLocation.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحديد موقعك...'**
  String get detectingLocation;

  /// No description provided for @locationSelected.
  ///
  /// In ar, this message translates to:
  /// **'الموقع المختار: {city}'**
  String locationSelected(String city);

  /// No description provided for @onboardingStep2Title.
  ///
  /// In ar, this message translates to:
  /// **'فعّل تنبيهات الأذان'**
  String get onboardingStep2Title;

  /// No description provided for @onboardingStep2Desc.
  ///
  /// In ar, this message translates to:
  /// **'اسمح للتطبيق بإرسال إشعارات دقيقة عند دخول وقت كل صلاة حتى عندما يكون التطبيق مغلقاً.'**
  String get onboardingStep2Desc;

  /// No description provided for @enableNotifications.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الأذان والتنبيهات'**
  String get enableNotifications;

  /// No description provided for @notificationsEnabled.
  ///
  /// In ar, this message translates to:
  /// **'تم تفعيل التنبيهات بنجاح'**
  String get notificationsEnabled;

  /// No description provided for @next.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get next;

  /// No description provided for @startApp.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الاستخدام'**
  String get startApp;

  /// No description provided for @skipForNow.
  ///
  /// In ar, this message translates to:
  /// **'تخطي الآن'**
  String get skipForNow;

  /// No description provided for @selectCity.
  ///
  /// In ar, this message translates to:
  /// **'اختر مدينتك'**
  String get selectCity;

  /// No description provided for @searchCityHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم المدينة أو الدولة...'**
  String get searchCityHint;

  /// No description provided for @useCurrentLocation.
  ///
  /// In ar, this message translates to:
  /// **'استخدام موقعي الحالي (GPS)'**
  String get useCurrentLocation;

  /// No description provided for @noCitiesFound.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على مدينة مطابقة'**
  String get noCitiesFound;

  /// No description provided for @settingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsTitle;

  /// No description provided for @sectionLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع والمدينة'**
  String get sectionLocation;

  /// No description provided for @currentCity.
  ///
  /// In ar, this message translates to:
  /// **'المدينة الحالية'**
  String get currentCity;

  /// No description provided for @refreshGps.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الموقع عبر GPS'**
  String get refreshGps;

  /// No description provided for @changeCity.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المدينة يدوياً'**
  String get changeCity;

  /// No description provided for @sectionCalculation.
  ///
  /// In ar, this message translates to:
  /// **'حساب أوقات الصلاة والتقويم'**
  String get sectionCalculation;

  /// No description provided for @calculationMethod.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الحساب'**
  String get calculationMethod;

  /// No description provided for @madhabLabel.
  ///
  /// In ar, this message translates to:
  /// **'مذهب حساب العصر'**
  String get madhabLabel;

  /// No description provided for @madhabShafi.
  ///
  /// In ar, this message translates to:
  /// **'الجمهور (الشافعي، المالكي، الحنبلي)'**
  String get madhabShafi;

  /// No description provided for @madhabHanafi.
  ///
  /// In ar, this message translates to:
  /// **'المذهب الحنفي'**
  String get madhabHanafi;

  /// No description provided for @minuteAdjustments.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الدقائق لكل صلاة'**
  String get minuteAdjustments;

  /// No description provided for @hijriAdjustment.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح التاريخ الهجري'**
  String get hijriAdjustment;

  /// No description provided for @daysOffset.
  ///
  /// In ar, this message translates to:
  /// **'{offset} يوم'**
  String daysOffset(String offset);

  /// No description provided for @sectionNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الأذان والتنبيهات'**
  String get sectionNotifications;

  /// No description provided for @prayerAlertsPerPrayer.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات كل صلاة'**
  String get prayerAlertsPerPrayer;

  /// No description provided for @prePrayerReminder.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه قبل الصلاة'**
  String get prePrayerReminder;

  /// No description provided for @prePrayerOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get prePrayerOff;

  /// No description provided for @prePrayerMinutes.
  ///
  /// In ar, this message translates to:
  /// **'قبل {minutes} دقيقة'**
  String prePrayerMinutes(String minutes);

  /// No description provided for @testNotification.
  ///
  /// In ar, this message translates to:
  /// **'تجربة التنبيه الآن'**
  String get testNotification;

  /// No description provided for @testNotificationSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال تنبيه تجريبي بنجاح'**
  String get testNotificationSent;

  /// No description provided for @batteryOptimizationTitle.
  ///
  /// In ar, this message translates to:
  /// **'ضمان عمل الأذان بالخلفية'**
  String get batteryOptimizationTitle;

  /// No description provided for @batteryOptimizationDesc.
  ///
  /// In ar, this message translates to:
  /// **'لضمان وصول الأذان في وقته الدقيق عند إغلاق الشاشة، استثنِ التطبيق من وضع توفير البطارية في إعدادات هاتفك.'**
  String get batteryOptimizationDesc;

  /// No description provided for @openAppSettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات التطبيق'**
  String get openAppSettings;

  /// No description provided for @alertModeAdhan.
  ///
  /// In ar, this message translates to:
  /// **'أذان كامل'**
  String get alertModeAdhan;

  /// No description provided for @alertModeTakbir.
  ///
  /// In ar, this message translates to:
  /// **'تكبيرة'**
  String get alertModeTakbir;

  /// No description provided for @alertModeGentle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه لطيف'**
  String get alertModeGentle;

  /// No description provided for @alertModeSilent.
  ///
  /// In ar, this message translates to:
  /// **'صامت'**
  String get alertModeSilent;

  /// No description provided for @sectionAppearance.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والعرض'**
  String get sectionAppearance;

  /// No description provided for @themeModeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مظهر التطبيق'**
  String get themeModeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي (النظام)'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ar, this message translates to:
  /// **'الوضع النهاري'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get themeDark;

  /// No description provided for @use24HourFormat.
  ///
  /// In ar, this message translates to:
  /// **'نظام 24 ساعة'**
  String get use24HourFormat;

  /// No description provided for @useArabicDigits.
  ///
  /// In ar, this message translates to:
  /// **'استخدام الأرقام الهندية (٠١٢٣)'**
  String get useArabicDigits;

  /// No description provided for @sectionAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن التطبيق'**
  String get sectionAbout;

  /// No description provided for @appVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار'**
  String get appVersion;

  /// No description provided for @offlineNotice.
  ///
  /// In ar, this message translates to:
  /// **'يعمل 100% محلياً بدون إنترنت وبدون إعلانات'**
  String get offlineNotice;

  /// No description provided for @resetAdjustments.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط التصحيحات'**
  String get resetAdjustments;

  /// No description provided for @close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @done.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get done;

  /// No description provided for @stopAdhan.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get stopAdhan;

  /// No description provided for @prayerTimeArrived.
  ///
  /// In ar, this message translates to:
  /// **'حان الآن موعد صلاة {prayer}'**
  String prayerTimeArrived(String prayer);

  /// No description provided for @prayerTimeSoon.
  ///
  /// In ar, this message translates to:
  /// **'اقترب موعد صلاة {prayer} (بعد {minutes} دقيقة)'**
  String prayerTimeSoon(String prayer, String minutes);

  /// No description provided for @quranTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصحف الشريف'**
  String get quranTitle;

  /// No description provided for @quranSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن آية أو اسم سورة...'**
  String get quranSearchHint;

  /// No description provided for @quranTabSurahs.
  ///
  /// In ar, this message translates to:
  /// **'السور'**
  String get quranTabSurahs;

  /// No description provided for @quranTabJuz.
  ///
  /// In ar, this message translates to:
  /// **'الأجزاء'**
  String get quranTabJuz;

  /// No description provided for @quranTabBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'العلامات'**
  String get quranTabBookmarks;

  /// No description provided for @continueReading.
  ///
  /// In ar, this message translates to:
  /// **'أكمل القراءة'**
  String get continueReading;

  /// No description provided for @startReadingQuran.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ قراءة المصحف'**
  String get startReadingQuran;

  /// No description provided for @surahCountAyahs.
  ///
  /// In ar, this message translates to:
  /// **'{count} آية'**
  String surahCountAyahs(String count);

  /// No description provided for @revelationMeccan.
  ///
  /// In ar, this message translates to:
  /// **'مكية'**
  String get revelationMeccan;

  /// No description provided for @revelationMedinan.
  ///
  /// In ar, this message translates to:
  /// **'مدنية'**
  String get revelationMedinan;

  /// No description provided for @juzNumber.
  ///
  /// In ar, this message translates to:
  /// **'الجزء {number}'**
  String juzNumber(String number);

  /// No description provided for @pageNumber.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page}'**
  String pageNumber(String page);

  /// No description provided for @ayahNumberLabel.
  ///
  /// In ar, this message translates to:
  /// **'الآية {number}'**
  String ayahNumberLabel(String number);

  /// No description provided for @noBookmarksYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد علامات مرجعية بعد.\nاضغط على أي آية أثناء القراءة لحفظها هنا.'**
  String get noBookmarksYet;

  /// No description provided for @noSearchResults.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على آيات مطابقة لبحثك'**
  String get noSearchResults;

  /// No description provided for @readingModePaged.
  ///
  /// In ar, this message translates to:
  /// **'صفحات (604)'**
  String get readingModePaged;

  /// No description provided for @readingModeContinuous.
  ///
  /// In ar, this message translates to:
  /// **'قراءة متصلة'**
  String get readingModeContinuous;

  /// No description provided for @mushafThemeSepia.
  ///
  /// In ar, this message translates to:
  /// **'ورقي دافئ'**
  String get mushafThemeSepia;

  /// No description provided for @mushafThemeLight.
  ///
  /// In ar, this message translates to:
  /// **'نهاري'**
  String get mushafThemeLight;

  /// No description provided for @mushafThemeDark.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get mushafThemeDark;

  /// No description provided for @fontSizeLabel.
  ///
  /// In ar, this message translates to:
  /// **'حجم الخط'**
  String get fontSizeLabel;

  /// No description provided for @hifzModeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة الحفظ'**
  String get hifzModeLabel;

  /// No description provided for @hifzModeHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي آية لإظهارها'**
  String get hifzModeHint;

  /// No description provided for @autoScrollLabel.
  ///
  /// In ar, this message translates to:
  /// **'النزول التلقائي'**
  String get autoScrollLabel;

  /// No description provided for @autoScrollSpeed.
  ///
  /// In ar, this message translates to:
  /// **'السرعة'**
  String get autoScrollSpeed;

  /// No description provided for @tafsirIbnKathir.
  ///
  /// In ar, this message translates to:
  /// **'ابن كثير (مختصر)'**
  String get tafsirIbnKathir;

  /// No description provided for @tafsirMuyassar.
  ///
  /// In ar, this message translates to:
  /// **'التفسير الميسّر'**
  String get tafsirMuyassar;

  /// No description provided for @copyWithTashkeel.
  ///
  /// In ar, this message translates to:
  /// **'نسخ بالتشكيل'**
  String get copyWithTashkeel;

  /// No description provided for @copyWithoutTashkeel.
  ///
  /// In ar, this message translates to:
  /// **'نسخ بدون تشكيل'**
  String get copyWithoutTashkeel;

  /// No description provided for @shareAsText.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة نص'**
  String get shareAsText;

  /// No description provided for @shareAsImageCard.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة كصورة'**
  String get shareAsImageCard;

  /// No description provided for @bookmarkAyah.
  ///
  /// In ar, this message translates to:
  /// **'حفظ علامة'**
  String get bookmarkAyah;

  /// No description provided for @removeBookmark.
  ///
  /// In ar, this message translates to:
  /// **'إزالة العلامة'**
  String get removeBookmark;

  /// No description provided for @copiedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ بنجاح'**
  String get copiedSuccess;

  /// No description provided for @bookmarkSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ العلامة المرجعية'**
  String get bookmarkSaved;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تمت إزالة العلامة المرجعية'**
  String get bookmarkRemoved;

  /// No description provided for @sajdahMark.
  ///
  /// In ar, this message translates to:
  /// **'موضع سجدة'**
  String get sajdahMark;

  /// No description provided for @khatmahTitle.
  ///
  /// In ar, this message translates to:
  /// **'الختمة الذكية'**
  String get khatmahTitle;

  /// No description provided for @khatmahEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ ختمتك المباركة الآن'**
  String get khatmahEmptyTitle;

  /// No description provided for @khatmahEmptyDesc.
  ///
  /// In ar, this message translates to:
  /// **'اختر المدة المناسبة لك وسنقسّم المصحف تلقائياً إلى أوراد يومية ميسّرة مرتبطة بالصلوات الخمس.'**
  String get khatmahEmptyDesc;

  /// No description provided for @khatmahCreateBtn.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء ختمة جديدة'**
  String get khatmahCreateBtn;

  /// No description provided for @khatmahDuration15.
  ///
  /// In ar, this message translates to:
  /// **'15 يوماً (مكثفة)'**
  String get khatmahDuration15;

  /// No description provided for @khatmahDuration30.
  ///
  /// In ar, this message translates to:
  /// **'30 يوماً (شهرية)'**
  String get khatmahDuration30;

  /// No description provided for @khatmahDuration60.
  ///
  /// In ar, this message translates to:
  /// **'60 يوماً (ميسّرة)'**
  String get khatmahDuration60;

  /// No description provided for @khatmahDurationCustom.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص المدة'**
  String get khatmahDurationCustom;

  /// No description provided for @khatmahTodayWird.
  ///
  /// In ar, this message translates to:
  /// **'ورد اليوم'**
  String get khatmahTodayWird;

  /// No description provided for @khatmahReadWirdNow.
  ///
  /// In ar, this message translates to:
  /// **'اقرأ ورد اليوم الآن'**
  String get khatmahReadWirdNow;

  /// No description provided for @khatmahMarkDone.
  ///
  /// In ar, this message translates to:
  /// **'أتممت ورد اليوم'**
  String get khatmahMarkDone;

  /// No description provided for @khatmahPagesPerPrayer.
  ///
  /// In ar, this message translates to:
  /// **'{pages} صفحات بعد كل صلاة'**
  String khatmahPagesPerPrayer(String pages);

  /// No description provided for @khatmahReminderLabel.
  ///
  /// In ar, this message translates to:
  /// **'تذكير يومي بورد الختمة'**
  String get khatmahReminderLabel;

  /// No description provided for @khatmahCompletedTitle.
  ///
  /// In ar, this message translates to:
  /// **'مبارك! أتممت ختمة القرآن الكريم'**
  String get khatmahCompletedTitle;

  /// No description provided for @khatmahCompletedDesc.
  ///
  /// In ar, this message translates to:
  /// **'تقبّل الله منك وجعل القرآن ربيع قلبك ونور صدرك.'**
  String get khatmahCompletedDesc;

  /// No description provided for @khatmahRestart.
  ///
  /// In ar, this message translates to:
  /// **'بدء ختمة جديدة'**
  String get khatmahRestart;

  /// No description provided for @developerCreditLabel.
  ///
  /// In ar, this message translates to:
  /// **'تطوير'**
  String get developerCreditLabel;

  /// No description provided for @adhkarTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار المنوّعة'**
  String get adhkarTitle;

  /// No description provided for @adhkarSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في الأذكار وحصن المسلم والأدعية...'**
  String get adhkarSearchHint;

  /// No description provided for @adhkarWirdTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورد الأذكار اليومي'**
  String get adhkarWirdTitle;

  /// No description provided for @adhkarSetGoal.
  ///
  /// In ar, this message translates to:
  /// **'تحديد ورد الذكر'**
  String get adhkarSetGoal;

  /// No description provided for @adhkarMorning.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح'**
  String get adhkarMorning;

  /// No description provided for @adhkarEvening.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء'**
  String get adhkarEvening;

  /// No description provided for @adhkarSleep.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم'**
  String get adhkarSleep;

  /// No description provided for @adhkarWakeup.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الاستيقاظ'**
  String get adhkarWakeup;

  /// No description provided for @adhkarAfterPrayer.
  ///
  /// In ar, this message translates to:
  /// **'أذكار بعد الصلاة'**
  String get adhkarAfterPrayer;

  /// No description provided for @adhkarKunooz.
  ///
  /// In ar, this message translates to:
  /// **'كنوز من الذكر'**
  String get adhkarKunooz;

  /// No description provided for @adhkarHisn.
  ///
  /// In ar, this message translates to:
  /// **'حصن المسلم'**
  String get adhkarHisn;

  /// No description provided for @adhkarFullMode.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار الكاملة'**
  String get adhkarFullMode;

  /// No description provided for @adhkarConciseMode.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار المختصرة'**
  String get adhkarConciseMode;

  /// No description provided for @adhkarShowEvidence.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الدليل'**
  String get adhkarShowEvidence;

  /// No description provided for @adhkarHideEvidence.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء الدليل'**
  String get adhkarHideEvidence;

  /// No description provided for @adhkarCardsView.
  ///
  /// In ar, this message translates to:
  /// **'بطاقات'**
  String get adhkarCardsView;

  /// No description provided for @adhkarVerticalView.
  ///
  /// In ar, this message translates to:
  /// **'قائمة رأسية'**
  String get adhkarVerticalView;

  /// No description provided for @adhkarRepeatCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد مرات الذكر'**
  String get adhkarRepeatCount;

  /// No description provided for @adhkarTotalProgress.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الأذكار'**
  String get adhkarTotalProgress;

  /// No description provided for @adhkarCompletedMsg.
  ///
  /// In ar, this message translates to:
  /// **'ما شاء الله! أتممت قراءة هذا القسم بالكامل'**
  String get adhkarCompletedMsg;

  /// No description provided for @adhkarAddCustom.
  ///
  /// In ar, this message translates to:
  /// **'إضافة ذكر خاص'**
  String get adhkarAddCustom;

  /// No description provided for @adhkarRemindersTitle.
  ///
  /// In ar, this message translates to:
  /// **'تذكيرات الأذكار الذكية'**
  String get adhkarRemindersTitle;

  /// No description provided for @adhkarLinkPrayer.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي بعد الصلاة بـ 15 دقيقة'**
  String get adhkarLinkPrayer;

  /// No description provided for @adhkarCustomTime.
  ///
  /// In ar, this message translates to:
  /// **'وقت مخصص'**
  String get adhkarCustomTime;

  /// No description provided for @tasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'السبحة الإلكترونية'**
  String get tasbihTitle;

  /// No description provided for @tasbihModeBeads.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get tasbihModeBeads;

  /// No description provided for @tasbihModeCounter.
  ///
  /// In ar, this message translates to:
  /// **'العدّاد'**
  String get tasbihModeCounter;

  /// No description provided for @tasbihVirtue.
  ///
  /// In ar, this message translates to:
  /// **'فضل الذكر'**
  String get tasbihVirtue;

  /// No description provided for @tasbihReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة'**
  String get tasbihReset;

  /// No description provided for @tasbihTodayTotal.
  ///
  /// In ar, this message translates to:
  /// **'تسبيح اليوم'**
  String get tasbihTodayTotal;

  /// No description provided for @tasbihLifetimeTotal.
  ///
  /// In ar, this message translates to:
  /// **'المجموع الكلي'**
  String get tasbihLifetimeTotal;

  /// No description provided for @tasbihAddCustom.
  ///
  /// In ar, this message translates to:
  /// **'إضافة تسبيح مخصص'**
  String get tasbihAddCustom;

  /// No description provided for @tasbihTargetLabel.
  ///
  /// In ar, this message translates to:
  /// **'الهدف'**
  String get tasbihTargetLabel;

  /// No description provided for @duasTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأدعية المأثورة'**
  String get duasTitle;

  /// No description provided for @duasTabQuranic.
  ///
  /// In ar, this message translates to:
  /// **'قرآنية'**
  String get duasTabQuranic;

  /// No description provided for @duasTabProphets.
  ///
  /// In ar, this message translates to:
  /// **'الأنبياء'**
  String get duasTabProphets;

  /// No description provided for @duasTabProphetic.
  ///
  /// In ar, this message translates to:
  /// **'نبوية'**
  String get duasTabProphetic;

  /// No description provided for @duasTabMine.
  ///
  /// In ar, this message translates to:
  /// **'أدعيتي'**
  String get duasTabMine;

  /// No description provided for @duasAddMine.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دعاء خاص'**
  String get duasAddMine;

  /// No description provided for @qiblaTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القبلة'**
  String get qiblaTitle;

  /// No description provided for @qiblaAligned.
  ///
  /// In ar, this message translates to:
  /// **'أنت تواجه القبلة الآن'**
  String get qiblaAligned;

  /// No description provided for @qiblaTurnRight.
  ///
  /// In ar, this message translates to:
  /// **'استدر يميناً نحو القبلة'**
  String get qiblaTurnRight;

  /// No description provided for @qiblaTurnLeft.
  ///
  /// In ar, this message translates to:
  /// **'استدر يساراً نحو القبلة'**
  String get qiblaTurnLeft;

  /// No description provided for @qiblaAngleLabel.
  ///
  /// In ar, this message translates to:
  /// **'زاوية القبلة'**
  String get qiblaAngleLabel;

  /// No description provided for @qiblaDistanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المسافة لمكة'**
  String get qiblaDistanceLabel;

  /// No description provided for @qiblaCalibrate.
  ///
  /// In ar, this message translates to:
  /// **'معايرة البوصلة'**
  String get qiblaCalibrate;

  /// No description provided for @qiblaNoSensorTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مستشعر بوصلة في هذا الهاتف'**
  String get qiblaNoSensorTitle;

  /// No description provided for @qiblaNoSensorDesc.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تحديد اتجاه القبلة باستخدام الزاوية الدقيقة نسبة للشمال الموضحة أعلاه.'**
  String get qiblaNoSensorDesc;

  /// No description provided for @calendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقويم الهجري والمناسبات'**
  String get calendarTitle;

  /// No description provided for @calendarTabMonthly.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get calendarTabMonthly;

  /// No description provided for @calendarTabOccasions.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات'**
  String get calendarTabOccasions;

  /// No description provided for @calendarTabConverter.
  ///
  /// In ar, this message translates to:
  /// **'المحوّل'**
  String get calendarTabConverter;

  /// No description provided for @calendarWhiteDays.
  ///
  /// In ar, this message translates to:
  /// **'الأيام البيض'**
  String get calendarWhiteDays;

  /// No description provided for @zakatTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة الزكاة'**
  String get zakatTitle;

  /// No description provided for @zakatEligible.
  ///
  /// In ar, this message translates to:
  /// **'بلغ مالك النصاب — الزكاة واجبة'**
  String get zakatEligible;

  /// No description provided for @zakatNotEligible.
  ///
  /// In ar, this message translates to:
  /// **'لم يبلغ مالك النصاب بعد'**
  String get zakatNotEligible;

  /// No description provided for @zakatDueLabel.
  ///
  /// In ar, this message translates to:
  /// **'مقدار الزكاة الواجبة (2.5%)'**
  String get zakatDueLabel;

  /// No description provided for @taatakTitle.
  ///
  /// In ar, this message translates to:
  /// **'طاعاتك اليومية'**
  String get taatakTitle;

  /// No description provided for @taatakWeeklyChart.
  ///
  /// In ar, this message translates to:
  /// **'إنجازك خلال آخر 7 أيام'**
  String get taatakWeeklyChart;

  /// No description provided for @travelerTitle.
  ///
  /// In ar, this message translates to:
  /// **'خدمة المسافر'**
  String get travelerTitle;

  /// No description provided for @travelerModeActive.
  ///
  /// In ar, this message translates to:
  /// **'وضع المسافر مفعّل'**
  String get travelerModeActive;

  /// No description provided for @travelerModeInactive.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل وضع المسافر'**
  String get travelerModeInactive;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
