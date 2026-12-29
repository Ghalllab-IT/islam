import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';

/// أيقونات فيكتور إسلامية مصممة خصيصاً لكل خدمة في الشاشة الرئيسية
/// برسم خطي دقيق وثنائي اللون (اللون الأساسي للخدمة + لمسة ذهبية متناغمة)
class IslamicServiceBadge extends StatelessWidget {
  const IslamicServiceBadge({
    super.key,
    required this.serviceId,
    required this.color,
    required this.isDark,
    this.size = 52,
  });

  final String serviceId;
  final Color color;
  final bool isDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final topBg = color.withValues(alpha: isDark ? 0.28 : 0.16);
    final bottomBg = color.withValues(alpha: isDark ? 0.14 : 0.06);
    final primaryStroke = isDark
        ? Color.lerp(color, Colors.white, 0.42)!
        : Color.lerp(color, Colors.black, 0.12)!;
    final accentGold = isDark
        ? const Color(0xFFE7C779)
        : const Color(0xFFC5932C);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [topBg, bottomBg],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.42 : 0.24),
          width: 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.16 : 0.10),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: CustomPaint(
          size: Size.square(size * 0.56),
          painter: _IslamicGlyphPainter(
            id: serviceId,
            primary: primaryStroke,
            accent: accentGold,
            softFill: primaryStroke.withValues(alpha: isDark ? 0.20 : 0.13),
          ),
        ),
      ),
    );
  }
}

class _IslamicGlyphPainter extends CustomPainter {
  const _IslamicGlyphPainter({
    required this.id,
    required this.primary,
    required this.accent,
    required this.softFill,
  });

  final String id;
  final Color primary;
  final Color accent;
  final Color softFill;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = softFill
      ..style = PaintingStyle.fill;

    final accentStroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final accentFill = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;

    switch (id) {
      case 'quran':
        _paintQuranRehal(canvas, stroke, fill, accentStroke);
      case 'khatmah':
        _paintKhatmah(canvas, stroke, fill, accentStroke, accentFill);
      case 'tajweed':
        _paintTajweedBook(canvas, stroke, fill);
      case 'hifz':
        _paintVoiceHifz(canvas, stroke, fill, accentStroke);
      case 'tafsirs':
        _paintTafsirVolumes(canvas, stroke, fill, accentStroke);
      case 'library':
        _paintLibraryArch(canvas, stroke, fill, accentStroke);
      case 'search':
        _paintQuranSearch(canvas, stroke, fill, accentStroke);
      case 'kunooz':
        _paintRubElHizb(canvas, stroke, fill, accentFill);
      case 'adhkar':
        _paintIslamicLantern(canvas, stroke, fill, accentStroke, accentFill);
      case 'tasbih':
        _paintTasbihBeads(canvas, stroke, accentStroke, accentFill);
      case 'duas':
        _paintDuasCrescent(canvas, stroke, fill, accentStroke);
      case 'hisn':
        _paintHisnShield(canvas, stroke, fill, accentStroke);
      case 'qibla':
        _paintKaabaQibla(canvas, stroke, fill, accentStroke, accentFill);
      case 'calendar':
        _paintHijriCalendar(canvas, stroke, fill, accentStroke);
      case 'zakat':
        _paintZakatScales(canvas, stroke, fill, accentStroke, accentFill);
      case 'taatak':
        _paintPrayerMat(canvas, stroke, fill, accentStroke, accentFill);
      case 'traveler':
        _paintTravelerStar(canvas, stroke, fill, accentStroke);
      case 'adhan':
        _paintMinaretAdhan(canvas, stroke, fill, accentStroke);
      case 'reminders':
        _paintSmartReminder(canvas, stroke, fill, accentStroke, accentFill);
      case 'settings':
      default:
        _paintIslamicRosetteGear(canvas, stroke, fill, accentStroke);
    }

