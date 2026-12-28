// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'إسلام';

  @override
  String get appTagline => 'رفيقك الإسلامي اليومي بدون إنترنت';

  @override
  String get tabHome => 'الرئيسية';

  @override
  String get tabQuran => 'المصحف';

  @override
  String get tabAdhkar => 'الأذكار';

  @override
  String get tabQibla => 'القبلة';

  @override
  String get tabSettings => 'الإعدادات';

  @override
  String get prayerFajr => 'الفجر';

  @override
  String get prayerSunrise => 'الشروق';

  @override
  String get prayerDhuhr => 'الظهر';

  @override
  String get prayerAsr => 'العصر';

  @override
  String get prayerMaghrib => 'المغرب';

  @override
  String get prayerIsha => 'العشاء';

  @override
  String get midnight => 'منتصف الليل';

  @override
  String get lastThird => 'الثلث الأخير';

  @override
  String timeRemainingFor(String prayer) {
    return 'المتبقي لصلاة $prayer';
  }

  @override
  String timeElapsedSince(String prayer) {
    return '$prayer منذ';
  }

  @override
  String daysUntilRamadan(String days) {
    return '$days يوماً متبقياً على رمضان';
  }

  @override
  String todayInRamadan(String day) {
    return 'اليوم $day من شهر رمضان المبارك';
  }

  @override
  String get ramadanTomorrow => 'غداً بإذن الله أول أيام شهر رمضان';

  @override
  String get followProgress => 'تابع تطورك';

  @override
  String get streakDialogTitle => 'سلسلة تفاعلك اليومي';

  @override
  String streakCurrentDays(String count) {
    return 'حافظت على فتح التطبيق $count أيام متتالية';
  }

  @override
  String get streakSingleDay => 'بداية مباركة! يومك الأول في السلسلة الأسبوعية';

  @override
  String get streakCompletedWeek => 'ما شاء الله! أتممت دورة 7 أيام كاملة';

  @override
  String get streakPhase5Note =>
      'في المرحلة الخامسة سيتم توسعة هذا الشريط ليشمل صفحة «طاعاتك» لمتابعة الصلوات والأذكار والورد اليومي.';

  @override
  String get today => 'اليوم';

  @override
  String get sharePrayerTimes => 'مشاركة مواقيت الصلاة';

  @override
  String get servicesTitle => 'الخدمات الإسلامية';

  @override
  String get comingSoon => 'قريباً';

  @override
  String comingSoonInPhase(String phase) {
    return 'ستتوفر هذه الخدمة في $phase بإذن الله.';
  }

  @override
  String get phase2Label => 'المرحلة الثانية';

  @override
  String get phase3Label => 'المرحلة الثالثة';

  @override
  String get phase4Label => 'المرحلة الرابعة';

  @override
  String get phase5Label => 'المرحلة الخامسة';

  @override
  String get serviceQuran => 'المصحف';

  @override
  String get serviceAdhkar => 'الأذكار';

  @override
  String get serviceTasbih => 'السبحة';

  @override
  String get serviceQibla => 'القبلة';

  @override
  String get serviceCalendar => 'التقويم';

  @override
  String get serviceKhatmah => 'الختمة';

  @override
  String get serviceDuas => 'الدعاء';

  @override
  String get serviceZakat => 'الزكاة';

  @override
  String get serviceTaatak => 'طاعاتك';

  @override
  String get serviceTraveler => 'المسافر';

  @override
  String get serviceNotifications => 'الأذان';

  @override
  String get serviceSettings => 'الإعدادات';

  @override
  String get onboardingWelcomeTitle => 'مرحباً بك في إسلام';

  @override
  String get onboardingWelcomeSubtitle =>
      'مواقيت صلاة دقيقة، أذان في وقته، وتقويم هجري — يعمل محلياً بالكامل بدون إنترنت وبدون إعلانات.';

  @override
  String get onboardingStep1Title => 'حدّد موقعك لمواقيت دقيقة';

  @override
  String get onboardingStep1Desc =>
      'نستخدم موقعك محلياً فقط داخل هاتفك لحساب أوقات الصلاة بدقة ولا نشاركه مع أي جهة.';

  @override
  String get detectLocationGps => 'تحديد موقعي تلقائياً (GPS)';

  @override
  String get chooseCityManually => 'اختيار المدينة يدوياً';

  @override
  String get detectingLocation => 'جاري تحديد موقعك...';

  @override
  String locationSelected(String city) {
    return 'الموقع المختار: $city';
  }

  @override
  String get onboardingStep2Title => 'فعّل تنبيهات الأذان';

  @override
  String get onboardingStep2Desc =>
      'اسمح للتطبيق بإرسال إشعارات دقيقة عند دخول وقت كل صلاة حتى عندما يكون التطبيق مغلقاً.';

  @override
  String get enableNotifications => 'تفعيل الأذان والتنبيهات';

  @override
  String get notificationsEnabled => 'تم تفعيل التنبيهات بنجاح';

  @override
  String get next => 'التالي';

  @override
  String get startApp => 'ابدأ الاستخدام';

  @override
  String get skipForNow => 'تخطي الآن';

  @override
  String get selectCity => 'اختر مدينتك';

  @override
  String get searchCityHint => 'ابحث باسم المدينة أو الدولة...';

  @override
  String get useCurrentLocation => 'استخدام موقعي الحالي (GPS)';

  @override
  String get noCitiesFound => 'لم يتم العثور على مدينة مطابقة';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get sectionLocation => 'الموقع والمدينة';

  @override
  String get currentCity => 'المدينة الحالية';

  @override
  String get refreshGps => 'تحديث الموقع عبر GPS';

  @override
  String get changeCity => 'تغيير المدينة يدوياً';

  @override
  String get sectionCalculation => 'حساب أوقات الصلاة والتقويم';

  @override
  String get calculationMethod => 'طريقة الحساب';

  @override
  String get madhabLabel => 'مذهب حساب العصر';

  @override
  String get madhabShafi => 'الجمهور (الشافعي، المالكي، الحنبلي)';

  @override
  String get madhabHanafi => 'المذهب الحنفي';

  @override
  String get minuteAdjustments => 'تعديل الدقائق لكل صلاة';

  @override
  String get hijriAdjustment => 'تصحيح التاريخ الهجري';

  @override
  String daysOffset(String offset) {
    return '$offset يوم';
  }

  @override
  String get sectionNotifications => 'الأذان والتنبيهات';

  @override
  String get prayerAlertsPerPrayer => 'تنبيهات كل صلاة';

  @override
  String get prePrayerReminder => 'تنبيه قبل الصلاة';

  @override
  String get prePrayerOff => 'إيقاف';

  @override
  String prePrayerMinutes(String minutes) {
    return 'قبل $minutes دقيقة';
  }

  @override
  String get testNotification => 'تجربة التنبيه الآن';

  @override
  String get testNotificationSent => 'تم إرسال تنبيه تجريبي بنجاح';

  @override
  String get batteryOptimizationTitle => 'ضمان عمل الأذان بالخلفية';

  @override
  String get batteryOptimizationDesc =>
      'لضمان وصول الأذان في وقته الدقيق عند إغلاق الشاشة، استثنِ التطبيق من وضع توفير البطارية في إعدادات هاتفك.';

  @override
  String get openAppSettings => 'إعدادات التطبيق';

  @override
  String get alertModeAdhan => 'أذان كامل';

  @override
  String get alertModeTakbir => 'تكبيرة';

  @override
  String get alertModeGentle => 'تنبيه لطيف';

  @override
  String get alertModeSilent => 'صامت';

  @override
  String get sectionAppearance => 'المظهر والعرض';

  @override
  String get themeModeLabel => 'مظهر التطبيق';

  @override
  String get themeSystem => 'تلقائي (النظام)';

  @override
  String get themeLight => 'الوضع النهاري';

  @override
  String get themeDark => 'الوضع الليلي';

  @override
  String get use24HourFormat => 'نظام 24 ساعة';

  @override
  String get useArabicDigits => 'استخدام الأرقام الهندية (٠١٢٣)';

  @override
  String get sectionAbout => 'عن التطبيق';

  @override
  String get appVersion => 'الإصدار';

  @override
  String get offlineNotice => 'يعمل 100% محلياً بدون إنترنت وبدون إعلانات';

  @override
  String get resetAdjustments => 'إعادة ضبط التصحيحات';

  @override
  String get close => 'إغلاق';

  @override
  String get save => 'حفظ';

  @override
  String get done => 'تم';

  @override
  String get stopAdhan => 'إيقاف';

  @override
  String prayerTimeArrived(String prayer) {
    return 'حان الآن موعد صلاة $prayer';
  }

  @override
  String prayerTimeSoon(String prayer, String minutes) {
    return 'اقترب موعد صلاة $prayer (بعد $minutes دقيقة)';
  }

  @override
  String get quranTitle => 'المصحف الشريف';

  @override
  String get quranSearchHint => 'ابحث عن آية أو اسم سورة...';

  @override
  String get quranTabSurahs => 'السور';

  @override
  String get quranTabJuz => 'الأجزاء';

  @override
  String get quranTabBookmarks => 'العلامات';

  @override
  String get continueReading => 'أكمل القراءة';

  @override
  String get startReadingQuran => 'ابدأ قراءة المصحف';

  @override
  String surahCountAyahs(String count) {
    return '$count آية';
  }

  @override
  String get revelationMeccan => 'مكية';

  @override
  String get revelationMedinan => 'مدنية';

  @override
  String juzNumber(String number) {
    return 'الجزء $number';
  }

  @override
  String pageNumber(String page) {
    return 'صفحة $page';
  }

  @override
  String ayahNumberLabel(String number) {
    return 'الآية $number';
  }

  @override
  String get noBookmarksYet =>
      'لا توجد علامات مرجعية بعد.\nاضغط على أي آية أثناء القراءة لحفظها هنا.';

  @override
  String get noSearchResults => 'لم يتم العثور على آيات مطابقة لبحثك';

  @override
  String get readingModePaged => 'صفحات (604)';

  @override
  String get readingModeContinuous => 'قراءة متصلة';

  @override
  String get mushafThemeSepia => 'ورقي دافئ';

  @override
  String get mushafThemeLight => 'نهاري';

  @override
  String get mushafThemeDark => 'ليلي';

  @override
  String get fontSizeLabel => 'حجم الخط';

  @override
  String get hifzModeLabel => 'مراجعة الحفظ';

  @override
  String get hifzModeHint => 'اضغط على أي آية لإظهارها';

  @override
  String get autoScrollLabel => 'النزول التلقائي';

  @override
  String get autoScrollSpeed => 'السرعة';

  @override
  String get tafsirIbnKathir => 'ابن كثير (مختصر)';

  @override
  String get tafsirMuyassar => 'التفسير الميسّر';

  @override
  String get copyWithTashkeel => 'نسخ بالتشكيل';

  @override
  String get copyWithoutTashkeel => 'نسخ بدون تشكيل';

  @override
  String get shareAsText => 'مشاركة نص';

  @override
  String get shareAsImageCard => 'مشاركة كصورة';

  @override
  String get bookmarkAyah => 'حفظ علامة';

  @override
  String get removeBookmark => 'إزالة العلامة';

  @override
  String get copiedSuccess => 'تم النسخ بنجاح';

  @override
  String get bookmarkSaved => 'تم حفظ العلامة المرجعية';

  @override
  String get bookmarkRemoved => 'تمت إزالة العلامة المرجعية';

  @override
  String get sajdahMark => 'موضع سجدة';

  @override
  String get khatmahTitle => 'الختمة الذكية';

  @override
  String get khatmahEmptyTitle => 'ابدأ ختمتك المباركة الآن';

  @override
  String get khatmahEmptyDesc =>
      'اختر المدة المناسبة لك وسنقسّم المصحف تلقائياً إلى أوراد يومية ميسّرة مرتبطة بالصلوات الخمس.';

  @override
  String get khatmahCreateBtn => 'إنشاء ختمة جديدة';

  @override
  String get khatmahDuration15 => '15 يوماً (مكثفة)';

  @override
  String get khatmahDuration30 => '30 يوماً (شهرية)';

  @override
  String get khatmahDuration60 => '60 يوماً (ميسّرة)';

  @override
  String get khatmahDurationCustom => 'تخصيص المدة';

  @override
  String get khatmahTodayWird => 'ورد اليوم';

  @override
  String get khatmahReadWirdNow => 'اقرأ ورد اليوم الآن';

  @override
  String get khatmahMarkDone => 'أتممت ورد اليوم';

  @override
  String khatmahPagesPerPrayer(String pages) {
    return '$pages صفحات بعد كل صلاة';
  }

  @override
  String get khatmahReminderLabel => 'تذكير يومي بورد الختمة';

  @override
  String get khatmahCompletedTitle => 'مبارك! أتممت ختمة القرآن الكريم';

  @override
  String get khatmahCompletedDesc =>
      'تقبّل الله منك وجعل القرآن ربيع قلبك ونور صدرك.';

  @override
  String get khatmahRestart => 'بدء ختمة جديدة';

  @override
  String get developerCreditLabel => 'تطوير';

  @override
  String get adhkarTitle => 'الأذكار المنوّعة';

  @override
  String get adhkarSearchHint => 'ابحث في الأذكار وحصن المسلم والأدعية...';

  @override
  String get adhkarWirdTitle => 'ورد الأذكار اليومي';

  @override
  String get adhkarSetGoal => 'تحديد ورد الذكر';

  @override
  String get adhkarMorning => 'أذكار الصباح';

  @override
  String get adhkarEvening => 'أذكار المساء';

  @override
  String get adhkarSleep => 'أذكار النوم';

  @override
  String get adhkarWakeup => 'أذكار الاستيقاظ';

  @override
  String get adhkarAfterPrayer => 'أذكار بعد الصلاة';

  @override
  String get adhkarKunooz => 'كنوز من الذكر';

  @override
  String get adhkarHisn => 'حصن المسلم';

  @override
  String get adhkarFullMode => 'الأذكار الكاملة';

  @override
  String get adhkarConciseMode => 'الأذكار المختصرة';

  @override
  String get adhkarShowEvidence => 'إظهار الدليل';

  @override
  String get adhkarHideEvidence => 'إخفاء الدليل';

  @override
  String get adhkarCardsView => 'بطاقات';

  @override
  String get adhkarVerticalView => 'قائمة رأسية';

  @override
  String get adhkarRepeatCount => 'عدد مرات الذكر';

  @override
  String get adhkarTotalProgress => 'إجمالي الأذكار';

  @override
  String get adhkarCompletedMsg => 'ما شاء الله! أتممت قراءة هذا القسم بالكامل';

  @override
  String get adhkarAddCustom => 'إضافة ذكر خاص';

  @override
  String get adhkarRemindersTitle => 'تذكيرات الأذكار الذكية';

  @override
  String get adhkarLinkPrayer => 'تلقائي بعد الصلاة بـ 15 دقيقة';

  @override
  String get adhkarCustomTime => 'وقت مخصص';

  @override
  String get tasbihTitle => 'السبحة الإلكترونية';

  @override
  String get tasbihModeBeads => 'السبحة';

  @override
  String get tasbihModeCounter => 'العدّاد';

  @override
  String get tasbihVirtue => 'فضل الذكر';

  @override
  String get tasbihReset => 'إعادة';

  @override
  String get tasbihTodayTotal => 'تسبيح اليوم';

  @override
  String get tasbihLifetimeTotal => 'المجموع الكلي';

  @override
  String get tasbihAddCustom => 'إضافة تسبيح مخصص';

  @override
  String get tasbihTargetLabel => 'الهدف';

  @override
  String get duasTitle => 'الأدعية المأثورة';

  @override
  String get duasTabQuranic => 'قرآنية';

  @override
  String get duasTabProphets => 'الأنبياء';

  @override
  String get duasTabProphetic => 'نبوية';

  @override
  String get duasTabMine => 'أدعيتي';

  @override
  String get duasAddMine => 'إضافة دعاء خاص';

  @override
  String get qiblaTitle => 'اتجاه القبلة';

  @override
  String get qiblaAligned => 'أنت تواجه القبلة الآن';

  @override
  String get qiblaTurnRight => 'استدر يميناً نحو القبلة';

  @override
  String get qiblaTurnLeft => 'استدر يساراً نحو القبلة';

  @override
  String get qiblaAngleLabel => 'زاوية القبلة';

  @override
  String get qiblaDistanceLabel => 'المسافة لمكة';

  @override
  String get qiblaCalibrate => 'معايرة البوصلة';

  @override
  String get qiblaNoSensorTitle => 'لا يوجد مستشعر بوصلة في هذا الهاتف';

  @override
  String get qiblaNoSensorDesc =>
      'يمكنك تحديد اتجاه القبلة باستخدام الزاوية الدقيقة نسبة للشمال الموضحة أعلاه.';

  @override
  String get calendarTitle => 'التقويم الهجري والمناسبات';

  @override
  String get calendarTabMonthly => 'التقويم';

  @override
  String get calendarTabOccasions => 'المناسبات';

  @override
  String get calendarTabConverter => 'المحوّل';

  @override
  String get calendarWhiteDays => 'الأيام البيض';

  @override
  String get zakatTitle => 'حاسبة الزكاة';

  @override
  String get zakatEligible => 'بلغ مالك النصاب — الزكاة واجبة';

  @override
  String get zakatNotEligible => 'لم يبلغ مالك النصاب بعد';

  @override
  String get zakatDueLabel => 'مقدار الزكاة الواجبة (2.5%)';

  @override
  String get taatakTitle => 'طاعاتك اليومية';

  @override
  String get taatakWeeklyChart => 'إنجازك خلال آخر 7 أيام';

  @override
  String get travelerTitle => 'خدمة المسافر';

  @override
  String get travelerModeActive => 'وضع المسافر مفعّل';

  @override
  String get travelerModeInactive => 'تفعيل وضع المسافر';
}
