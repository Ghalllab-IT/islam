import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart' as adhan;

class QiblaInfo {
  const QiblaInfo({
    required this.bearingDegrees,
    required this.distanceKm,
    required this.directionLabelAr,
  });

  /// زاوية القبلة من الشمال الحقيقي باتجاه عقارب الساعة (0..360)
  final double bearingDegrees;

  /// المسافة التقريبية بالكيلومتر إلى الكعبة المشرفة
  final double distanceKm;

  /// الوصف الاتجاهي بالعربية (مثلاً: شمال غرب)
  final String directionLabelAr;
}

/// محرك حساب اتجاه القبلة والمسافة إلى مكة المكرمة محلياً 100% بدون إنترنت
class QiblaCalculator {
  const QiblaCalculator();

  static const double kaabaLatitude = 21.422487;
  static const double kaabaLongitude = 39.826206;
  static const double _earthRadiusKm = 6371.0;

  QiblaInfo calculate({
    required double latitude,
    required double longitude,
  }) {
    final bearing = adhan.Qibla.qibla(adhan.Coordinates(latitude, longitude));
    final normalizedBearing = ((bearing % 360) + 360) % 360;
    final distance = distanceToKaabaKm(
      latitude: latitude,
      longitude: longitude,
    );

    return QiblaInfo(
      bearingDegrees: normalizedBearing,
      distanceKm: distance,
      directionLabelAr: directionLabelForBearing(normalizedBearing),
    );
  }

  /// المسافة الكروية الدقيقة (Haversine) إلى الكعبة المشرفة بالكيلومتر
  static double distanceToKaabaKm({
    required double latitude,
    required double longitude,
  }) {
    final dLat = _toRad(kaabaLatitude - latitude);
    final dLon = _toRad(kaabaLongitude - longitude);
    final lat1 = _toRad(latitude);
    final lat2 = _toRad(kaabaLatitude);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  /// أقصر فرق زاوي بين اتجاه الهاتف الحالي وزاوية القبلة ضمن (-180..+180]
  /// القيمة الموجبة تعني: استدر يميناً (باتجاه عقارب الساعة)
  static double shortestDeltaDegrees({
    required double deviceHeading,
    required double qiblaBearing,
  }) {
    var diff = (qiblaBearing - deviceHeading) % 360;
    if (diff > 180) diff -= 360;
    if (diff <= -180) diff += 360;
    return diff;
  }

  static bool isAligned({
    required double deviceHeading,
    required double qiblaBearing,
    double toleranceDegrees = 3.0,
  }) {
    return shortestDeltaDegrees(
          deviceHeading: deviceHeading,
          qiblaBearing: qiblaBearing,
        ).abs() <=
        toleranceDegrees;
  }

  static String directionLabelForBearing(double degrees) {
    final d = ((degrees % 360) + 360) % 360;
    if (d >= 337.5 || d < 22.5) return 'شمال';
    if (d < 67.5) return 'شمال شرق';
    if (d < 112.5) return 'شرق';
    if (d < 157.5) return 'جنوب شرق';
    if (d < 202.5) return 'جنوب';
    if (d < 247.5) return 'جنوب غرب';
    if (d < 292.5) return 'غرب';
    return 'شمال غرب';
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;
}
