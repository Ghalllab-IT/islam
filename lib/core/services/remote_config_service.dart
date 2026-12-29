import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قواعد تعديل مواقيت الصلاة السحابية (بالكيلوبايت) لطريقة حساب أو دولة أو مدينة محددة
class RemotePrayerRule {
  const RemotePrayerRule({
    this.fajrAngle,
    this.ishaAngle,
    this.ishaInterval,
    this.adjustments = const {},
  });

  final double? fajrAngle;
  final double? ishaAngle;
  final int? ishaInterval;
  final Map<AppPrayer, int> adjustments;

  bool get isEmpty =>
      fajrAngle == null &&
      ishaAngle == null &&
      ishaInterval == null &&
      adjustments.isEmpty;

  factory RemotePrayerRule.fromJson(Map<String, dynamic> json) {
    final rawAdj = json['adjustments'];
    final adj = <AppPrayer, int>{};
    if (rawAdj is Map<String, dynamic>) {
      for (final entry in rawAdj.entries) {
        final v = entry.value;
        if (v is num) {
          final clamped = v.toInt().clamp(-60, 60);
          if (clamped != 0) {
            adj[AppPrayer.fromKey(entry.key)] = clamped;
          }
        }
      }
    }

    double? parseAngle(dynamic v) {
      if (v is! num) return null;
      final d = v.toDouble();
      if (d <= 0 || d > 30) return null;
      return d;
    }

    int? parseInterval(dynamic v) {
      if (v is! num) return null;
      final i = v.toInt();
      if (i < 0 || i > 180) return null;
      return i;
    }

    return RemotePrayerRule(
      fajrAngle: parseAngle(json['fajrAngle']),
      ishaAngle: parseAngle(json['ishaAngle']),
      ishaInterval: parseInterval(json['ishaInterval']),
      adjustments: Map.unmodifiable(adj),
    );
  }

  /// دمج قاعدة أدق (مثلاً دولة فوق طريقة، أو مدينة فوق دولة)
  RemotePrayerRule merge(RemotePrayerRule other) {
    final mergedAdj = Map<AppPrayer, int>.from(adjustments);
    for (final entry in other.adjustments.entries) {
      mergedAdj[entry.key] =
          ((mergedAdj[entry.key] ?? 0) + entry.value).clamp(-60, 60);
    }
    return RemotePrayerRule(
      fajrAngle: other.fajrAngle ?? fajrAngle,
      ishaAngle: other.ishaAngle ?? ishaAngle,
      ishaInterval: other.ishaInterval ?? ishaInterval,
      adjustments: Map.unmodifiable(mergedAdj),
    );
  }
}

/// تصحيح فوري لنص ذكر أو دعاء أو سنده عبر ملف الإعدادات السحابي
class RemoteAdhkarPatch {
  const RemoteAdhkarPatch({
    this.text,
    this.evidence,
    this.reference,
    this.repeat,
  });

  final String? text;
  final String? evidence;
  final String? reference;
  final int? repeat;

  factory RemoteAdhkarPatch.fromJson(Map<String, dynamic> json) {
    return RemoteAdhkarPatch(
      text: (json['t'] as String?)?.trim(),
      evidence: (json['e'] as String?)?.trim(),
      reference: (json['r'] as String?)?.trim(),
      repeat: (json['repeat'] as num?)?.toInt(),
    );
  }
}

/// إعلان أو تهنئة موسمية هادئة (مثلاً رمضان أو العيد أو تنبيه مهم)
class RemoteAnnouncement {
  const RemoteAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    this.dismissible = true,
  });

  final String id;
  final String title;
  final String body;
  final bool dismissible;

  factory RemoteAnnouncement.fromJson(Map<String, dynamic> json) {
    return RemoteAnnouncement(
      id: (json['id'] as String? ?? '').trim(),
      title: (json['title'] as String? ?? '').trim(),
      body: (json['body'] as String? ?? '').trim(),
      dismissible: json['dismissible'] as bool? ?? true,
    );
  }

  bool get isValid => id.isNotEmpty && title.isNotEmpty;
}

