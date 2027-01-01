/// الهوية المركزية للتطبيق والمطوّر — لتغيير اسم التطبيق أو بياناته مستقبلاً من مكان واحد.
/// (لتغيير الاسم الظاهر على شاشة الهاتف أيضاً، عدّل android/app/src/main/res/values/strings.xml)
class AppBranding {
  const AppBranding._();

  static const String appNameAr = 'إسلام';
  static const String appNameEn = 'Islam';
  static const String packageId = 'com.ghallab.muslimcompanion';
  static const String appVersion = '1.5.2';
  static const String phaseLabel = 'الإصدار الرسمي';

  // هوية المطوّر والتواصل الرسمي
  static const String developerNameAr = 'غلاب سوفت للأنظمة البرمجية';
  static const String developerNameEn = 'Ghallab Software Systems';
  static const String supportEmail = 'ghallabsoft4@gmail.com';
  static const String supportWhatsappDisplay = '772206778';
  static const String supportWhatsappIntl = '+967 772 206 778';
  static const String supportWhatsappUrl = 'https://wa.me/967772206778';
  static const String copyrightAr = '© 2027 غلاب سوفت للأنظمة البرمجية';
  static const String copyrightEn = '© 2027 Ghallab Software Systems';

  // روابط التحميل المباشر وسياسة الخصوصية والتحديث التلقائي والإعدادات السحابية الفورية (KB)
  static const String directApkUrl =
      'https://islam-app.cloud.run/downloads/islam-android-arm64.apk';
  static const String releasesPageUrl = 'https://islam-app.cloud.run/';
  static const String versionManifestUrl =
      'https://islam-app.cloud.run/version.json';
  static const String remoteConfigUrl =
      'https://islam-app.cloud.run/app-config.json';
  static const String privacyPolicyUrl =
      'https://islam-app.cloud.run/privacy-policy.html';
  static const String accountDeletionUrl =
      'https://islam-app.cloud.run/account-deletion';

  // رابط استضافة صفحات مصحف المدينة النبوية 1405هـ (604 صفحة عالية الدقة WebP)
  static const String mushafMadinahBaseUrl =
      'https://github.com/Ghalllab-IT/islam/releases/download/mushaf-madinah-1405-v1';
}
