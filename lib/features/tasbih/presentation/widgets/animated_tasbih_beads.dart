import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:islam/features/tasbih/domain/tasbih_models.dart';

/// رسم تفاعلي لخرزات السبحة ثلاثية الأبعاد على خيط مقوّس تنزلق بسلاسة مع كل لمسة أو سحب
class AnimatedTasbihBeads extends StatefulWidget {
  const AnimatedTasbihBeads({
    super.key,
    required this.count,
    required this.theme,
    required this.onAdvance,
  });

  final int count;
  final TasbihBeadTheme theme;
  final VoidCallback onAdvance;

  @override
  State<AnimatedTasbihBeads> createState() => _AnimatedTasbihBeadsState();
}

class _AnimatedTasbihBeadsState extends State<AnimatedTasbihBeads>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _slide;
  double _dragAccum = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
    );
    _slide = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant AnimatedTasbihBeads oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onAdvance,
      onHorizontalDragUpdate: (details) {
        _dragAccum += details.delta.dx;
        if (_dragAccum.abs() > 26) {
          _dragAccum = 0;
          widget.onAdvance();
        }
      },
      onHorizontalDragEnd: (_) => _dragAccum = 0,
      child: AnimatedBuilder(
        animation: _slide,
        builder: (context, _) {
          return CustomPaint(
            size: const Size(double.infinity, 210),
            painter: _BeadStringPainter(
              theme: widget.theme,
              slideProgress: _slide.value,
              count: widget.count,
              isDark: isDark,
            ),
          );
        },
      ),
    );
  }
}

class _BeadStringPainter extends CustomPainter {
  const _BeadStringPainter({
    required this.theme,
    required this.slideProgress,
    required this.count,
    required this.isDark,
  });

  final TasbihBeadTheme theme;
  final double slideProgress;
  final int count;
  final bool isDark;

  Offset _pointOnCurve(Size size, double t) {
    // منحنى بيزييه ناعم مائل (مستوحى من صورة السبحة 3)
    final p0 = Offset(-24, size.height * 0.24);
    final p1 = Offset(size.width * 0.48, size.height * 0.56);
    final p2 = Offset(size.width + 24, size.height * 0.78);
    final mt = 1 - t;
    return Offset(
      mt * mt * p0.dx + 2 * mt * t * p1.dx + t * t * p2.dx,
      mt * mt * p0.dy + 2 * mt * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. خيط السبحة الحريري المقوّس
    final cordPath = Path()
      ..moveTo(-24, size.height * 0.24)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.56,
        size.width + 24,
        size.height * 0.78,
      );
    canvas.drawPath(
      cordPath,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0xFF2B3842).withValues(alpha: 0.65)
        ..strokeWidth = 3.0
        ..style = PaintingStyle.stroke,
    );

    // 2. مواقع الخرزات: 5 خرزات في الجانب الأيسر العلوي + خرزة منزلقة + 3 خرزات في الجانب الأيمن السفلي
    const beadRadius = 24.0;
    const upperSlots = [0.06, 0.16, 0.26, 0.36, 0.46];
    const lowerSlots = [0.76, 0.86, 0.96];

    // خرزات المجموعة العلوية تتحرك خطوة واحدة للأمام أثناء الانزلاق
    for (int i = 0; i < upperSlots.length; i++) {
      final isSlidingBead = i == upperSlots.length - 1;
      final t = isSlidingBead
          ? upperSlots[i] + (lowerSlots.first - upperSlots[i]) * slideProgress
          : upperSlots[i] + 0.10 * slideProgress;
      _drawGlossyBead(canvas, _pointOnCurve(size, t), beadRadius);
    }

    // خرزة جديدة تدخل بنعومة من الطرف الأيسر أثناء الانزلاق
    if (slideProgress > 0.05) {
      final enteringT = -0.04 + 0.10 * slideProgress;
      _drawGlossyBead(canvas, _pointOnCurve(size, enteringT), beadRadius);
    }

    // خرزات المجموعة السفلية المتجمّعة
    for (int i = 0; i < lowerSlots.length; i++) {
      final t = lowerSlots[i] + 0.10 * slideProgress;
      if (t <= 1.05) {
        _drawGlossyBead(canvas, _pointOnCurve(size, t), beadRadius);
      }
    }
  }

  void _drawGlossyBead(Canvas canvas, Offset center, double radius) {
    // ظل ناعم أسفل الخرزة
    canvas.drawCircle(
      center.translate(2, 6),
      radius * 0.92,
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.38 : 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // جسم الخرزة بتدرج إضاءة كروي ثلاثي الأبعاد
    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 0.95,
        colors: [
          theme.highlight,
          theme.mid,
          theme.shadow,
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, spherePaint);

    // لمعة ضوئية دقيقة (specular catchlight)
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(-radius * 0.32, -radius * 0.34),
        width: radius * 0.48,
        height: radius * 0.28,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );

    // حافة خفيفة لإبراز الشكل الكروي
    canvas.drawCircle(
      center,
      radius - 0.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _BeadStringPainter oldDelegate) {
    return oldDelegate.slideProgress != slideProgress ||
        oldDelegate.theme != theme ||
        oldDelegate.count != count ||
        oldDelegate.isDark != isDark ||
        math.sin(0) != 0;
  }
}