/// الإعدادات السحابية الخفيفة (`app-config.json` — بضع كيلوبايت فقط)
/// تُحفظ محلياً فور وصولها للعمل 100% بدون إنترنت، وتتيح ضبط المواقيت والهلال والأذكار فوراً لجميع المستخدمين
class RemoteAppConfig {
  const RemoteAppConfig({
    this.revision = 0,
    this.updatedAt = '',
    this.prayerMethodOverrides = const {},
    this.countryPrayerOverrides = const {},
    this.cityPrayerOverrides = const {},
    this.hijriGlobalOffset = 0,
    this.hijriCountryOffsets = const {},
    this.adhkarTextPatches = const {},
    this.announcement,
  });

  static const RemoteAppConfig empty = RemoteAppConfig();

  final int revision;
  final String updatedAt;
  final Map<String, RemotePrayerRule> prayerMethodOverrides;
  final Map<String, RemotePrayerRule> countryPrayerOverrides;
  final Map<String, RemotePrayerRule> cityPrayerOverrides;
  final int hijriGlobalOffset;
  final Map<String, int> hijriCountryOffsets;
  final Map<String, RemoteAdhkarPatch> adhkarTextPatches;
  final RemoteAnnouncement? announcement;

  factory RemoteAppConfig.fromJson(Map<String, dynamic> json) {
    Map<String, RemotePrayerRule> parseRuleMap(dynamic raw) {
      if (raw is! Map<String, dynamic>) return const {};
      final out = <String, RemotePrayerRule>{};
      for (final entry in raw.entries) {
        if (entry.value is Map<String, dynamic>) {
          final rule =
              RemotePrayerRule.fromJson(entry.value as Map<String, dynamic>);
          if (!rule.isEmpty) {
            out[entry.key.trim()] = rule;
          }
        }
      }
      return Map.unmodifiable(out);
    }

    final hijriCountries = <String, int>{};
    final rawHijriMap = json['hijriCountryOffsets'];
    if (rawHijriMap is Map<String, dynamic>) {
      for (final entry in rawHijriMap.entries) {
        if (entry.value is num) {
          hijriCountries[entry.key.trim().toUpperCase()] =
              (entry.value as num).toInt().clamp(-2, 2);
        }
      }
    }

    final adhkarPatches = <String, RemoteAdhkarPatch>{};
    final rawPatches = json['adhkarTextPatches'];
    if (rawPatches is Map<String, dynamic>) {
      for (final entry in rawPatches.entries) {
        if (entry.value is Map<String, dynamic>) {
          adhkarPatches[entry.key.trim()] =
              RemoteAdhkarPatch.fromJson(entry.value as Map<String, dynamic>);
        }
      }
    }

    RemoteAnnouncement? announcement;
    final rawNotice = json['announcement'];
    if (rawNotice is Map<String, dynamic>) {
      final parsed = RemoteAnnouncement.fromJson(rawNotice);
      if (parsed.isValid) announcement = parsed;
    }

    return RemoteAppConfig(
      revision: ((json['revision'] as num?) ?? 0).toInt(),
      updatedAt: (json['updatedAt'] as String? ?? '').trim(),
      prayerMethodOverrides: parseRuleMap(json['prayerMethodOverrides']),
      countryPrayerOverrides: parseRuleMap(json['countryPrayerOverrides']),
      cityPrayerOverrides: parseRuleMap(json['cityPrayerOverrides']),
      hijriGlobalOffset:
          ((json['hijriGlobalOffset'] as num?) ?? 0).toInt().clamp(-2, 2),
      hijriCountryOffsets: Map.unmodifiable(hijriCountries),
      adhkarTextPatches: Map.unmodifiable(adhkarPatches),
      announcement: announcement,
    );
  }

