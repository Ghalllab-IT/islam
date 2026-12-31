import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

/// إحداثيات آية واحدة على صفحة مصحف المدينة النبوية 1405هـ
/// تدعم تعدد الأسطر (كل سطر يمثّل مضلّعاً مستقلاً حتى لا تتشابك الأسطر عند التظليل)
class MadinahAyahPolygon {
  const MadinahAyahPolygon({
    required this.surahNumber,
    required this.ayahNumber,
    required this.subpaths,
  });

  final int surahNumber;
  final int ayahNumber;

  /// قائمة مضلّعات بمدى مُطبّع [0..1, 0..1] بالنسبة لمساحة الصفحة الفعلية
  final List<List<Offset>> subpaths;

  String get key => '$surahNumber:$ayahNumber';

  /// اختبار هل النقطة المطبّعة [0..1, 0..1] تقع داخل أي سطر من أسطر هذه الآية
  bool containsNormalized(Offset p) {
    for (final poly in subpaths) {
      if (_pointInPolygon(p, poly)) return true;
    }
    return false;
  }

  /// أقرب مسافة من النقطة إلى مربّع إحاطة أي مضلّع للآية (لتسامح بسيط مع حواف التشكيل)
  double minBoundsDistanceSquared(Offset p) {
    double best = double.infinity;
    for (final poly in subpaths) {
      if (poly.isEmpty) continue;
      double minX = poly.first.dx, maxX = poly.first.dx;
      double minY = poly.first.dy, maxY = poly.first.dy;
      for (final pt in poly) {
        if (pt.dx < minX) minX = pt.dx;
        if (pt.dx > maxX) maxX = pt.dx;
        if (pt.dy < minY) minY = pt.dy;
        if (pt.dy > maxY) maxY = pt.dy;
      }
      final dx = p.dx < minX
          ? minX - p.dx
          : (p.dx > maxX ? p.dx - maxX : 0.0);
      final dy = p.dy < minY
          ? minY - p.dy
          : (p.dy > maxY ? p.dy - maxY : 0.0);
      final d2 = dx * dx + dy * dy;
      if (d2 < best) best = d2;
    }
    return best;
  }

  static bool _pointInPolygon(Offset p, List<Offset> poly) {
    if (poly.length < 3) return false;
    bool inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].dx;
      final yi = poly[i].dy;
      final xj = poly[j].dx;
      final yj = poly[j].dy;
      final intersect = ((yi > p.dy) != (yj > p.dy)) &&
          (p.dx < (xj - xi) * (p.dy - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }
}

/// فهرس كامل لإحداثيات جميع آيات مصحف المدينة النبوية 1405هـ (604 صفحة • 6,236 آية)
class MadinahPolygonIndex {
  const MadinahPolygonIndex({
    required this.pages,
    this.aspectRatio = defaultAspectRatio,
  });

  static const double defaultAspectRatio = 345.0 / 550.0;

  /// خريطة رقم الصفحة (1..604) ← قائمة مضلّعات الآيات على تلك الصفحة
  final Map<int, List<MadinahAyahPolygon>> pages;
  final double aspectRatio;

  List<MadinahAyahPolygon> polygonsOnPage(int page) =>
      pages[page] ?? const [];

  MadinahAyahPolygon? polygonForAyah(
    int page,
    int surahNumber,
    int ayahNumber,
  ) {
    final list = pages[page];
    if (list == null) return null;
    for (final item in list) {
      if (item.surahNumber == surahNumber && item.ayahNumber == ayahNumber) {
        return item;
      }
    }
    return null;
  }

  MadinahAyahPolygon? polygonForKey(int page, String? ayahKey) {
    if (ayahKey == null || ayahKey.isEmpty) return null;
    final parts = ayahKey.split(':');
    if (parts.length != 2) return null;
    final s = int.tryParse(parts[0]);
    final a = int.tryParse(parts[1]);
    if (s == null || a == null) return null;
    return polygonForAyah(page, s, a);
  }

  /// تحديد الآية المضغوط عليها بدقة (يدعم السماح بهامش بسيط حول التشكيل)
  MadinahAyahPolygon? hitTest(int page, Offset normalizedPoint) {
    final list = pages[page];
    if (list == null || list.isEmpty) return null;

    // 1. فحص دقيق داخل المضلّعات
    for (final item in list) {
      if (item.containsNormalized(normalizedPoint)) {
        return item;
      }
    }

    // 2. هامش تسامح خفيف (2.2% من الصفحة) للضغط فوق الحركات أو رأس الآية
    MadinahAyahPolygon? closest;
    double bestDist2 = 0.022 * 0.022;
    for (final item in list) {
      final d2 = item.minBoundsDistanceSquared(normalizedPoint);
      if (d2 < bestDist2) {
        bestDist2 = d2;
        closest = item;
      }
    }
    return closest;
  }

  /// فك ضغط وتحليل ملف assets/data/madinah_1405_polygons.json.gz
  factory MadinahPolygonIndex.fromGzippedBytes(List<int> gzippedBytes) {
    final rawBytes = gzip.decode(gzippedBytes);
    final decoded = jsonDecode(utf8.decode(rawBytes)) as Map<String, dynamic>;
    return MadinahPolygonIndex.fromCompactJson(decoded);
  }

