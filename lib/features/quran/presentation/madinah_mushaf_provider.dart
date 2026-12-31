import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/features/quran/data/madinah_mushaf_service.dart';
import 'package:islam/features/quran/domain/madinah_1405_models.dart';

final madinahMushafServiceProvider = Provider<MadinahMushafService>(
  (ref) => MadinahMushafService(),
);

/// فهرس مضلّعات آيات مصحف المدينة 1405هـ المدمج محلياً (~350 ك.ب)
final madinahPolygonIndexProvider =
    FutureProvider<MadinahPolygonIndex>((ref) async {
  return ref.watch(madinahMushafServiceProvider).loadPolygonIndex();
});

class MadinahMushafState {
  const MadinahMushafState({
    this.initialized = false,
    this.cachedPages = const {},
    this.loadingPages = const {},
    this.failedPages = const {},
    this.totalBytesOnDisk = 0,
    this.isBulkDownloading = false,
    this.isBulkPaused = false,
    this.bulkErrorMessage,
    this.offlineBannerDismissed = false,
  });

  final bool initialized;
  final Set<int> cachedPages;
  final Set<int> loadingPages;
  final Set<int> failedPages;
  final int totalBytesOnDisk;
  final bool isBulkDownloading;
  final bool isBulkPaused;
  final String? bulkErrorMessage;
  final bool offlineBannerDismissed;

  int get downloadedCount => cachedPages.length;
  bool get isComplete => downloadedCount >= MadinahMushafService.totalPages;
  double get progress =>
      (downloadedCount / MadinahMushafService.totalPages).clamp(0.0, 1.0);

  String get diskSizeLabel {
    if (totalBytesOnDisk <= 0) return '0 م.ب';
    final mb = totalBytesOnDisk / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} م.ب';
  }

  MadinahMushafState copyWith({
    bool? initialized,
    Set<int>? cachedPages,
    Set<int>? loadingPages,
    Set<int>? failedPages,
    int? totalBytesOnDisk,
    bool? isBulkDownloading,
    bool? isBulkPaused,
    String? bulkErrorMessage,
    bool clearBulkError = false,
    bool? offlineBannerDismissed,
  }) {
    return MadinahMushafState(
      initialized: initialized ?? this.initialized,
      cachedPages: cachedPages ?? this.cachedPages,
      loadingPages: loadingPages ?? this.loadingPages,
      failedPages: failedPages ?? this.failedPages,
      totalBytesOnDisk: totalBytesOnDisk ?? this.totalBytesOnDisk,
      isBulkDownloading: isBulkDownloading ?? this.isBulkDownloading,
      isBulkPaused: isBulkPaused ?? this.isBulkPaused,
      bulkErrorMessage: clearBulkError
          ? null
          : (bulkErrorMessage ?? this.bulkErrorMessage),
      offlineBannerDismissed:
          offlineBannerDismissed ?? this.offlineBannerDismissed,
    );
  }
}

class MadinahMushafNotifier extends Notifier<MadinahMushafState> {
  final Map<int, File> _fileCache = {};
  bool _cancelBulkRequested = false;

  @override
  MadinahMushafState build() {
    unawaited(_initScan());
    return const MadinahMushafState();
  }

  Future<void> _initScan() async {
    final service = ref.read(madinahMushafServiceProvider);
    final scan = await service.scanCache();
    state = state.copyWith(
      initialized: true,
      cachedPages: Set<int>.unmodifiable(scan.pages),
      totalBytesOnDisk: scan.totalBytes,
    );
  }

  File? cachedFileFor(int page) => _fileCache[page];

  /// طلب تحميل صفحة مفتوحة الآن + التحميل المسبق الذكي للصفحة السابقة والتالية (±1)
  Future<File?> ensurePageAndPrefetch(int page, {bool forceRetry = false}) async {
    final file = await _ensureSinglePage(page, forceRetry: forceRetry);
    if (file != null) {
      // تحميل مسبق هادئ للصفحة التالية والسابقة لتقليب فوري بلا انتظار
      if (page < MadinahMushafService.totalPages) {
        unawaited(_ensureSinglePage(page + 1, silent: true));
      }
      if (page > 1) {
        unawaited(_ensureSinglePage(page - 1, silent: true));
      }
    }
    return file;
  }

