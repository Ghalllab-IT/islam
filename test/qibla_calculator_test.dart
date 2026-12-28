import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/qibla/domain/qibla_calculator.dart';

void main() {
  const calc = QiblaCalculator();

  group('QiblaCalculator astronomical accuracy', () {
    test('computes accurate Qibla bearing and distance for Sanaa, Riyadh, Cairo, and London', () {
      // صنعاء -> مكة (شمال غرب ~326 درجة، مسافة ~818 كم)
      final sanaa = calc.calculate(latitude: 15.3694, longitude: 44.1910);
      expect(sanaa.bearingDegrees, inInclusiveRange(320, 333));
      expect(sanaa.distanceKm, inInclusiveRange(780, 860));
      expect(sanaa.directionLabelAr, 'شمال غرب');

      // الرياض -> مكة (جنوب غرب ~244 درجة، مسافة جوية ~790 كم)
      final riyadh = calc.calculate(latitude: 24.7136, longitude: 46.6753);
      expect(riyadh.bearingDegrees, inInclusiveRange(240, 250));
      expect(riyadh.distanceKm, inInclusiveRange(760, 820));

      // القاهرة -> مكة (جنوب شرق ~136 درجة)
      final cairo = calc.calculate(latitude: 30.0444, longitude: 31.2357);
      expect(cairo.bearingDegrees, inInclusiveRange(130, 142));
      expect(cairo.directionLabelAr, 'جنوب شرق');

      // لندن -> مكة (جنوب شرق ~119 درجة)
      final london = calc.calculate(latitude: 51.5074, longitude: -0.1278);
      expect(london.bearingDegrees, inInclusiveRange(115, 123));
    });

    test('handles 0/360 wrap-around in shortestDeltaDegrees and ±3° alignment', () {
      expect(
        QiblaCalculator.shortestDeltaDegrees(
          deviceHeading: 358.5,
          qiblaBearing: 1.0,
        ),
        closeTo(2.5, 0.01),
      );
      expect(
        QiblaCalculator.shortestDeltaDegrees(
          deviceHeading: 2.0,
          qiblaBearing: 359.0,
        ),
        closeTo(-3.0, 0.01),
      );
      expect(
        QiblaCalculator.isAligned(deviceHeading: 358.5, qiblaBearing: 1.0),
        isTrue,
      );
      expect(
        QiblaCalculator.isAligned(deviceHeading: 340.0, qiblaBearing: 1.0),
        isFalse,
      );
    });
  });
}