  /// استنتاج قاعدة التعديل الفعّالة لموقع وطريقة حساب محددة (تداخل منظم: الطريقة ← الدولة ← المدينة)
  RemotePrayerRule? resolvePrayerRule({
    required PrayerCalculationMethod method,
    required CityLocation location,
  }) {
    RemotePrayerRule? merged;

    final methodRule = prayerMethodOverrides[method.storageKey];
    if (methodRule != null) {
      merged = methodRule;
    }

    // قواعد الدولة تُطبّق فقط عند استخدام طريقة الدولة الافتراضية حتى لا تُلغي اختيار مستخدم لطريقة أخرى يدوياً
    final countryCode = location.countryCode.trim().toUpperCase();
    final isUsingCountryDefault =
        method == PrayerCalculationMethod.forCountryCode(countryCode) ||
            method == location.defaultMethod;
    if (isUsingCountryDefault) {
      final countryRule = countryPrayerOverrides[countryCode];
      if (countryRule != null) {
        merged = merged == null ? countryRule : merged.merge(countryRule);
      }
    }

    final cityRule = cityPrayerOverrides[location.id.trim()];
    if (cityRule != null) {
      merged = merged == null ? cityRule : merged.merge(cityRule);
    }

    return merged;
  }

  /// إزاحة التاريخ الهجري الموصى بها لدولة المستخدم (عند ثبوت رؤية الهلال)
  int hijriOffsetForCountry(String countryCode) {
    final code = countryCode.trim().toUpperCase();
    return hijriCountryOffsets[code] ?? hijriGlobalOffset;
  }

  /// حساب الإزاحة الفعلية للتاريخ الهجري: تحترم تعديل المستخدم اليدوي إن وُجد، وإلا تستخدم التصحيح السحابي
  int effectiveHijriOffset({
    required int userManualOffset,
    required String countryCode,
  }) {
    if (userManualOffset != 0) return userManualOffset.clamp(-2, 2);
    return hijriOffsetForCountry(countryCode).clamp(-2, 2);
  }
}

/// حالة مزامنة الإعدادات الفورية (KB OTA)
class RemoteConfigState {
  const RemoteConfigState({
    this.config = RemoteAppConfig.empty,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastPayloadBytes = 0,
    this.dismissedAnnouncementId,
    this.statusMessage,
  });

  final RemoteAppConfig config;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final int lastPayloadBytes;
  final String? dismissedAnnouncementId;
  final String? statusMessage;

  RemoteAnnouncement? get visibleAnnouncement {
    final notice = config.announcement;
    if (notice == null || !notice.isValid) return null;
    if (notice.dismissible && dismissedAnnouncementId == notice.id) {
      return null;
    }
    return notice;
  }

  RemoteConfigState copyWith({
    RemoteAppConfig? config,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    int? lastPayloadBytes,
    String? dismissedAnnouncementId,
    String? statusMessage,
    bool clearStatus = false,
  }) {
    return RemoteConfigState(
      config: config ?? this.config,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastPayloadBytes: lastPayloadBytes ?? this.lastPayloadBytes,
      dismissedAnnouncementId:
          dismissedAnnouncementId ?? this.dismissedAnnouncementId,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
    );
  }
}

/// خدمة جلب وتخزين الإعدادات السحابية الخفيفة (`app-config.json` — أقل من 5 كيلوبايت)
class RemoteConfigService {
  const RemoteConfigService({this.configUrl = AppBranding.remoteConfigUrl});

  final String configUrl;

  static const String _kCacheJson = 'remote_config_cache_v1';
  static const String _kLastSyncMs = 'remote_config_last_sync_ms_v1';
  static const String _kLastBytes = 'remote_config_last_bytes_v1';
  static const String _kDismissedNotice = 'remote_config_dismissed_notice_v1';
  static const int _maxPayloadBytes = 128 * 1024; // حد أمان 128 ك.ب

