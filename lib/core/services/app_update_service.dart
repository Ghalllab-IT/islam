import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:path_provider/path_provider.dart';

/// بيانات الإصدار الأحدث من خادم التطبيق (`version.json`)
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.baseVersionCode,
    required this.arm64Url,
    required this.armv7Url,
    required this.universalUrl,
    this.arm64SizeMb = 30.0,
    this.armv7SizeMb = 29.0,
    this.releaseDate = '',
    this.changelogAr = const [],
  });

  final String version;
  final int baseVersionCode;
  final String arm64Url;
  final String armv7Url;
  final String universalUrl;
  final double arm64SizeMb;
  final double armv7SizeMb;
  final String releaseDate;
  final List<String> changelogAr;

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawBase = (json['baseVersionCode'] as num?)?.toInt() ??
        AppUpdateService.normalizeBaseVersionCode(
          (json['versionCode'] as num?)?.toInt() ?? 0,
        );
    final rawChangelog = (json['changelogAr'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .where((s) => s.trim().isNotEmpty)
        .toList(growable: false);

    return AppUpdateInfo(
      version: (json['version'] as String? ?? '').trim(),
      baseVersionCode: rawBase,
      arm64Url: (json['arm64Url'] as String? ?? AppBranding.directApkUrl).trim(),
      armv7Url: (json['armv7Url'] as String? ?? AppBranding.directApkUrl).trim(),
      universalUrl:
          (json['universalUrl'] as String? ?? AppBranding.directApkUrl).trim(),
      arm64SizeMb: (json['arm64SizeMb'] as num?)?.toDouble() ?? 30.0,
      armv7SizeMb: (json['armv7SizeMb'] as num?)?.toDouble() ?? 29.0,
      releaseDate: (json['releaseDate'] as String? ?? '').trim(),
      changelogAr: rawChangelog,
    );
  }
}

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionName,
    required this.rawVersionCode,
    required this.abis,
  });

  final String versionName;
  final int rawVersionCode;
  final List<String> abis;

  int get baseVersionCode =>
      AppUpdateService.normalizeBaseVersionCode(rawVersionCode);
}

class AppUpdateDownloadTarget {
  const AppUpdateDownloadTarget({
    required this.url,
    required this.sizeMb,
    required this.abiLabel,
  });

  final String url;
  final double sizeMb;
  final String abiLabel;
}

class AppUpdateState {
  const AppUpdateState({
    this.installedVersion = AppBranding.appVersion,
    this.installedBaseCode = AppUpdateService.fallbackBaseVersionCode,
    this.supportedAbis = const ['arm64-v8a'],
    this.latestInfo,
    this.isChecking = false,
    this.isDownloading = false,
    this.downloadProgress = 0.0,
    this.downloadedFilePath,
    this.needsInstallPermission = false,
    this.dismissedVersion,
    this.statusMessage,
    this.errorMessage,
    this.hasCheckedOnce = false,
  });

  final String installedVersion;
  final int installedBaseCode;
  final List<String> supportedAbis;
  final AppUpdateInfo? latestInfo;
  final bool isChecking;
  final bool isDownloading;
  final double downloadProgress;
  final String? downloadedFilePath;
  final bool needsInstallPermission;
  final String? dismissedVersion;
  final String? statusMessage;
  final String? errorMessage;
  final bool hasCheckedOnce;

  bool get hasUpdate =>
      latestInfo != null &&
      AppUpdateService.isNewerVersion(
        installedBaseCode: installedBaseCode,
        latestBaseCode: latestInfo!.baseVersionCode,
      );

  bool get shouldShowHomeBanner =>
      hasUpdate && dismissedVersion != latestInfo?.version;

  AppUpdateDownloadTarget? get recommendedDownload {
    final info = latestInfo;
    if (info == null) return null;
    return AppUpdateService.pickDownloadForAbis(info, supportedAbis);
  }

