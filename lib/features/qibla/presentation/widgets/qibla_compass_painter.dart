import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';

enum QiblaCompassStyle {
  classic('classic', 'كلاسيكي زمردي'),
  modern('modern', 'حديث هادئ'),
  astral('astral', 'ليلي فلكي');

  const QiblaCompassStyle(this.key, this.arabicName);
  final String key;
  final String arabicName;

  static QiblaCompassStyle fromKey(String? key) =>
      QiblaCompassStyle.values.firstWhere(
        (s) => s.key == key,
        orElse: () => QiblaCompassStyle.classic,
      );
}

/// رسّام بوصلة القبلة الاحترافية بثلاثة أنماط فنية + توهّج عند التطابق التام
class QiblaCompassPainter extends CustomPainter {
  const QiblaCompassPainter({
    required this.headingDegrees,
    required this.qiblaBearingDegrees,
    required this.style,
    required this.isAligned,
    required this.isDark,
    required this.hasSensor,
  });

  final double headingDegrees;
  final double qiblaBearingDegrees;
  final QiblaCompassStyle style;
  final bool isAligned;
  final bool isDark;
  final bool hasSensor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 14;

    final (
      Color bgTop,
      Color bgBottom,
      Color ringColor,
      Color tickColor,
      Color labelColor,
      Color accent,
    ) = switch (style) {
      QiblaCompassStyle.classic => (
          isDark ? const Color(0xFF0E2924) : const Color(0xFF0A4D40),
          isDark ? const Color(0xFF081A17) : const Color(0xFF0D6E5B),
          AppColors.goldDark,
          Colors.white.withValues(alpha: 0.45),
          Colors.white,
          AppColors.goldDark,
        ),
      QiblaCompassStyle.modern => (
          isDark ? AppColors.darkCard : Colors.white,
          isDark ? AppColors.navySurfaceElevated : const Color(0xFFF3F7F6),
          isDark ? AppColors.emeraldLight : AppColors.emerald,
          (isDark ? Colors.white : AppColors.navyDeep).withValues(alpha: 0.25),
          isDark ? Colors.white : AppColors.navyDeep,
          isDark ? AppColors.emeraldLight : AppColors.emerald,
        ),
      QiblaCompassStyle.astral => (
          const Color(0xFF0A1628),
          const Color(0xFF142A48),
          const Color(0xFFE8C46A),
          Colors.white.withValues(alpha: 0.35),
          const Color(0xFFF8F4EA),
          const Color(0xFFE8C46A),
        ),
    };

