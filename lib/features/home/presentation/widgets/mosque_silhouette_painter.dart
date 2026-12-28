import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:islam/core/theme/prayer_sky_palette.dart';

/// رسم متجهي احترافي لخلفية المسجد والسماء المتفاعلة مع وقت الصلاة (فجر/شروق/ظهر/عصر/مغرب/عشاء)
class MosqueSilhouettePainter extends CustomPainter {
  const MosqueSilhouettePainter({required this.palette});

  final PrayerSkyPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. تدرج السماء الرئيسي
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: palette.skyColors,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // 2. العناصر السماوية (هلال/نجوم أو شمس دافئة)
    _drawCelestial(canvas, size);

    // 3. تلال بعيدة ناعمة لإضافة عمق بصري
    final hillPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.25, h * 0.69, w * 0.52, h * 0.77)
      ..quadraticBezierTo(w * 0.78, h * 0.83, w, h * 0.72)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()..color = palette.mosqueFarColor.withValues(alpha: 0.45),
    );

    // 4. طبقة المسجد الخلفية البعيدة
    _drawFarMosqueLayer(canvas, size);

    // 5. طبقة المسجد الأمامية (قباب + مئذنتان + أقواس إسلامية + نوافذ دافئة)
    _drawNearMosqueLayer(canvas, size);
  }

  void _drawCelestial(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (palette.celestialBody) {
      case CelestialBody.crescentAndStars:
      case CelestialBody.fullMoonAndStars:
        // نجوم هادئة متناثرة
        final starPaint = Paint()
          ..color = palette.celestialColor.withValues(alpha: 0.65);
        const stars = [
          Offset(0.12, 0.14),
          Offset(0.24, 0.24),
          Offset(0.38, 0.12),
          Offset(0.62, 0.16),
          Offset(0.78, 0.22),
          Offset(0.88, 0.13),
          Offset(0.18, 0.36),
          Offset(0.84, 0.35),
          Offset(0.50, 0.09),
        ];
        for (int i = 0; i < stars.length; i++) {
          final radius = (i % 3 == 0) ? 1.8 : 1.1;
          canvas.drawCircle(
            Offset(w * stars[i].dx, h * stars[i].dy),
            radius,
            starPaint,
          );
        }

        // هلال ناعم مع هالة مضيئة
        final moonCenter = Offset(w * 0.16, h * 0.24);
        canvas.drawCircle(
          moonCenter,
          24,
          Paint()
            ..color = palette.celestialColor.withValues(alpha: 0.14)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        final crescentPath = Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moonCenter, radius: 13)),
          Path()
            ..addOval(
              Rect.fromCircle(
                center: moonCenter.translate(5, -3),
                radius: 11.5,
              ),
            ),
        );
        canvas.drawPath(
          crescentPath,
          Paint()..color = palette.celestialColor.withValues(alpha: 0.92),
        );
        break;

      case CelestialBody.risingSun:
      case CelestialBody.settingSun:
        final sunCenter = Offset(
          palette.celestialBody == CelestialBody.settingSun ? w * 0.16 : w * 0.84,
          h * 0.66,
        );
        canvas.drawCircle(
          sunCenter,
          62,
          Paint()
            ..shader = RadialGradient(
              colors: [
                palette.celestialColor.withValues(alpha: 0.55),
                palette.celestialColor.withValues(alpha: 0.16),
                palette.celestialColor.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: sunCenter, radius: 62)),
        );
        canvas.drawCircle(
          sunCenter,
          22,
          Paint()..color = palette.celestialColor.withValues(alpha: 0.88),
        );
        break;

      case CelestialBody.noonSun:
      case CelestialBody.afternoonSun:
        final sunCenter = Offset(
          palette.celestialBody == CelestialBody.noonSun ? w * 0.50 : w * 0.22,
          palette.celestialBody == CelestialBody.noonSun ? h * 0.20 : h * 0.36,
        );
        canvas.drawCircle(
          sunCenter,
          56,
          Paint()
            ..shader = RadialGradient(
              colors: [
                palette.celestialColor.withValues(alpha: 0.36),
                palette.celestialColor.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: sunCenter, radius: 56)),
        );
        break;
    }
  }

  void _drawFarMosqueLayer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = palette.mosqueFarColor.withValues(alpha: 0.72);

    // قبة جانبية يمنى بعيدة
    final rightDome = Path()
      ..moveTo(w * 0.64, h)
      ..lineTo(w * 0.64, h * 0.73)
      ..quadraticBezierTo(w * 0.73, h * 0.56, w * 0.82, h * 0.73)
      ..lineTo(w * 0.82, h)
      ..close();
    canvas.drawPath(rightDome, paint);

    // قبة جانبية يسرى بعيدة
    final leftDome = Path()
      ..moveTo(w * 0.18, h)
      ..lineTo(w * 0.18, h * 0.75)
      ..quadraticBezierTo(w * 0.27, h * 0.59, w * 0.36, h * 0.75)
      ..lineTo(w * 0.36, h)
      ..close();
    canvas.drawPath(leftDome, paint);
  }

  void _drawNearMosqueLayer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final basePaint = Paint()..color = palette.mosqueNearColor;
    final accentPaint = Paint()
      ..color = palette.mosqueAccentColor.withValues(alpha: 0.88)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    // قاعدة مبنى المسجد
    final baseTop = h * 0.84;
    canvas.drawRect(Rect.fromLTWH(0, baseTop, w, h - baseTop), basePaint);

    // القبة الوسطى الرئيسية (شكل قبة إسلامية مدببة)
    final domeCenterX = w * 0.50;
    final domeHalfW = w * 0.15;
    final domePeakY = h * 0.67;
    final mainDome = Path()
      ..moveTo(domeCenterX - domeHalfW, baseTop + 2)
      ..cubicTo(
        domeCenterX - domeHalfW,
        h * 0.73,
        domeCenterX - domeHalfW * 0.45,
        h * 0.70,
        domeCenterX,
        domePeakY,
      )
      ..cubicTo(
        domeCenterX + domeHalfW * 0.45,
        h * 0.70,
        domeCenterX + domeHalfW,
        h * 0.73,
        domeCenterX + domeHalfW,
        baseTop + 2,
      )
      ..close();
    canvas.drawPath(mainDome, basePaint);
    _drawFinial(canvas, Offset(domeCenterX, domePeakY), 8.5, accentPaint);

    // قباب صغيرة مرافقة
    _drawSmallDome(canvas, w * 0.29, baseTop + 2, w * 0.08, h * 0.74, basePaint, accentPaint);
    _drawSmallDome(canvas, w * 0.71, baseTop + 2, w * 0.08, h * 0.74, basePaint, accentPaint);

    // المئذنة اليسرى واليمنى
    _drawMinaret(canvas, w * 0.11, h * 0.54, baseTop + 2, w * 0.036, basePaint, accentPaint);
    _drawMinaret(canvas, w * 0.89, h * 0.54, baseTop + 2, w * 0.036, basePaint, accentPaint);

    // أقواس نوافذ المسجد المضيئة بلطف
    final windowGlow = Paint()
      ..color = palette.mosqueAccentColor.withValues(alpha: 0.28);
    const windowPositions = [0.22, 0.30, 0.38, 0.50, 0.62, 0.70, 0.78];
    for (final xRatio in windowPositions) {
      final isCenter = (xRatio - 0.50).abs() < 0.01;
      final archW = isCenter ? 16.0 : 9.5;
      final archH = isCenter ? 22.0 : 14.0;
      final cx = w * xRatio;
      final bottom = h * 0.94;
      final arch = Path()
        ..moveTo(cx - archW / 2, bottom)
        ..lineTo(cx - archW / 2, bottom - archH * 0.58)
        ..quadraticBezierTo(cx, bottom - archH * 1.15, cx + archW / 2, bottom - archH * 0.58)
        ..lineTo(cx + archW / 2, bottom)
        ..close();
      canvas.drawPath(arch, windowGlow);
    }
  }

  void _drawSmallDome(
    Canvas canvas,
    double cx,
    double baseY,
    double halfW,
    double peakY,
    Paint fill,
    Paint accent,
  ) {
    final path = Path()
      ..moveTo(cx - halfW, baseY)
      ..quadraticBezierTo(cx, peakY - (baseY - peakY) * 0.35, cx + halfW, baseY)
      ..close();
    canvas.drawPath(path, fill);
    _drawFinial(canvas, Offset(cx, peakY + 4), 6.5, accent);
  }

  void _drawMinaret(
    Canvas canvas,
    double cx,
    double topY,
    double bottomY,
    double width,
    Paint fill,
    Paint accent,
  ) {
    final halfW = width / 2;
    final shaftTop = topY + 20;

    // جسم المئذنة
    canvas.drawRect(
      Rect.fromLTRB(cx - halfW, shaftTop, cx + halfW, bottomY),
      fill,
    );

    // شرفة المئذنة (الجامور)
    final balconyY = shaftTop + (bottomY - shaftTop) * 0.26;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, balconyY),
          width: width * 1.55,
          height: 5.5,
        ),
        const Radius.circular(2),
      ),
      fill,
    );

    // قمة المئذنة المدببة
    final spire = Path()
      ..moveTo(cx - halfW * 1.05, shaftTop)
      ..lineTo(cx, topY)
      ..lineTo(cx + halfW * 1.05, shaftTop)
      ..close();
    canvas.drawPath(spire, fill);

    _drawFinial(canvas, Offset(cx, topY), 7, accent);
  }

  void _drawFinial(Canvas canvas, Offset tip, double height, Paint paint) {
    canvas.drawLine(tip, tip.translate(0, -height), paint);
    final crescentRect = Rect.fromCircle(
      center: tip.translate(0, -height - 3.5),
      radius: 3.2,
    );
    canvas.drawArc(crescentRect, math.pi * 0.25, math.pi * 1.5, false, paint);
  }

  @override
  bool shouldRepaint(covariant MosqueSilhouettePainter oldDelegate) {
    return oldDelegate.palette != palette;
  }
}