  AppUpdateState copyWith({
    String? installedVersion,
    int? installedBaseCode,
    List<String>? supportedAbis,
    AppUpdateInfo? latestInfo,
    bool? isChecking,
    bool? isDownloading,
    double? downloadProgress,
    String? downloadedFilePath,
    bool clearDownloadedFile = false,
    bool? needsInstallPermission,
    String? dismissedVersion,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
    bool? hasCheckedOnce,
  }) {
    return AppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      installedBaseCode: installedBaseCode ?? this.installedBaseCode,
      supportedAbis: supportedAbis ?? this.supportedAbis,
      latestInfo: latestInfo ?? this.latestInfo,
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      downloadedFilePath: clearDownloadedFile
          ? null
          : (downloadedFilePath ?? this.downloadedFilePath),
      needsInstallPermission:
          needsInstallPermission ?? this.needsInstallPermission,
      dismissedVersion: dismissedVersion ?? this.dismissedVersion,
      statusMessage:
          clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasCheckedOnce: hasCheckedOnce ?? this.hasCheckedOnce,
    );
  }
}

/// خدمة التحديث التلقائي داخل التطبيق (قراءة `version.json` + تحميل الحزمة المطابقة لمعالج الهاتف + التثبيت الآمن)
class AppUpdateService {
  AppUpdateService({this.httpClient});

  static const MethodChannel _channel =
      MethodChannel('com.ghallab.muslimcompanion/updater');

  /// رقم البناء الأساسي المطابق لـ `pubspec.yaml` (`1.4.3+18`)
  static const int fallbackBaseVersionCode = 19;

  static final RegExp _anonIdRe = RegExp(r'^[a-f0-9]{32}$');