    // توهّج خارجي ذهبي/زمردي عند التطابق التام مع القبلة
    if (isAligned && hasSensor) {
      final glowPaint = Paint()
        ..color = AppColors.goldDark.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22);
      canvas.drawCircle(center, radius + 8, glowPaint);
    }

    // خلفية القرص الدائري
    final dialPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bgTop, bgBottom],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, dialPaint);

    // الإطار الخارجي
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isAligned && hasSensor ? 3.5 : 2.2
        ..color = isAligned && hasSensor
            ? AppColors.goldDark
            : ringColor.withValues(alpha: 0.65),
    );

    // تدوير القرص حسب اتجاه الهاتف (في الوضع البديل بدون مستشعر نثبّت الشمال للأعلى)
    final dialRotationRad =
        hasSensor ? (-headingDegrees * math.pi / 180.0) : 0.0;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(dialRotationRad);

    // زخرفة هندسية إسلامية خفيفة في النمط الكلاسيكي أو الفلكي
    if (style == QiblaCompassStyle.classic ||
        style == QiblaCompassStyle.astral) {
      final starPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = ringColor.withValues(alpha: 0.18);
      final innerR = radius * 0.56;
      for (int k = 0; k < 2; k++) {
        final path = Path();
        for (int i = 0; i < 4; i++) {
          final angle = (i * 90 + k * 45) * math.pi / 180;
          final pt = Offset(math.cos(angle) * innerR, math.sin(angle) * innerR);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, starPaint);
      }
    }

    // تدريجات الدرجات (72 شرطة كل 5 درجات)
    for (int i = 0; i < 72; i++) {
      final deg = i * 5;
      final rad = (deg - 90) * math.pi / 180.0;
      final isMajor = deg % 90 == 0;
      final isMid = deg % 30 == 0;
      final len = isMajor ? 14.0 : (isMid ? 9.5 : 5.0);
      final p1 = Offset(
        math.cos(rad) * (radius - 6),
        math.sin(rad) * (radius - 6),
      );
      final p2 = Offset(
        math.cos(rad) * (radius - 6 - len),
        math.sin(rad) * (radius - 6 - len),
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = isMajor ? 2.2 : (isMid ? 1.4 : 0.9)
          ..strokeCap = StrokeCap.round
          ..color = deg == 0
              ? const Color(0xFFE55353)
              : (isMajor ? ringColor : tickColor),
      );
    }

    // رموز الجهات الأربع (ش / شر / ج / غ)
    const cardinals = [
      (0.0, 'ش', true),
      (90.0, 'شر', false),
      (180.0, 'ج', false),
      (270.0, 'غ', false),
    ];
    for (final (deg, text, isNorth) in cardinals) {
      final rad = (deg - 90) * math.pi / 180.0;
      final pos = Offset(
        math.cos(rad) * (radius - 32),
        math.sin(rad) * (radius - 32),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: isNorth ? 15 : 13,
            fontWeight: FontWeight.w700,
            color: isNorth
                ? const Color(0xFFFF6B6B)
                : labelColor.withValues(alpha: 0.85),
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(-dialRotationRad);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // سهم القبلة المتجه بدقة نحو الكعبة المشرفة
    final qiblaRad = (qiblaBearingDegrees - 90) * math.pi / 180.0;
    canvas.save();
    canvas.rotate(qiblaRad + math.pi / 2);

    // إبرة القبلة الرئيسية (تتجه نحو الأعلى المحلي داخل الدوران)
    final needleLength = radius - 38;
    final needlePath = Path()
      ..moveTo(0, -needleLength)
      ..lineTo(11, 0)
      ..lineTo(0, 18)
      ..lineTo(-11, 0)
      ..close();

    final needleColor = isAligned && hasSensor ? AppColors.goldDark : accent;
    canvas.drawPath(
      needlePath,
      Paint()
        ..color = needleColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -needleLength)
        ..lineTo(11, 0)
        ..lineTo(0, 0)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    // رمز الكعبة المصغّر عند طرف سهم القبلة
    final kaabaCenter = Offset(0, -radius + 18);
    final kaabaRect = Rect.fromCenter(center: kaabaCenter, width: 20, height: 20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaabaRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFF1A1A1A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaabaRect, const Radius.circular(4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = AppColors.goldDark,
    );
    // شريط الكسوة الذهبي على رمز الكعبة
    canvas.drawLine(
      Offset(kaabaRect.left + 2, kaabaRect.top + 6),
      Offset(kaabaRect.right - 2, kaabaRect.top + 6),
      Paint()
        ..strokeWidth = 2.0
        ..color = AppColors.goldDark,
    );

    canvas.restore(); // نهاية سهم القبلة
    canvas.restore(); // نهاية تدوير القرص

    // الدائرة المركزية الأنيقة
    canvas.drawCircle(
      center,
      11,
      Paint()..color = isAligned && hasSensor ? AppColors.goldDark : ringColor,
    );
    canvas.drawCircle(
      center,
      5,
      Paint()..color = bgTop,
    );

    // مؤشر رأس الهاتف الثابت في أعلى القرص (الساعة 12)
    final topY = center.dy - radius - 10;
    final pointerPath = Path()
      ..moveTo(center.dx, topY + 12)
      ..lineTo(center.dx - 7, topY)
      ..lineTo(center.dx + 7, topY)
      ..close();
    canvas.drawPath(
      pointerPath,
      Paint()
        ..color = isAligned && hasSensor
            ? AppColors.goldDark
            : (isDark ? AppColors.emeraldLight : AppColors.emerald),
    );
  }

  @override
  bool shouldRepaint(covariant QiblaCompassPainter oldDelegate) =>
      oldDelegate.headingDegrees != headingDegrees ||
      oldDelegate.qiblaBearingDegrees != qiblaBearingDegrees ||
      oldDelegate.style != style ||
      oldDelegate.isAligned != isAligned ||
      oldDelegate.isDark != isDark ||
      oldDelegate.hasSensor != hasSensor;
}