  ({
    RemoteAppConfig config,
    DateTime? lastSyncedAt,
    int lastBytes,
    String? dismissedId,
  }) loadCached(SharedPreferences prefs) {
    RemoteAppConfig config = RemoteAppConfig.empty;
    final raw = prefs.getString(_kCacheJson);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          config = RemoteAppConfig.fromJson(decoded);
        }
      } catch (_) {}
    }

    final syncMs = prefs.getInt(_kLastSyncMs);
    return (
      config: config,
      lastSyncedAt:
          syncMs != null ? DateTime.fromMillisecondsSinceEpoch(syncMs) : null,
      lastBytes: prefs.getInt(_kLastBytes) ?? 0,
      dismissedId: prefs.getString(_kDismissedNotice),
    );
  }

  Future<({RemoteAppConfig config, int bytes})?> fetchAndCache(
    SharedPreferences prefs,
  ) async {
    if (kIsWeb) return null;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 7);
    try {
      final uri = Uri.parse(configUrl).replace(
        queryParameters: {
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 8));

      if (res.statusCode != 200) return null;

      final chunks = <int>[];
      await for (final chunk in res) {
        chunks.addAll(chunk);
        if (chunks.length > _maxPayloadBytes) return null;
      }

      final body = utf8.decode(chunks);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final parsed = RemoteAppConfig.fromJson(decoded);
      await prefs.setString(_kCacheJson, body);
      await prefs.setInt(_kLastSyncMs, DateTime.now().millisecondsSinceEpoch);
      await prefs.setInt(_kLastBytes, chunks.length);
      return (config: parsed, bytes: chunks.length);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> saveDismissedAnnouncement(
    SharedPreferences prefs,
    String id,
  ) async {
    await prefs.setString(_kDismissedNotice, id);
  }
}

final remoteConfigServiceProvider = Provider<RemoteConfigService>(
  (ref) => const RemoteConfigService(),
);

class RemoteConfigNotifier extends Notifier<RemoteConfigState> {
  bool _hasAutoSyncedThisSession = false;

  @override
  RemoteConfigState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final service = ref.watch(remoteConfigServiceProvider);
    final cached = service.loadCached(prefs);
    return RemoteConfigState(
      config: cached.config,
      lastSyncedAt: cached.lastSyncedAt,
      lastPayloadBytes: cached.lastBytes,
      dismissedAnnouncementId: cached.dismissedId,
    );
  }

  /// مزامنة صامتة في الخلفية عند فتح التطبيق (ملف ~2 ك.ب فقط، لا يُعطل التطبيق ولا يظهر خطأ عند عدم وجود إنترنت)
  Future<void> syncSilently() async {
    if (_hasAutoSyncedThisSession || state.isSyncing) return;
    _hasAutoSyncedThisSession = true;

    // تفادي الطلبات المتكررة خلال أقل من 30 دقيقة
    final last = state.lastSyncedAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 30)) {
      return;
    }

    await _runSync(manual: false);
  }

  /// مزامنة فورية يدوية من الإعدادات
  Future<void> syncNow() async {
    if (state.isSyncing) return;
    await _runSync(manual: true);
  }

  Future<void> _runSync({required bool manual}) async {
    state = state.copyWith(isSyncing: true, clearStatus: manual);
    final prefs = ref.read(sharedPreferencesProvider);
    final service = ref.read(remoteConfigServiceProvider);
    final fetched = await service.fetchAndCache(prefs);

    if (fetched == null) {
      state = state.copyWith(
        isSyncing: false,
        statusMessage: manual
            ? 'تعذّر الاتصال بالخادم — يعمل التطبيق بالإعدادات المحفوظة محلياً'
            : null,
      );
      return;
    }

    final kb = (fetched.bytes / 1024.0).toStringAsFixed(1);
    state = state.copyWith(
      config: fetched.config,
      isSyncing: false,
      lastSyncedAt: DateTime.now(),
      lastPayloadBytes: fetched.bytes,
      statusMessage: manual
          ? 'تمت مزامنة الإعدادات الفورية (مراجعة #${fetched.config.revision} • $kb ك.ب)'
          : null,
    );
  }

  Future<void> dismissAnnouncement(String id) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await ref.read(remoteConfigServiceProvider).saveDismissedAnnouncement(
          prefs,
          id,
        );
    state = state.copyWith(dismissedAnnouncementId: id);
  }
}

final remoteConfigProvider =
    NotifierProvider<RemoteConfigNotifier, RemoteConfigState>(
  RemoteConfigNotifier.new,
);
