import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// اهتزاز فعلي موثوق يعمل على جميع أجهزة أندرويد (عبر Vibrator/VibrationEffect الأصلي)
/// حتى لو كان اهتزاز اللمس العام معطّلاً في إعدادات النظام.
class AppHaptics {
  const AppHaptics._();

  static const _channel =
      MethodChannel('com.ghallab.muslimcompanion/haptics');

  /// نبضة قصيرة واضحة عند كل تسبيحة أو نقرة عدّ
  static void tick() {
    if (kIsWeb) return;
    unawaited(_vibrate(durationMs: 24, amplitude: 150, heavyFallback: false));
  }

  /// نبضة أطول وأوضح عند إتمام عدد الذكر أو هدف السبحة
  static void complete() {
    if (kIsWeb) return;
    unawaited(_vibrate(durationMs: 65, amplitude: 235, heavyFallback: true));
  }

  static Future<void> _vibrate({
    required int durationMs,
    required int amplitude,
    required bool heavyFallback,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('vibrate', {
            'durationMs': durationMs,
            'amplitude': amplitude,
          }) ??
          false;
      if (ok) return;
    } catch (_) {}
    try {
      if (heavyFallback) {
        await HapticFeedback.heavyImpact();
      } else {
        await HapticFeedback.mediumImpact();
      }
    } catch (_) {}
  }
}