  /// توليد معرّف تثبيت عشوائي مجهول (32 محرف hex) غير مرتبط بهوية المستخدم أو الجهاز
  static String generateAnonInstallId([Random? random]) {
    final rng = random ?? Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  static bool isValidAnonInstallId(String? value) =>
      value != null && _anonIdRe.hasMatch(value);

  static String primaryAbiShort(List<String> abis) {
    final lower = abis.map((e) => e.toLowerCase()).toList(growable: false);
    if (lower.any((a) => a.contains('arm64'))) return 'arm64';
    if (lower.any((a) => a.contains('armeabi-v7a') || a.contains('armv7'))) {
      return 'armv7';
    }
    return 'other';
  }

  final HttpClient? httpClient;

  /// تطبيع رقم الإصدار لحزم Flutter المقسّمة حسب المعالج (`--split-per-abi`):
  /// مثلاً `2012` (arm64) -> `12`، و`1012` (armv7) -> `12`، و`12` -> `12`.
  static int normalizeBaseVersionCode(int rawVersionCode) {
    if (rawVersionCode <= 0) return 0;
    if (rawVersionCode >= 1000) {
      return rawVersionCode % 1000;
    }
    return rawVersionCode;
  }

  static bool isNewerVersion({
    required int installedBaseCode,
    required int latestBaseCode,
  }) {
    return latestBaseCode > installedBaseCode;
  }

  /// اختيار حزمة APK الأنسب والأخف لمعالج جهاز المستخدم تلقائياً
  static AppUpdateDownloadTarget pickDownloadForAbis(
    AppUpdateInfo info,
    List<String> abis,
  ) {
    final lower = abis.map((e) => e.toLowerCase()).toList(growable: false);
    if (lower.any((a) => a.contains('arm64'))) {
      return AppUpdateDownloadTarget(
        url: info.arm64Url,
        sizeMb: info.arm64SizeMb,
        abiLabel: 'نسخة 64-bit الخفيفة (arm64)',
      );
    }
    if (lower.any((a) => a.contains('armeabi-v7a'))) {
      return AppUpdateDownloadTarget(
        url: info.armv7Url,
        sizeMb: info.armv7SizeMb,
        abiLabel: 'نسخة 32-bit المتوافقة (armv7)',
      );
    }
    return AppUpdateDownloadTarget(
      url: info.universalUrl,
      sizeMb: info.arm64SizeMb,
      abiLabel: 'النسخة القياسية',
    );
  }

  Future<InstalledAppInfo> getInstalledAppInfo() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
        if (raw != null) {
          final versionName =
              (raw['versionName'] as String?) ?? AppBranding.appVersion;
          final rawCode =
              (raw['versionCode'] as num?)?.toInt() ?? fallbackBaseVersionCode;
          final abis = (raw['abis'] as List<dynamic>? ?? const ['arm64-v8a'])
              .map((e) => e.toString())
              .toList(growable: false);
          return InstalledAppInfo(
            versionName: versionName,
            rawVersionCode: rawCode,
            abis: abis.isEmpty ? const ['arm64-v8a'] : abis,
          );
        }
      } catch (_) {}
    }
    return const InstalledAppInfo(
      versionName: AppBranding.appVersion,
      rawVersionCode: fallbackBaseVersionCode,
      abis: ['arm64-v8a'],
    );
  }

  Future<AppUpdateInfo?> fetchLatestVersionManifest({
    String url = AppBranding.versionManifestUrl,
    String? installId,
    String? appVersion,
    String? appAbi,
  }) async {
    final client = httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
      request.headers.set('Cache-Control', 'no-cache');
      if (isValidAnonInstallId(installId)) {
        request.headers.set('X-Islam-Install-Id', installId!);
      }
      if (appVersion != null && appVersion.isNotEmpty) {
        request.headers.set('X-Islam-App-Version', appVersion);
      }
      if (appAbi != null && appAbi.isNotEmpty) {
        request.headers.set('X-Islam-App-Abi', appAbi);
      }
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 6));
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final info = AppUpdateInfo.fromJson(decoded);
      if (info.version.isEmpty || info.baseVersionCode <= 0) return null;
      return info;
    } catch (_) {
      return null;
    } finally {
      if (httpClient == null) {
        client.close(force: true);
      }
    }
  }

  Future<String> downloadApk({
    required String url,
    required String version,
    required void Function(double progress) onProgress,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory('${tempDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    // تنظيف أي ملفات تحديث قديمة توفيراً للمساحة
    try {
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.endsWith('.apk')) {
          await entity.delete();
        }
      }
    } catch (_) {}

    final safeVer = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final targetFile = File('${updatesDir.path}/islam-v$safeVer.apk');
    final partFile = File('${targetFile.path}.part');

    final client = httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final totalBytes = response.contentLength;
      int receivedBytes = 0;
      final sink = partFile.openWrite();

      await for (final chunk in response) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partFile.rename(targetFile.path);
      onProgress(1.0);
      return targetFile.path;
    } catch (_) {
      if (await partFile.exists()) {
        await partFile.delete();
      }
      rethrow;
    } finally {
      if (httpClient == null) {
        client.close(force: true);
      }
    }
  }

  Future<String> installApk(String filePath) async {
    if (kIsWeb || !Platform.isAndroid) return 'unsupported';
    try {
      final res = await _channel.invokeMethod<String>(
        'installApk',
        {'path': filePath},
      );
      return res ?? 'error';
    } catch (_) {
      return 'error';
    }
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(),
);

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  static const _kDismissedKey = 'app_update_dismissed_version';
  static const _kAnonInstallIdKey = 'app_anon_install_id_v1';
  bool _autoCheckTriggered = false;

  @override
  AppUpdateState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final dismissed = prefs.getString(_kDismissedKey);
    return AppUpdateState(dismissedVersion: dismissed);
  }

  /// فحص صامت تلقائي مرة واحدة عند فتح الشاشة الرئيسية على أجهزة أندرويد (لا يزعج المستخدم عند عدم وجود إنترنت)
  void checkSilentlyOnce() {
    if (_autoCheckTriggered) return;
    _autoCheckTriggered = true;
    if (kIsWeb || !Platform.isAndroid) return;
    unawaited(checkForUpdates(manual: false));
  }

  Future<String> _getOrCreateAnonInstallId() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final existing = prefs.getString(_kAnonInstallIdKey);
    if (AppUpdateService.isValidAnonInstallId(existing)) {
      return existing!;
    }
    final fresh = AppUpdateService.generateAnonInstallId();
    await prefs.setString(_kAnonInstallIdKey, fresh);
    return fresh;
  }

  Future<void> checkForUpdates({bool manual = true}) async {
    if (state.isChecking || state.isDownloading) return;
    state = state.copyWith(
      isChecking: true,
      clearError: true,
      clearStatus: true,
    );

    final service = ref.read(appUpdateServiceProvider);
    final installed = await service.getInstalledAppInfo();
    final installId = await _getOrCreateAnonInstallId();
    final latest = await service.fetchLatestVersionManifest(
      installId: installId,
      appVersion: installed.versionName,
      appAbi: AppUpdateService.primaryAbiShort(installed.abis),
    );

    if (latest == null) {
      state = state.copyWith(
        installedVersion: installed.versionName,
        installedBaseCode: installed.baseVersionCode,
        supportedAbis: installed.abis,
        isChecking: false,
        hasCheckedOnce: true,
        errorMessage: manual
            ? 'تعذّر التحقق من التحديثات حالياً. تأكد من الاتصال بالإنترنت.'
            : null,
      );
      return;
    }

    final hasNewer = AppUpdateService.isNewerVersion(
      installedBaseCode: installed.baseVersionCode,
      latestBaseCode: latest.baseVersionCode,
    );

    state = state.copyWith(
      installedVersion: installed.versionName,
      installedBaseCode: installed.baseVersionCode,
      supportedAbis: installed.abis,
      latestInfo: latest,
      isChecking: false,
      hasCheckedOnce: true,
      statusMessage: manual
          ? (hasNewer
              ? 'يتوفر تحديث جديد (${latest.version})'
              : 'أنت تستخدم أحدث إصدار من تطبيق إسلام (${installed.versionName})')
          : null,
    );
  }

  Future<void> dismissBannerForCurrentLatest() async {
    final ver = state.latestInfo?.version;
    if (ver == null) return;
    await ref.read(sharedPreferencesProvider).setString(_kDismissedKey, ver);
    state = state.copyWith(dismissedVersion: ver);
  }

  Future<void> downloadAndInstall() async {
    final latest = state.latestInfo;
    final target = state.recommendedDownload;
    if (latest == null || target == null || state.isDownloading) return;

    final service = ref.read(appUpdateServiceProvider);

    // إذا كان ملف التحديث محمّلاً مسبقاً (مثلاً بعد منح إذن التثبيت)، نثبّته مباشرة دون إعادة تحميل
    final existingPath = state.downloadedFilePath;
    if (existingPath != null && File(existingPath).existsSync()) {
      await _triggerInstall(service, existingPath);
      return;
    }

    state = state.copyWith(
      isDownloading: true,
      downloadProgress: 0.0,
      needsInstallPermission: false,
      clearError: true,
      statusMessage: 'جارٍ تحميل التحديث (${latest.version})...',
    );

    try {
      final path = await service.downloadApk(
        url: target.url,
        version: latest.version,
        onProgress: (p) {
          if (state.isDownloading) {
            state = state.copyWith(downloadProgress: p);
          }
        },
      );
      state = state.copyWith(
        isDownloading: false,
        downloadProgress: 1.0,
        downloadedFilePath: path,
      );
      await _triggerInstall(service, path);
    } catch (_) {
      state = state.copyWith(
        isDownloading: false,
        errorMessage: 'فشل تحميل التحديث. تحقق من الاتصال بالإنترنت ثم حاول مجدداً.',
      );
    }
  }

  Future<void> _triggerInstall(AppUpdateService service, String path) async {
    final res = await service.installApk(path);
    switch (res) {
      case 'started':
        state = state.copyWith(
          needsInstallPermission: false,
          statusMessage: 'تم فتح شاشة التثبيت — اضغط «تحديث» لإكمال الترقية مع حفظ جميع بياناتك.',
          clearError: true,
        );
      case 'needs_permission':
        state = state.copyWith(
          needsInstallPermission: true,
          statusMessage:
              'فعّل «السماح من هذا المصدر» لتطبيق إسلام ثم ارجع واضغط «تثبيت التحديث الآن».',
          clearError: true,
        );
      default:
        state = state.copyWith(
          errorMessage: 'تعذّر فتح مثبّت أندرويد تلقائياً.',
        );
    }
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(
  AppUpdateNotifier.new,
);
