import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/features/quran/domain/madinah_1405_models.dart';
import 'package:path_provider/path_provider.dart';

/// خدمة تحميل وتخزين صفحات مصحف المدينة النبوية 1405هـ محلياً (WebP عالية الدقة شفافة الخلفية)
/// - تحميل فوري عند الطلب للصفحة المفتوحة + تحميل مسبق للصفحة السابقة والتالية
/// - تخزين محلي دائم بكتابة ذرية (Atomic rename) تمنع تلف أي صفحة عند انقطاع الإنترنت
/// - إدارة تحميل المصحف الكامل (604 صفحة) مع إيقاف مؤقت واستئناف وحذف لتوفير المساحة
class MadinahMushafService {
  MadinahMushafService({
    this.baseUrl = AppBranding.mushafMadinahBaseUrl,
  });

  static const int totalPages = 604;
  static const String _folderName = 'mushaf_madinah_1405_v1';
  static const String _polygonsAssetPath =
      'assets/data/madinah_1405_polygons.json.gz';

  final String baseUrl;

  Directory? _cacheDir;
  MadinahPolygonIndex? _cachedPolygons;
  final Map<int, Future<File?>> _inFlight = {};

  Future<MadinahPolygonIndex> loadPolygonIndex() async {
    final existing = _cachedPolygons;
    if (existing != null) return existing;
    final data = await rootBundle.load(_polygonsAssetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final index = MadinahPolygonIndex.fromGzippedBytes(bytes);
    _cachedPolygons = index;
    return index;
  }

  Future<Directory?> _resolveCacheDir() async {
    if (kIsWeb) return null;
    if (_cacheDir != null) return _cacheDir;
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/$_folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  static String pageFileName(int page) =>
      '${page.clamp(1, totalPages).toString().padLeft(3, '0')}.webp';

  Uri pageDownloadUri(int page) => Uri.parse('$baseUrl/${pageFileName(page)}');

  Future<File?> getCachedPageFile(int page) async {
    if (kIsWeb || page < 1 || page > totalPages) return null;
    final dir = await _resolveCacheDir();
    if (dir == null) return null;
    final file = File('${dir.path}/${pageFileName(page)}');
    if (await file.exists()) {
      final len = await file.length();
      if (len > 512) return file;
      // تنظيف أي ملف غير مكتمل
      try {
        await file.delete();
      } catch (_) {}
    }
    return null;
  }

  /// مسح الصفحات المحمّلة محلياً وحساب المساحة المستهلكة بالبايت
  Future<({Set<int> pages, int totalBytes})> scanCache() async {
    if (kIsWeb) return (pages: const <int>{}, totalBytes: 0);
    final dir = await _resolveCacheDir();
    if (dir == null || !await dir.exists()) {
      return (pages: const <int>{}, totalBytes: 0);
    }
    final pages = <int>{};
    int totalBytes = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.isEmpty
          ? ''
          : entity.uri.pathSegments.last;
      if (!name.endsWith('.webp')) continue;
      final numPart = name.substring(0, name.length - 5);
      final p = int.tryParse(numPart);
      if (p == null || p < 1 || p > totalPages) continue;
      try {
        final len = await entity.length();
        if (len > 512) {
          pages.add(p);
          totalBytes += len;
        }
      } catch (_) {}
    }
    return (pages: pages, totalBytes: totalBytes);
  }

  /// تحميل صفحة واحدة وتخزينها محلياً بكتابة ذرية آمنة (تمنع تكرار الطلب لنفس الصفحة)
  Future<File?> ensurePageDownloaded(int page) async {
    if (kIsWeb || page < 1 || page > totalPages) return null;
    final cached = await getCachedPageFile(page);
    if (cached != null) return cached;

    final existing = _inFlight[page];
    if (existing != null) return existing;

    final future = _downloadPageInternal(page);
    _inFlight[page] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(page);
    }
  }

  Future<File?> _downloadPageInternal(int page) async {
    final dir = await _resolveCacheDir();
    if (dir == null) return null;
    final target = File('${dir.path}/${pageFileName(page)}');
    final tmp = File('${dir.path}/${pageFileName(page)}.tmp');

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client
          .getUrl(pageDownloadUri(page))
          .timeout(const Duration(seconds: 12));
      req.headers.set(HttpHeaders.acceptHeader, 'image/webp, */*');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;

      final bytes = <int>[];
      await for (final chunk in res) {
        bytes.addAll(chunk);
      }

      // التحقق من ترويسة RIFF..WEBP وصلاحية الملف
      if (bytes.length < 512 ||
          bytes[0] != 0x52 ||
          bytes[1] != 0x49 ||
          bytes[2] != 0x46 ||
          bytes[3] != 0x46) {
        return null;
      }

      await tmp.writeAsBytes(bytes, flush: true);
      if (await target.exists()) {
        await target.delete();
      }
      await tmp.rename(target.path);
      return target;
    } catch (_) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// حذف جميع صفحات مصحف المدينة المحمّلة محلياً لتوفير المساحة
  Future<void> clearAllCachedPages() async {
    if (kIsWeb) return;
    final dir = await _resolveCacheDir();
    if (dir == null || !await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {}
    }
  }
}