    canvas.restore();
  }

  /// 1. مصحف مفتوح على رحل خشبي
  void _paintQuranRehal(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    final leftPage = Path()
      ..moveTo(12, 6.2)
      ..quadraticBezierTo(7.5, 4.4, 2.8, 6.0)
      ..lineTo(2.8, 15.8)
      ..quadraticBezierTo(7.5, 14.3, 12, 16.0)
      ..close();
    final rightPage = Path()
      ..moveTo(12, 6.2)
      ..quadraticBezierTo(16.5, 4.4, 21.2, 6.0)
      ..lineTo(21.2, 15.8)
      ..quadraticBezierTo(16.5, 14.3, 12, 16.0)
      ..close();
    canvas.drawPath(leftPage, fill);
    canvas.drawPath(rightPage, fill);
    canvas.drawPath(leftPage, stroke);
    canvas.drawPath(rightPage, stroke);

    // سطور الآيات على الصفحتين
    canvas.drawLine(const Offset(5.2, 8.8), const Offset(9.6, 8.5), stroke);
    canvas.drawLine(const Offset(5.2, 11.7), const Offset(9.6, 11.4), stroke);
    canvas.drawLine(const Offset(14.4, 8.5), const Offset(18.8, 8.8), stroke);
    canvas.drawLine(const Offset(14.4, 11.4), const Offset(18.8, 11.7), stroke);

    // أرجل الرحل الخشبي الذهبي
    canvas.drawLine(const Offset(6.5, 16.2), const Offset(16.5, 21.0), accentStroke);
    canvas.drawLine(const Offset(17.5, 16.2), const Offset(7.5, 21.0), accentStroke);
  }

  /// 2. الختمة: مصحف مع شريط مرجعي ذهبي وهلال
  void _paintKhatmah(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.2, 3.2, 15.6, 17.6),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, fill);
    canvas.drawRRect(rect, stroke);
    canvas.drawLine(const Offset(7.8, 3.2), const Offset(7.8, 20.8), stroke);

    // شريط الإنجاز المرجعي
    final ribbon = Path()
      ..moveTo(13.2, 3.2)
      ..lineTo(17.2, 3.2)
      ..lineTo(17.2, 11.6)
      ..lineTo(15.2, 9.8)
      ..lineTo(13.2, 11.6)
      ..close();
    canvas.drawPath(ribbon, accentFill);

    // علامة صح للإتمام أسفل الكتاب
    final check = Path()
      ..moveTo(10.6, 15.6)
      ..lineTo(12.6, 17.5)
      ..lineTo(16.8, 13.5);
    canvas.drawPath(check, accentStroke);
  }

  /// 3. التجويد: صفحة مخططة بألوان أحكام التجويد (أحمر، برتقالي، سماوي، أخضر)
  void _paintTajweedBook(Canvas canvas, Paint stroke, Paint fill) {
    final page = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.0, 2.8, 16.0, 18.4),
      const Radius.circular(3.2),
    );
    canvas.drawRRect(page, fill);
    canvas.drawRRect(page, stroke);

    final colors = [
      const Color(0xFFD92D20), // مد لازم
      const Color(0xFF15803D), // غنة وإخفاء
      const Color(0xFF0284C7), // قلقلة
      const Color(0xFFEA580C), // مد جائز
    ];
    for (int i = 0; i < 4; i++) {
      final y = 7.0 + i * 3.4;
      final rulePaint = Paint()
        ..color = colors[i]
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(7.0, y), Offset(12.2, y), stroke);
      canvas.drawLine(Offset(13.6, y), Offset(17.0, y), rulePaint);
    }
  }

  /// 4. التسميع الصوتي: ميكروفون مع موجات صوتية
  void _paintVoiceHifz(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    final mic = RRect.fromRectAndRadius(
      const Rect.fromLTWH(9.0, 3.0, 6.0, 10.2),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(mic, fill);
    canvas.drawRRect(mic, stroke);

    canvas.drawArc(
      const Rect.fromLTWH(6.2, 7.2, 11.6, 9.6),
      0.15,
      math.pi - 0.3,
      false,
      stroke,
    );
    canvas.drawLine(const Offset(12, 16.8), const Offset(12, 20.6), stroke);
    canvas.drawLine(const Offset(8.5, 20.6), const Offset(15.5, 20.6), stroke);

    // موجات تلاوة ذهبية على الجانبين
    canvas.drawArc(
      const Rect.fromLTWH(16.2, 5.2, 4.6, 6.2),
      -0.8,
      1.6,
      false,
      accentStroke,
    );
    canvas.drawArc(
      const Rect.fromLTWH(3.2, 5.2, 4.6, 6.2),
      math.pi - 0.8,
      1.6,
      false,
      accentStroke,
    );
  }

  /// 5. التفاسير: 3 مجلدات تراثية متراصة بزخرفة ذهبية
  void _paintTafsirVolumes(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    for (int i = 0; i < 3; i++) {
      final left = 3.6 + i * 5.6;
      final top = i == 1 ? 3.2 : 4.8;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, 4.8, 20.2 - top),
        const Radius.circular(1.4),
      );
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, stroke);
      canvas.drawLine(
        Offset(left + 1.1, top + 3.4),
        Offset(left + 3.7, top + 3.4),
        accentStroke,
      );
      canvas.drawLine(
        Offset(left + 1.1, 16.8),
        Offset(left + 3.7, 16.8),
        accentStroke,
      );
    }
  }

  /// 6. المكتبة العلمية: قوس محراب إسلامي داخله مخطوطة وكتب
  void _paintLibraryArch(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    final arch = Path()
      ..moveTo(4.0, 20.5)
      ..lineTo(4.0, 10.5)
      ..quadraticBezierTo(4.0, 4.8, 12.0, 2.8)
      ..quadraticBezierTo(20.0, 4.8, 20.0, 10.5)
      ..lineTo(20.0, 20.5)
      ..close();
    canvas.drawPath(arch, fill);
    canvas.drawPath(arch, stroke);

    canvas.drawLine(const Offset(7.2, 11.2), const Offset(16.8, 11.2), stroke);
    canvas.drawLine(const Offset(7.2, 14.8), const Offset(16.8, 14.8), stroke);
    canvas.drawLine(const Offset(7.2, 18.0), const Offset(13.8, 18.0), accentStroke);
    canvas.drawCircle(const Offset(12, 7.2), 1.6, accentStroke);
  }

  /// 7. البحث السريع: عدسة بحث مع سطور قرآنية ولمعة ذهبية
  void _paintQuranSearch(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    canvas.drawCircle(const Offset(10.6, 10.6), 6.8, fill);
    canvas.drawCircle(const Offset(10.6, 10.6), 6.8, stroke);
    canvas.drawLine(const Offset(15.6, 15.6), const Offset(20.8, 20.8), accentStroke);
    canvas.drawLine(const Offset(7.6, 9.4), const Offset(13.6, 9.4), stroke);
    canvas.drawLine(const Offset(8.4, 12.2), const Offset(12.8, 12.2), accentStroke);
  }

  /// 8. كنوز الأجر: نجمة ربع الحزب الثمانية المذهّبة
  void _paintRubElHizb(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentFill,
  ) {
    final sq1 = Rect.fromCenter(center: const Offset(12, 12), width: 13.4, height: 13.4);
    canvas.drawRect(sq1, fill);
    canvas.drawRect(sq1, stroke);

    canvas.save();
    canvas.translate(12, 12);
    canvas.rotate(math.pi / 4);
    final sq2 = Rect.fromCenter(center: Offset.zero, width: 13.4, height: 13.4);
    canvas.drawRect(sq2, fill);
    canvas.drawRect(sq2, stroke);
    canvas.restore();

    canvas.drawCircle(const Offset(12, 12), 2.5, accentFill);
  }

  /// 9. الأذكار: فانوس إسلامي مشرق مع هلال
  void _paintIslamicLantern(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    // حلقة علوية وقبة
    canvas.drawCircle(const Offset(12, 3.6), 1.4, accentStroke);
    final dome = Path()
      ..moveTo(8.2, 8.2)
      ..quadraticBezierTo(12, 4.4, 15.8, 8.2)
      ..close();
    canvas.drawPath(dome, stroke);

    // جسم الفانوس
    final body = Path()
      ..moveTo(7.8, 8.2)
      ..lineTo(16.2, 8.2)
      ..lineTo(17.6, 16.4)
      ..lineTo(6.4, 16.4)
      ..close();
    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    // قاعدة الفانوس
    canvas.drawLine(const Offset(7.2, 19.6), const Offset(16.8, 19.6), stroke);
    canvas.drawLine(const Offset(8.6, 16.4), const Offset(7.8, 19.6), stroke);
    canvas.drawLine(const Offset(15.4, 16.4), const Offset(16.2, 19.6), stroke);

    // نور ذهبي بالوسط
    canvas.drawCircle(const Offset(12, 12.4), 1.7, accentFill);
    canvas.drawLine(const Offset(3.4, 12.4), const Offset(4.8, 12.4), accentStroke);
    canvas.drawLine(const Offset(19.2, 12.4), const Offset(20.6, 12.4), accentStroke);
  }

  /// 10. السبحة: حبات دائرية مترابطة مع الشاهد والشرّابة الذهبية
  void _paintTasbihBeads(
    Canvas canvas,
    Paint stroke,
    Paint accentStroke,
    Paint accentFill,
  ) {
    const cx = 12.0;
    const cy = 10.2;
    const radius = 6.7;
    const count = 9;
    final beadFill = Paint()
      ..color = primary
      ..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / count);
      final bx = cx + radius * math.cos(angle);
      final by = cy + radius * math.sin(angle);
      if (i == 0) {
        // حبة الشاهد العلوية المميزة بالذهب
        canvas.drawCircle(Offset(bx, by), 2.0, accentFill);
      } else {
        canvas.drawCircle(Offset(bx, by), 1.55, beadFill);
      }
    }
    // خيط السبحة والشرّابة السفلية
    canvas.drawCircle(const Offset(cx, cy), radius, stroke..strokeWidth = 1.1);
    canvas.drawLine(const Offset(12, 17.0), const Offset(12, 21.4), accentStroke);
    canvas.drawLine(const Offset(10.4, 21.0), const Offset(12, 18.6), accentStroke);
    canvas.drawLine(const Offset(13.6, 21.0), const Offset(12, 18.6), accentStroke);
  }

  /// 11. الأدعية: هلال مضيء فوق كفّين مرفوعتين للدعاء
  void _paintDuasCrescent(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    // هلال علوي ذهبي
    canvas.drawArc(
      const Rect.fromLTWH(8.4, 3.0, 7.2, 7.2),
      0.5,
      4.3,
      false,
      accentStroke,
    );
    // كفان متجهان للسماء بانسيابية لطيفة
    final leftHand = Path()
      ..moveTo(4.0, 12.6)
      ..quadraticBezierTo(5.6, 17.8, 11.4, 18.6)
      ..lineTo(11.4, 14.4)
      ..quadraticBezierTo(7.4, 13.8, 4.0, 12.6);
    final rightHand = Path()
      ..moveTo(20.0, 12.6)
      ..quadraticBezierTo(18.4, 17.8, 12.6, 18.6)
      ..lineTo(12.6, 14.4)
      ..quadraticBezierTo(16.6, 13.8, 20.0, 12.6);
    canvas.drawPath(leftHand, fill);
    canvas.drawPath(rightHand, fill);
    canvas.drawPath(leftHand, stroke);
    canvas.drawPath(rightHand, stroke);
    canvas.drawLine(const Offset(8.6, 21.0), const Offset(15.4, 21.0), accentStroke);
  }

  /// 12. حصن المسلم: درع إسلامي مدبب بداخله نجمة وقوس
  void _paintHisnShield(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    final shield = Path()
      ..moveTo(12, 2.8)
      ..lineTo(19.6, 5.8)
      ..lineTo(19.6, 11.8)
      ..quadraticBezierTo(19.6, 17.6, 12, 21.2)
      ..quadraticBezierTo(4.4, 17.6, 4.4, 11.8)
      ..lineTo(4.4, 5.8)
      ..close();
    canvas.drawPath(shield, fill);
    canvas.drawPath(shield, stroke);

    // نجمة ذهبية داخل الحصن
    final diamond = Path()
      ..moveTo(12, 7.6)
      ..lineTo(15.4, 11.8)
      ..lineTo(12, 16.0)
      ..lineTo(8.6, 11.8)
      ..close();
    canvas.drawPath(diamond, accentStroke);
  }

  /// 13. بوصلة القبلة: الكعبة المشرفة بحزامها الذهبي وإطار البوصلة
  void _paintKaabaQibla(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    final cube = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5.2, 6.2, 13.6, 14.2),
      const Radius.circular(1.8),
    );
    canvas.drawRRect(cube, fill);
    canvas.drawRRect(cube, stroke);

    // الحزام الذهبي للكسوة
    canvas.drawRect(const Rect.fromLTWH(5.4, 9.4, 13.2, 2.2), accentFill);
    // باب الكعبة الذهبي
    canvas.drawRect(const Rect.fromLTWH(13.2, 13.6, 2.8, 4.6), accentStroke);
    // سهم الاتجاه العلوي للقبلة
    final arrow = Path()
      ..moveTo(12, 2.2)
      ..lineTo(14.2, 4.8)
      ..lineTo(9.8, 4.8)
      ..close();
    canvas.drawPath(arrow, accentFill);
  }

  /// 14. التقويم الهجري: ورقة تقويم تتوسطها أيقونة هلال
  void _paintHijriCalendar(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.6, 5.2, 16.8, 15.6),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(box, fill);
    canvas.drawRRect(box, stroke);
    canvas.drawLine(const Offset(3.6, 9.6), const Offset(20.4, 9.6), stroke);
    canvas.drawLine(const Offset(8.2, 3.0), const Offset(8.2, 6.6), stroke);
    canvas.drawLine(const Offset(15.8, 3.0), const Offset(15.8, 6.6), stroke);

    // هلال داخل التقويم
    canvas.drawArc(
      const Rect.fromLTWH(9.0, 11.8, 6.4, 6.4),
      0.6,
      4.4,
      false,
      accentStroke,
    );
  }

  /// 15. الزكاة: ميزان عدل متوازن مع دينار ذهبي
  void _paintZakatScales(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    canvas.drawLine(const Offset(12, 4.2), const Offset(12, 19.6), stroke);
    canvas.drawLine(const Offset(7.4, 19.8), const Offset(16.6, 19.8), stroke);
    canvas.drawLine(const Offset(5.2, 7.6), const Offset(18.8, 7.6), stroke);
    canvas.drawCircle(const Offset(12, 4.6), 1.6, accentFill);

    // كفة يسرى
    canvas.drawLine(const Offset(6.2, 7.6), const Offset(4.4, 13.0), stroke);
    canvas.drawLine(const Offset(6.2, 7.6), const Offset(8.2, 13.0), stroke);
    canvas.drawArc(
      const Rect.fromLTWH(3.6, 11.8, 5.4, 3.2),
      0,
      math.pi,
      false,
      accentStroke,
    );

    // كفة يمنى
    canvas.drawLine(const Offset(17.8, 7.6), const Offset(15.8, 13.0), stroke);
    canvas.drawLine(const Offset(17.8, 7.6), const Offset(19.6, 13.0), stroke);
    canvas.drawArc(
      const Rect.fromLTWH(15.0, 11.8, 5.4, 3.2),
      0,
      math.pi,
      false,
      accentStroke,
    );
  }

  /// 16. طاعاتك: سجادة صلاة بمحراب وقنديل ذهبي
  void _paintPrayerMat(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    final mat = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5.6, 3.2, 12.8, 17.6),
      const Radius.circular(2.2),
    );
    canvas.drawRRect(mat, fill);
    canvas.drawRRect(mat, stroke);

    // قوس المحراب الداخلي
    final mihrab = Path()
      ..moveTo(8.4, 17.6)
      ..lineTo(8.4, 11.2)
      ..quadraticBezierTo(8.4, 7.8, 12, 6.2)
      ..quadraticBezierTo(15.6, 7.8, 15.6, 11.2)
      ..lineTo(15.6, 17.6)
      ..close();
    canvas.drawPath(mihrab, accentStroke);
    canvas.drawCircle(const Offset(12, 11.6), 1.5, accentFill);

    // شراشيب السجادة
    for (final x in [7.4, 10.4, 13.6, 16.6]) {
      canvas.drawLine(Offset(x, 20.8), Offset(x, 22.4), stroke);
    }
  }

  /// 17. رفيق المسافر: بوصلة وهلال على أفق الطريق
  void _paintTravelerStar(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    canvas.drawCircle(const Offset(12, 12), 8.6, fill);
    canvas.drawCircle(const Offset(12, 12), 8.6, stroke);

    // إبرة الاتجاه الذهبية
    final needle = Path()
      ..moveTo(12, 5.4)
      ..lineTo(14.6, 12)
      ..lineTo(12, 18.6)
      ..lineTo(9.4, 12)
      ..close();
    canvas.drawPath(needle, accentStroke);
    canvas.drawCircle(const Offset(12, 12), 1.5, stroke);
  }

  /// 18. التنبيهات والأذان: قبة ومئذنة مع موجات أذان ذهبية
  void _paintMinaretAdhan(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    // قبة المسجد
    final dome = Path()
      ..moveTo(5.6, 19.6)
      ..lineTo(5.6, 13.6)
      ..quadraticBezierTo(5.6, 7.6, 12.0, 5.4)
      ..quadraticBezierTo(18.4, 7.6, 18.4, 13.6)
      ..lineTo(18.4, 19.6)
      ..close();
    canvas.drawPath(dome, fill);
    canvas.drawPath(dome, stroke);

    // باب المحراب
    final door = Path()
      ..moveTo(10.0, 19.6)
      ..lineTo(10.0, 15.6)
      ..quadraticBezierTo(12.0, 13.6, 14.0, 15.6)
      ..lineTo(14.0, 19.6);
    canvas.drawPath(door, stroke);

    // هلال وموجات صوت الأذان
    canvas.drawLine(const Offset(12, 3.0), const Offset(12, 5.4), accentStroke);
    canvas.drawArc(
      const Rect.fromLTWH(16.6, 4.4, 4.8, 5.6),
      -0.8,
      1.6,
      false,
      accentStroke,
    );
    canvas.drawArc(
      const Rect.fromLTWH(2.6, 4.4, 4.8, 5.6),
      math.pi - 0.8,
      1.6,
      false,
      accentStroke,
    );
  }

  /// 19. التذكيرات الدورية والسنن: جرس ناعم مع نجمة ذهبية مشرقة
  void _paintSmartReminder(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
    Paint accentFill,
  ) {
    final bell = Path()
      ..moveTo(5.4, 16.6)
      ..lineTo(18.6, 16.6)
      ..lineTo(17.2, 14.4)
      ..lineTo(17.2, 10.6)
      ..quadraticBezierTo(17.2, 5.6, 12.0, 5.6)
      ..quadraticBezierTo(6.8, 5.6, 6.8, 10.6)
      ..lineTo(6.8, 14.4)
      ..close();
    canvas.drawPath(bell, fill);
    canvas.drawPath(bell, stroke);

    canvas.drawArc(
      const Rect.fromLTWH(9.6, 16.6, 4.8, 3.6),
      0,
      math.pi,
      false,
      accentStroke,
    );
    canvas.drawCircle(const Offset(17.8, 5.6), 2.0, accentFill);
  }

  /// 20. الإعدادات: وردة هندسية إسلامية ثمانية الأضلاع
  void _paintIslamicRosetteGear(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint accentStroke,
  ) {
    const cx = 12.0;
    const cy = 12.0;
    final star = Path();
    for (int i = 0; i < 16; i++) {
      final r = i.isEven ? 8.8 : 6.4;
      final a = (math.pi * i) / 8;
      final x = cx + r * math.cos(a);
      final y = cy + r * math.sin(a);
      if (i == 0) {
        star.moveTo(x, y);
      } else {
        star.lineTo(x, y);
      }
    }
    star.close();
    canvas.drawPath(star, fill);
    canvas.drawPath(star, stroke);
    canvas.drawCircle(const Offset(cx, cy), 3.0, accentStroke);
  }

  @override
  bool shouldRepaint(covariant _IslamicGlyphPainter oldDelegate) =>
      oldDelegate.id != id ||
      oldDelegate.primary != primary ||
      oldDelegate.accent != accent;
}

/// مجموعة ألوان متناغمة للخدمات الجديدة
class IslamicServicePalette {
  const IslamicServicePalette._();

  static const Color tajweed = Color(0xFFC2410C);
  static const Color hifz = Color(0xFF0F766E);
  static const Color kunooz = Color(0xFFB45309);
  static const Color reminders = Color(0xFF7C3AED);
  static const Color tafsirs = Color(0xFF0E7C66);
  static const Color library = Color(0xFF6B4E9B);
  static const Color hisn = Color(0xFF2563EB);
  static const Color search = AppColors.gold;
}
