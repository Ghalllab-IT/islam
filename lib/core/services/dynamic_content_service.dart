import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/auth_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ذكر مضاف سحابياً من لوحة المسؤول (يتزامن بالكيلوبايت ويُحفظ محلياً بدون إنترنت)
class DynamicDhikrItem {
  const DynamicDhikrItem({
    required this.id,
    required this.categoryId,
    required this.text,
    required this.count,
    this.virtue = '',
    this.reference = '',
    this.createdAt = '',
  });

  final String id;
  final String categoryId;
  final String text;
  final int count;
  final String virtue;
  final String reference;
  final String createdAt;

  factory DynamicDhikrItem.fromJson(Map<String, dynamic> json) {
    return DynamicDhikrItem(
      id: (json['id'] as String? ?? '').trim(),
      categoryId: (json['categoryId'] as String? ?? 'dynamic').trim(),
      text: (json['text'] as String? ?? '').trim(),
      count: ((json['count'] as num?) ?? 1).toInt().clamp(1, 1000),
      virtue: (json['virtue'] as String? ?? '').trim(),
      reference: (json['reference'] as String? ?? '').trim(),
      createdAt: (json['createdAt'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryId': categoryId,
        'text': text,
        'count': count,
        'virtue': virtue,
        'reference': reference,
        'createdAt': createdAt,
      };

  DhikrItem toDhikrItem() {
    final parts = <String>[];
    if (virtue.isNotEmpty) parts.add(virtue);
    if (reference.isNotEmpty) parts.add(reference);
    return DhikrItem(
      id: 'dyn_$id',
      text: text,
      repeatCount: count,
      evidence: parts.isEmpty ? 'ذكر متجدّد مضاف من إدارة التطبيق.' : parts.join(' — '),
      isEssential: true,
      isCustom: false,
    );
  }
}

/// إشعار/تنبيه منشور من لوحة المسؤول (عام أو إشعار تحديث)
class AdminAnnouncement {
  const AdminAnnouncement({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.targetVersion = '',
    this.createdAt = '',
  });

  final String id;
  final String type; // 'general' | 'update'
  final String title;
  final String body;
  final String targetVersion;
  final String createdAt;

  factory AdminAnnouncement.fromJson(Map<String, dynamic> json) {
    return AdminAnnouncement(
      id: (json['id'] as String? ?? '').trim(),
      type: (json['type'] as String? ?? 'general').trim(),
      title: (json['title'] as String? ?? '').trim(),
      body: (json['body'] as String? ?? '').trim(),
      targetVersion: (json['targetVersion'] as String? ?? '').trim(),
      createdAt: (json['createdAt'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'targetVersion': targetVersion,
        'createdAt': createdAt,
      };
}

class DynamicContentState {
  const DynamicContentState({
    this.contentVersion = 0,
    this.adhkar = const [],
    this.announcements = const [],
    this.dismissedBannerIds = const {},
    this.isSyncing = false,
  });

  final int contentVersion;
  final List<DynamicDhikrItem> adhkar;
  final List<AdminAnnouncement> announcements;
  final Set<String> dismissedBannerIds;
  final bool isSyncing;

  /// أحدث إشعار إداري غير مغلق لعرضه كبطاقة أنيقة في الشاشة الرئيسية
  AdminAnnouncement? get visibleHomeAnnouncement {
    for (final item in announcements) {
      if (item.id.isNotEmpty && !dismissedBannerIds.contains(item.id)) {
        return item;
      }
    }
    return null;
  }

  DynamicContentState copyWith({
    int? contentVersion,
    List<DynamicDhikrItem>? adhkar,
    List<AdminAnnouncement>? announcements,
    Set<String>? dismissedBannerIds,
    bool? isSyncing,
  }) {
    return DynamicContentState(
      contentVersion: contentVersion ?? this.contentVersion,
      adhkar: adhkar ?? this.adhkar,
      announcements: announcements ?? this.announcements,
      dismissedBannerIds: dismissedBannerIds ?? this.dismissedBannerIds,
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }
}

/// خدمة مزامنة الأذكار المضافة والإشعارات الإدارية بالكيلوبايت مع تخزين دائم بدون إنترنت
class DynamicContentNotifier extends Notifier<DynamicContentState> {
  static const _kCacheKey = 'islam_dynamic_content_cache_v1';
  static const _kLegacySeenAnnKey = 'islam_seen_announcements_v1';
  // مفتاح نصي مشترك بين Flutter وخدمة الخلفية الأصلية في أندرويد (WorkManager) لمنع التكرار
  static const kSeenAnnCsvKey = 'islam_seen_ann_csv_v1';
  static const _kDismissedBannersKey = 'islam_dismissed_ann_banners_v1';

  bool _syncedOnceThisSession = false;
  DateTime? _lastSyncAttempt;

  @override
  DynamicContentState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return _loadCached(prefs);
  }

  DynamicContentState _loadCached(SharedPreferences prefs) {
    final dismissed =
        (prefs.getStringList(_kDismissedBannersKey) ?? const []).toSet();
    final raw = prefs.getString(_kCacheKey);
    if (raw == null || raw.isEmpty) {
      return DynamicContentState(dismissedBannerIds: dismissed);
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final ver = ((map['contentVersion'] as num?) ?? 0).toInt();
      final adhkar = (map['adhkar'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DynamicDhikrItem.fromJson)
          .where((d) => d.text.isNotEmpty)
          .toList(growable: false);
      final announcements = (map['announcements'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminAnnouncement.fromJson)
          .where((a) => a.title.isNotEmpty)
          .toList(growable: false);
      return DynamicContentState(
        contentVersion: ver,
        adhkar: List.unmodifiable(adhkar),
        announcements: List.unmodifiable(announcements),
        dismissedBannerIds: dismissed,
      );
    } catch (_) {
      return DynamicContentState(dismissedBannerIds: dismissed);
    }
  }

  Future<void> syncSilentlyOnce() async {
    if (_syncedOnceThisSession) return;
    _syncedOnceThisSession = true;
    await syncNow(notifyNewAnnouncements: true);
  }

  /// مزامنة خفيفة عند عودة المستخدم للتطبيق من الخلفية (بحد أدنى 90 ثانية بين الفحصين)
  Future<void> syncOnResume() async {
    final now = DateTime.now();
    if (_lastSyncAttempt != null &&
        now.difference(_lastSyncAttempt!) < const Duration(seconds: 90)) {
      return;
    }
    await syncNow(notifyNewAnnouncements: true);
  }

  Future<void> dismissAnnouncementBanner(String id) async {
    if (id.isEmpty) return;
    final next = {...state.dismissedBannerIds, id};
    state = state.copyWith(dismissedBannerIds: next);
    final prefs = ref.read(sharedPreferencesProvider);
    final list = next.toList(growable: false);
    await prefs.setStringList(
      _kDismissedBannersKey,
      list.length > 60 ? list.sublist(list.length - 60) : list,
    );
  }

  /// مزامنة خفيفة بالكيلوبايت مع الخادم (تعيد unchanged في ~35 بايت إن لم يتغيّر شيء)
  Future<void> syncNow({bool notifyNewAnnouncements = false}) async {
    if (state.isSyncing) return;
    _lastSyncAttempt = DateTime.now();
    state = state.copyWith(isSyncing: true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      try {
        await prefs.reload();
      } catch (_) {}

      final since = state.contentVersion;
      final uri = Uri.parse(
        '${AuthNotifier.apiOrigin}/api/sync?sinceVersion=$since',
      );
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        state = state.copyWith(isSyncing: false);
        return;
      }
      final body = await res.transform(utf8.decoder).join();
      final map = jsonDecode(body) as Map<String, dynamic>;
      if (map['unchanged'] == true) {
        // التأكد من تهيئة قائمة الإشعارات المقروءة حتى لو لم تتغير النسخة
        if (notifyNewAnnouncements) {
          await collectUnseenAnnouncements(prefs, state.announcements);
        }
        state = state.copyWith(isSyncing: false);
        return;
      }

      final newVersion = ((map['contentVersion'] as num?) ?? since).toInt();
      final adhkar = (map['adhkar'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DynamicDhikrItem.fromJson)
          .where((d) => d.text.isNotEmpty)
          .toList(growable: false);
      final announcements = (map['announcements'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdminAnnouncement.fromJson)
          .where((a) => a.title.isNotEmpty)
          .toList(growable: false);

      await prefs.setString(
        _kCacheKey,
        jsonEncode({
          'contentVersion': newVersion,
          'adhkar': adhkar.map((d) => d.toJson()).toList(growable: false),
          'announcements':
              announcements.map((a) => a.toJson()).toList(growable: false),
        }),
      );

      state = DynamicContentState(
        contentVersion: newVersion,
        adhkar: List.unmodifiable(adhkar),
        announcements: List.unmodifiable(announcements),
        dismissedBannerIds: state.dismissedBannerIds,
        isSyncing: false,
      );

      if (notifyNewAnnouncements) {
        await _notifyUnseenAnnouncements(prefs, announcements);
      }
    } catch (_) {
      state = state.copyWith(isSyncing: false);
    } finally {
      client.close(force: true);
    }
  }

  /// استخراج الإشعارات الجديدة غير المعروضة مسبقاً وتحديث السجل المشترك (قابل للاختبار الوحدوي)
  static Future<List<AdminAnnouncement>> collectUnseenAnnouncements(
    SharedPreferences prefs,
    List<AdminAnnouncement> announcements,
  ) async {
    final hasCsvKey = prefs.containsKey(kSeenAnnCsvKey);
    final hasLegacyKey = prefs.containsKey(_kLegacySeenAnnKey);
    final isFirstInit = !hasCsvKey && !hasLegacyKey;

    if (isFirstInit) {
      // في أول تهيئة فقط نسجّل الإشعارات الموجودة حالياً (ولو كانت فارغة) حتى تظهر كل الإشعارات اللاحقة فوراً
      final initialIds = announcements
          .map((a) => a.id.trim())
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
      await prefs.setString(kSeenAnnCsvKey, initialIds.join(','));
      return const [];
    }

    final seen = <String>{};
    if (hasCsvKey) {
      final raw = prefs.getString(kSeenAnnCsvKey) ?? '';
      for (final part in raw.split(',')) {
        final trimmed = part.trim();
        if (trimmed.isNotEmpty) seen.add(trimmed);
      }
    } else if (hasLegacyKey) {
      for (final id in prefs.getStringList(_kLegacySeenAnnKey) ?? const []) {
        final trimmed = id.trim();
        if (trimmed.isNotEmpty) seen.add(trimmed);
      }
    }

    final unseen = announcements
        .where((a) => a.id.isNotEmpty && !seen.contains(a.id))
        .toList(growable: false);

    if (unseen.isEmpty) {
      if (!hasCsvKey) {
        await prefs.setString(kSeenAnnCsvKey, seen.join(','));
      }
      return const [];
    }

    seen.addAll(unseen.map((a) => a.id));
    final trimmedList = seen.toList(growable: false);
    final capped = trimmedList.length > 80
        ? trimmedList.sublist(trimmedList.length - 80)
        : trimmedList;
    await prefs.setString(kSeenAnnCsvKey, capped.join(','));
    return unseen;
  }

  Future<void> _notifyUnseenAnnouncements(
    SharedPreferences prefs,
    List<AdminAnnouncement> announcements,
  ) async {
    final unseen = await collectUnseenAnnouncements(prefs, announcements);
    if (unseen.isEmpty) return;

    final notifService = ref.read(prayerNotificationServiceProvider);
    // عرض أحدث 3 إشعارات جديدة كإشعارات أندرويد حقيقية
    for (final item in unseen.take(3)) {
      await notifService.showInstantAdminNotification(
        title: item.title,
        body: item.body,
        payload: item.type == 'update' ? 'admin_update' : 'admin_general',
        notificationId: 94000 + (item.id.hashCode.abs() % 5000),
      );
    }
  }

  /// دمج الأذكار المتجددة المحمّلة بالكيلوبايت داخل حزمة الأذكار اليومية المحلية
  static AdhkarBundle mergeIntoBundle(
    AdhkarBundle base,
    List<DynamicDhikrItem> dynamicItems,
  ) {
    if (dynamicItems.isEmpty) return base;

    final byCategory = <String, List<DhikrItem>>{};
    final generalDynamic = <DhikrItem>[];
    final knownDailyIds = base.daily.map((c) => c.id).toSet();

    for (final d in dynamicItems) {
      final item = d.toDhikrItem();
      if (knownDailyIds.contains(d.categoryId)) {
        byCategory.putIfAbsent(d.categoryId, () => []).add(item);
      } else {
        generalDynamic.add(item);
      }
    }

    final updatedDaily = base.daily.map((cat) {
      final extras = byCategory[cat.id];
      if (extras == null || extras.isEmpty) return cat;
      return DhikrCategory(
        id: cat.id,
        title: cat.title,
        subtitle: cat.subtitle,
        iconKey: cat.iconKey,
        items: List<DhikrItem>.unmodifiable([...cat.items, ...extras]),
        supportsConciseMode: cat.supportsConciseMode,
      );
    }).toList();

    if (generalDynamic.isNotEmpty) {
      updatedDaily.add(
        DhikrCategory(
          id: 'dynamic',
          title: 'أذكار متجدّدة',
          subtitle: 'أذكار مختارة أُضيفت حديثاً بدون تحديث التطبيق',
          iconKey: 'auto_awesome',
          items: List<DhikrItem>.unmodifiable(generalDynamic),
          supportsConciseMode: false,
        ),
      );
    }

    return AdhkarBundle(
      daily: List<DhikrCategory>.unmodifiable(updatedDaily),
      hisnGroups: base.hisnGroups,
      kunooz: base.kunooz,
      quranicDuas: base.quranicDuas,
      prophetsDuas: base.prophetsDuas,
      propheticDuas: base.propheticDuas,
      tasbihPresets: base.tasbihPresets,
    );
  }
}

final dynamicContentProvider =
    NotifierProvider<DynamicContentNotifier, DynamicContentState>(
  DynamicContentNotifier.new,
);
