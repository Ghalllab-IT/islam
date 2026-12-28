import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum CompassAccuracy {
  high,
  medium,
  low,
  unreliable,
}

class CompassReading {
  const CompassReading({
    required this.heading,
    required this.accuracy,
    required this.hasSensor,
  });

  const CompassReading.unavailable()
      : heading = 0,
        accuracy = CompassAccuracy.unreliable,
        hasSensor = false;

  /// اتجاه الهاتف بالدرجات من الشمال (0..360)
  final double heading;
  final CompassAccuracy accuracy;
  final bool hasSensor;

  bool get needsCalibration =>
      hasSensor &&
      (accuracy == CompassAccuracy.low ||
          accuracy == CompassAccuracy.unreliable);

  String get accuracyLabelAr => switch (accuracy) {
        CompassAccuracy.high => 'عالية',
        CompassAccuracy.medium => 'متوسطة',
        CompassAccuracy.low => 'تحتاج معايرة',
        CompassAccuracy.unreliable => 'تحتاج معايرة',
      };
}

/// خدمة قراءة مستشعر البوصلة الأصلي عبر قناة Android/iOS دون مكتبات خارجية
class CompassService {
  const CompassService();

  static const EventChannel _channel = EventChannel(
    'com.ghallab.muslimcompanion/compass',
  );

  Stream<CompassReading> readings() {
    if (kIsWeb) {
      return Stream.value(const CompassReading.unavailable());
    }

    late StreamController<CompassReading> controller;
    StreamSubscription<dynamic>? sub;

    controller = StreamController<CompassReading>(
      onListen: () {
        try {
          sub = _channel.receiveBroadcastStream().listen(
            (event) {
              if (event is Map) {
                final hasSensor = event['hasSensor'] as bool? ?? false;
                if (!hasSensor) {
                  controller.add(const CompassReading.unavailable());
                  return;
                }
                final heading =
                    ((event['heading'] as num?)?.toDouble() ?? 0.0) % 360;
                final accCode = (event['accuracy'] as num?)?.toInt() ?? 2;
                final accuracy = switch (accCode) {
                  3 => CompassAccuracy.high,
                  2 => CompassAccuracy.medium,
                  1 => CompassAccuracy.low,
                  _ => CompassAccuracy.unreliable,
                };
                controller.add(
                  CompassReading(
                    heading: heading < 0 ? heading + 360 : heading,
                    accuracy: accuracy,
                    hasSensor: true,
                  ),
                );
              }
            },
            onError: (_) {
              if (!controller.isClosed) {
                controller.add(const CompassReading.unavailable());
              }
            },
          );
        } catch (_) {
          if (!controller.isClosed) {
            controller.add(const CompassReading.unavailable());
          }
        }
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );

    return controller.stream;
  }
}
