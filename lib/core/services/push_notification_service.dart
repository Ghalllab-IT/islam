import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:islam/features/notifications/data/prayer_notification_service.dart';

/// معالج رسائل Firebase Cloud Messaging في الخلفية
@pragma('vm:entry-point')
Future<void> islamFcmBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// خدمة الإشعارات الفورية عبر Firebase Cloud Messaging (FCM)
/// محمية بالكامل بـ try/catch لضمان العمل السلس حتى على الأجهزة بدون خدمات Google أو في الاختبارات
class PushNotificationService {
  PushNotificationService._();

  static const String allUsersTopic = 'islam_all_users';
  static bool _initialized = false;

  static Future<void> initialize({
    required PrayerNotificationService localNotifications,
    VoidCallback? onAdhkarPushReceived,
    VoidCallback? onUpdatePushReceived,
  }) async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(islamFcmBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      // اشتراك صامت في قناة الإشعارات العامة والتحديثات
      unawaited(messaging.subscribeToTopic(allUsersTopic).catchError((_) {}));

      // عرض الإشعارات الفورية عندما يكون التطبيق مفتوحاً في الواجهة
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notif = message.notification;
        final title = notif?.title ?? message.data['title']?.toString() ?? '';
        final body = notif?.body ?? message.data['body']?.toString() ?? '';
        final type = message.data['type']?.toString() ?? 'general';

        if (title.isNotEmpty || body.isNotEmpty) {
          unawaited(
            localNotifications.showInstantAdminNotification(
              title: title.isEmpty ? 'تطبيق إسلام' : title,
              body: body,
              payload: type == 'update' ? 'admin_update' : 'admin_general',
            ),
          );
        }
        if (type == 'adhkar') {
          onAdhkarPushReceived?.call();
        } else if (type == 'update') {
          onUpdatePushReceived?.call();
        }
      });

      // عند نقر المستخدم على إشعار FCM لفتح التطبيق
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        final type = message.data['type']?.toString() ?? '';
        if (type == 'adhkar') {
          onAdhkarPushReceived?.call();
        } else if (type == 'update') {
          onUpdatePushReceived?.call();
        }
      });
    } catch (_) {
      // أجهزة هواوي بدون GMS أو بيئة الاختبار: يتجاهل الخطأ بأمان ويعتمد على المزامنة المحلية
    }
  }
}