  Future<File?> _ensureSinglePage(
    int page, {
    bool silent = false,
    bool forceRetry = false,
  }) async {
    if (page < 1 || page > MadinahMushafService.totalPages) return null;

    final mem = _fileCache[page];
    if (mem != null && mem.existsSync()) {
      return mem;
    }

    final service = ref.read(madinahMushafServiceProvider);
    final disk = await service.getCachedPageFile(page);
    if (disk != null) {
      _fileCache[page] = disk;
      if (!state.cachedPages.contains(page)) {
        final nextCached = Set<int>.from(state.cachedPages)..add(page);
        state = state.copyWith(
          cachedPages: Set<int>.unmodifiable(nextCached),
        );
      }
      return disk;
    }

    if (!forceRetry && state.failedPages.contains(page) && silent) {
      return null;
    }

    if (!silent) {
      final nextLoading = Set<int>.from(state.loadingPages)..add(page);
      final nextFailed = Set<int>.from(state.failedPages)..remove(page);
      state = state.copyWith(
        loadingPages: Set<int>.unmodifiable(nextLoading),
        failedPages: Set<int>.unmodifiable(nextFailed),
      );
    }

    final downloaded = await service.ensurePageDownloaded(page);
    final nextLoading = Set<int>.from(state.loadingPages)..remove(page);

    if (downloaded != null) {
      _fileCache[page] = downloaded;
      int addedBytes = 0;
      try {
        addedBytes = await downloaded.length();
      } catch (_) {}
      final nextCached = Set<int>.from(state.cachedPages)..add(page);
      final nextFailed = Set<int>.from(state.failedPages)..remove(page);
      state = state.copyWith(
        cachedPages: Set<int>.unmodifiable(nextCached),
        loadingPages: Set<int>.unmodifiable(nextLoading),
        failedPages: Set<int>.unmodifiable(nextFailed),
        totalBytesOnDisk: state.totalBytesOnDisk + addedBytes,
      );
      return downloaded;
    } else {
      final nextFailed = Set<int>.from(state.failedPages)..add(page);
      state = state.copyWith(
        loadingPages: Set<int>.unmodifiable(nextLoading),
        failedPages: Set<int>.unmodifiable(nextFailed),
      );
      return null;
    }
  }

  /// بدء أو استئناف تحميل المصحف الكامل (604 صفحة) مع تخطي المحمّل مسبقاً
  Future<void> startOrResumeFullDownload() async {
    if (state.isBulkDownloading) return;
    _cancelBulkRequested = false;

    final service = ref.read(madinahMushafServiceProvider);
    final initialScan = await service.scanCache();
    final cached = Set<int>.from(initialScan.pages);
    int diskBytes = initialScan.totalBytes;

    final missing = <int>[
      for (int p = 1; p <= MadinahMushafService.totalPages; p++)
        if (!cached.contains(p)) p,
    ];

    if (missing.isEmpty) {
      state = state.copyWith(
        initialized: true,
        cachedPages: Set<int>.unmodifiable(cached),
        totalBytesOnDisk: diskBytes,
        isBulkDownloading: false,
        isBulkPaused: false,
        clearBulkError: true,
      );
      return;
    }

    state = state.copyWith(
      initialized: true,
      cachedPages: Set<int>.unmodifiable(cached),
      failedPages: const {},
      totalBytesOnDisk: diskBytes,
      isBulkDownloading: true,
      isBulkPaused: false,
      clearBulkError: true,
    );

    // تحميل متوازن عبر 4 مسارات متوازية ملائمة لشبكات الجوال مع استئناف ذري بالصفحة
    int cursor = 0;
    int consecutiveFailures = 0;

    Future<void> worker() async {
      while (!_cancelBulkRequested) {
        final idx = cursor++;
        if (idx >= missing.length) return;
        final page = missing[idx];
        final file = await service.ensurePageDownloaded(page);
        if (_cancelBulkRequested) return;
        if (file != null) {
          consecutiveFailures = 0;
          _fileCache[page] = file;
          int sz = 0;
          try {
            sz = await file.length();
          } catch (_) {}
          cached.add(page);
          diskBytes += sz;
          state = state.copyWith(
            cachedPages: Set<int>.unmodifiable(Set<int>.from(cached)),
            totalBytesOnDisk: diskBytes,
          );
        } else {
          consecutiveFailures++;
          if (consecutiveFailures >= 8) {
            _cancelBulkRequested = true;
            state = state.copyWith(
              isBulkDownloading: false,
              isBulkPaused: true,
              bulkErrorMessage:
                  'توقّف التحميل بسبب ضعف أو انقطاع الإنترنت — يمكنك الاستئناف من نفس الصفحة لاحقاً.',
            );
            return;
          }
        }
      }
    }

    await Future.wait([worker(), worker(), worker(), worker()]);

    if (state.isBulkDownloading) {
      final complete = cached.length >= MadinahMushafService.totalPages;
      state = state.copyWith(
        isBulkDownloading: false,
        isBulkPaused: !complete && _cancelBulkRequested,
        bulkErrorMessage: (!complete && !_cancelBulkRequested)
            ? 'تعذّر تحميل بعض الصفحات — اضغط استئناف لإكمال المتبقي.'
            : null,
      );
    }
  }

  void pauseFullDownload() {
    if (!state.isBulkDownloading) return;
    _cancelBulkRequested = true;
    state = state.copyWith(
      isBulkDownloading: false,
      isBulkPaused: true,
      clearBulkError: true,
    );
  }

  Future<void> deleteAllCachedPages() async {
    _cancelBulkRequested = true;
    final service = ref.read(madinahMushafServiceProvider);
    await service.clearAllCachedPages();
    _fileCache.clear();
    state = state.copyWith(
      cachedPages: const {},
      loadingPages: const {},
      failedPages: const {},
      totalBytesOnDisk: 0,
      isBulkDownloading: false,
      isBulkPaused: false,
      clearBulkError: true,
    );
  }

  void dismissOfflineBanner() {
    state = state.copyWith(offlineBannerDismissed: true);
  }

  void retryFailedPages(int currentPage) {
    state = state.copyWith(
      failedPages: const {},
      offlineBannerDismissed: false,
    );
    unawaited(ensurePageAndPrefetch(currentPage, forceRetry: true));
  }
}

final madinahMushafProvider =
    NotifierProvider<MadinahMushafNotifier, MadinahMushafState>(
  MadinahMushafNotifier.new,
);