  factory MadinahPolygonIndex.fromCompactJson(Map<String, dynamic> json) {
    final scale = ((json['coordScale'] as num?) ?? 1000).toDouble();
    final ratio =
        ((json['aspectRatio'] as num?) ?? defaultAspectRatio).toDouble();
    final rawPages = (json['pages'] as List<dynamic>? ?? const []);
    final map = <int, List<MadinahAyahPolygon>>{};

    for (int i = 0; i < rawPages.length; i++) {
      final pageNum = i + 1;
      final rawEntries = rawPages[i] as List<dynamic>;
      final pagePolys = <MadinahAyahPolygon>[];
      for (final rawEntry in rawEntries) {
        final arr = rawEntry as List<dynamic>;
        final surah = (arr[0] as num).toInt();
        final ayah = (arr[1] as num).toInt();
        final rawSubs = arr[2] as List<dynamic>;
        final subpaths = <List<Offset>>[];
        for (final rawSub in rawSubs) {
          final flat = rawSub as List<dynamic>;
          final pts = <Offset>[];
          for (int k = 0; k + 1 < flat.length; k += 2) {
            pts.add(
              Offset(
                (flat[k] as num).toDouble() / scale,
                (flat[k + 1] as num).toDouble() / scale,
              ),
            );
          }
          if (pts.length >= 3) {
            subpaths.add(List<Offset>.unmodifiable(pts));
          }
        }
        pagePolys.add(
          MadinahAyahPolygon(
            surahNumber: surah,
            ayahNumber: ayah,
            subpaths: List<List<Offset>>.unmodifiable(subpaths),
          ),
        );
      }
      map[pageNum] = List<MadinahAyahPolygon>.unmodifiable(pagePolys);
    }

    return MadinahPolygonIndex(
      pages: Map<int, List<MadinahAyahPolygon>>.unmodifiable(map),
      aspectRatio: ratio,
    );
  }

  /// محلّل مساعد لصيغتي quran-svg الخام معاً:
  /// 1) صيغة النقاط للصفحتين 1–2: "244.24,157.50 244.24,191.50 ..."
  /// 2) صيغة مسارات SVG المتعددة للصفحات 3–604: "M x y L x y ... Z M ... Z"
  static List<List<Offset>> parseRawPolygonString(
    String raw, {
    double viewBoxX = 0,
    double viewBoxY = 0,
    double viewBoxWidth = 345.0,
    double viewBoxHeight = 550.0,
  }) {
    final s = raw.trim();
    if (s.isEmpty) return const [];

    final subpaths = <List<Offset>>[];
    Offset normalize(double x, double y) => Offset(
          ((x - viewBoxX) / viewBoxWidth).clamp(0.0, 1.0),
          ((y - viewBoxY) / viewBoxHeight).clamp(0.0, 1.0),
        );

    if (s.startsWith('M') || s.startsWith('m')) {
      final tokenRegex = RegExp(r'[MLZmlz]|-?\d+(?:\.\d+)?');
      final tokens = tokenRegex.allMatches(s).map((m) => m.group(0)!).toList();
      var current = <Offset>[];
      int i = 0;
      while (i < tokens.length) {
        final tok = tokens[i];
        if (tok == 'M' || tok == 'm') {
          if (current.length >= 3) {
            subpaths.add(List<Offset>.unmodifiable(current));
          }
          current = <Offset>[];
          i++;
          continue;
        }
        if (tok == 'Z' || tok == 'z') {
          if (current.length >= 3) {
            subpaths.add(List<Offset>.unmodifiable(current));
          }
          current = <Offset>[];
          i++;
          continue;
        }
        if (tok == 'L' || tok == 'l') {
          i++;
          continue;
        }
        if (i + 1 < tokens.length) {
          final x = double.tryParse(tok);
          final y = double.tryParse(tokens[i + 1]);
          if (x != null && y != null) {
            current.add(normalize(x, y));
          }
          i += 2;
        } else {
          i++;
        }
      }
      if (current.length >= 3) {
        subpaths.add(List<Offset>.unmodifiable(current));
      }
    } else {
      final pts = <Offset>[];
      for (final pair in s.split(RegExp(r'\s+'))) {
        final parts = pair.split(',');
        if (parts.length == 2) {
          final x = double.tryParse(parts[0]);
          final y = double.tryParse(parts[1]);
          if (x != null && y != null) {
            pts.add(normalize(x, y));
          }
        }
      }
      if (pts.length >= 3) {
        subpaths.add(List<Offset>.unmodifiable(pts));
      }
    }

    return subpaths;
  }

  /// بناء `Path` جاهز للرسم على مساحة الصفحة المعروضة بحواف ناعمة
  static Path buildScaledPath(
    List<List<Offset>> subpaths,
    Size pageSize,
  ) {
    final path = Path();
    for (final poly in subpaths) {
      if (poly.length < 3) continue;
      // تقريب المستطيل البسيط بزاوية ناعمة جميلة للتظليل
      if (poly.length == 4 && _isAxisAlignedRect(poly)) {
        double minX = poly.first.dx, maxX = poly.first.dx;
        double minY = poly.first.dy, maxY = poly.first.dy;
        for (final pt in poly) {
          minX = math.min(minX, pt.dx);
          maxX = math.max(maxX, pt.dx);
          minY = math.min(minY, pt.dy);
          maxY = math.max(maxY, pt.dy);
        }
        final rect = Rect.fromLTRB(
          minX * pageSize.width,
          minY * pageSize.height,
          maxX * pageSize.width,
          maxY * pageSize.height,
        );
        path.addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)));
      } else {
        path.moveTo(
          poly.first.dx * pageSize.width,
          poly.first.dy * pageSize.height,
        );
        for (int i = 1; i < poly.length; i++) {
          path.lineTo(
            poly[i].dx * pageSize.width,
            poly[i].dy * pageSize.height,
          );
        }
        path.close();
      }
    }
    return path;
  }

  static bool _isAxisAlignedRect(List<Offset> poly) {
    final xs = poly.map((p) => (p.dx * 1000).round()).toSet();
    final ys = poly.map((p) => (p.dy * 1000).round()).toSet();
    return xs.length == 2 && ys.length == 2;
  }
}
