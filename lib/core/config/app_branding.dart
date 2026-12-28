/// الهوية المركزية للتطبيق والمطوّر — لتغيير اسم التطبيق أو بياناته مستقبلاً من مكان واحد.
/// (لتغيير الاسم الظاهر على شاشة الهاتف أيضاً، عدّل android/app/src/main/res/values/strings.xml)
class AppBranding {
  const AppBranding._();

  static const String appNameAr = 'إسلام';
  static const String appNameEn = 'Islam';
  static const String packageId = 'com.ghallab.muslimcompanion';
  static const String appVersion = '1.0.0';
  static const String phaseLabel = 'الإصدار الأول الرسمي';

  // هوية المطوّر والتواصل الرسمي
  static const String developerNameAr = 'غلاب سوفت للأنظمة البرمجية';
  static const String developerNameEn = 'Ghallab Software Systems';
  static const String supportEmail = 'ghallabsoft4@gmail.com';
  static const String copyrightAr = '© 2027 غلاب سوفت للأنظمة البرمجية';
  static const String copyrightEn = '© 2027 Ghallab Software Systems';

  // روابط التحميل المباشر وسياسة الخصوصية
  static const String directApkUrl =
      'https://github.com/Ghalllab-IT/islam/releases/download/latest-apk/islam-android-arm64.apk';
  static const String releasesPageUrl =
      'https://github.com/Ghalllab-IT/islam/releases/tag/latest-apk';
  static const String privacyPolicyUrl =
      'https://ghalllab-it.github.io/islam/privacy-policy.html';
}
