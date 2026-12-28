import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/notifications/domain/notification_schedule_builder.dart';
import 'package:islam/features/prayer_times/data/prayer_calculator_service.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

@pragma('vm:entry-point')
void onBackgroundNotificationResponse(NotificationResponse response) {
  // عند الضغط على زر «إيقاف» يقوم أندرويد بإلغاء الإشعار وإيقاف الصوت تلقائياً عبر cancelNotification: true
}

/// خدمة جدولة الأذان والتنبيهات الدقيقة بالخلفية (Android & iOS)
class PrayerNotificationService {
  PrayerNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    PrayerCalculatorService? calculator,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _builder = NotificationScheduleBuilder(
          calculator ?? const PrayerCalculatorService(),
        );

  final FlutterLocalNotificationsPlugin _plugin;
  final NotificationScheduleBuilder _builder;

  bool _initialized = false;
  static bool _tzInitialized = false;

  static Future<void> ensureTimezonesInitialized() async {
    if (_tzInitialized) return;
    tzdata.initializeTimeZones();
    _tzInitialized = true;
    try {
      if (!kIsWeb) {
        final tzInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
      } else {
        tz.setLocalLocation(tz.getLocation('Asia/Aden'));
      }
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Aden'));
      } catch (_) {}
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await ensureTimezonesInitialized();

    if (kIsWeb || (_androidPlugin == null && _iosPlugin == null)) {
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) async {
          if (response.actionId == 'stop_adhan' && response.id != null) {
            await _plugin.cancel(id: response.id!);
          }
        },
        onDidReceiveBackgroundNotificationResponse:
            onBackgroundNotificationResponse,
      );
      await _createAndroidChannels();
    } catch (e) {
      debugPrint('PrayerNotificationService init warning: $e');
    }

    _initialized = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin {
    try {
      return _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
    } catch (_) {
      return null;
    }
  }

  IOSFlutterLocalNotificationsPlugin? get _iosPlugin {
    try {
      return _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _createAndroidChannels() async {
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null) return;

    const channels = [
      AndroidNotificationChannel(
        NotificationChannelIds.adhan,
        'الأذان الكامل',
        description: 'تنبيهات دخول وقت الصلاة بصوت الأذان',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          NotificationSoundResources.adhanFull,
        ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      AndroidNotificationChannel(
        NotificationChannelIds.takbir,
        'تكبيرة الصلاة',
        description: 'تنبيهات دخول وقت الصلاة بصوت تكبيرة قصيرة',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          NotificationSoundResources.takbir,
        ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      AndroidNotificationChannel(
        NotificationChannelIds.gentle,
        'تنبيه الصلاة اللطيف',
        description: 'تنبيه هادئ عند دخول وقت الصلاة',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          NotificationSoundResources.gentleChime,
        ),
      ),
      AndroidNotificationChannel(
        NotificationChannelIds.reminder,
        'التنبيه قبل الصلاة',
        description: 'تذكير لطيف قبل دخول وقت الصلاة بالدقائق المحددة',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          NotificationSoundResources.gentleChime,
        ),
      ),
    ];

    for (final channel in channels) {
      await androidPlugin.createNotificationChannel(channel);
    }
  }

  /// طلب أذونات الإشعارات والمنبه الدقيق (Android 12–16 و iOS)
  Future<bool> requestPermissions() async {
    if (kIsWeb) return true;
    await initialize();

    bool granted = true;

    final androidPlugin = _androidPlugin;
    if (androidPlugin != null) {
      try {
        final notifGranted =
            await androidPlugin.requestNotificationsPermission();
        if (notifGranted != null) {
          granted = notifGranted;
        }
        await androidPlugin.requestExactAlarmsPermission();
      } catch (e) {
        debugPrint('Android permission request warning: $e');
      }
    }

    final iosPlugin = _iosPlugin;
    if (iosPlugin != null) {
      try {
        final iosGranted = await iosPlugin.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (iosGranted != null) granted = iosGranted;
      } catch (_) {}
    }

    return granted;
  }

  /// إعادة جدولة جميع تنبيهات الصلوات لمدة 7 أيام قادمة بدقة عالية
  Future<int> rescheduleAll(AppSettings settings) async {
    if (kIsWeb) return 0;
    await initialize();

    final androidPlugin = _androidPlugin;
    final iosPlugin = _iosPlugin;
    if (androidPlugin == null && iosPlugin == null) {
      return 0;
    }

    final alerts = _builder.buildSchedule(
      settings: settings,
      now: DateTime.now(),
      daysAhead: 7,
    );

    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Failed to cancel previous alerts: $e');
    }

    bool canUseExact = true;
    if (androidPlugin != null) {
      try {
        canUseExact =
            (await androidPlugin.canScheduleExactNotifications()) ?? true;
      } catch (_) {
        canUseExact = false;
      }
    }

    final scheduleMode = canUseExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    int scheduledCount = 0;
    for (final alert in alerts) {
      final tzDate = tz.TZDateTime.from(alert.scheduledAt.toUtc(), tz.local);
      final details = _notificationDetailsFor(
        channelId: alert.channelId,
        soundResource: alert.soundResource,
        isPreReminder: alert.isPreReminder,
      );

      try {
        await _plugin.zonedSchedule(
          id: alert.id,
          title: alert.title,
          body: alert.body,
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          payload: '${alert.prayer.storageKey}:${alert.isPreReminder}',
        );
        scheduledCount++;
      } catch (e) {
        debugPrint('Failed scheduling alert ${alert.id}: $e');
      }
    }

    return scheduledCount;
  }

  /// إرسال إشعار تجريبي فوري لاختبار الصوت والقناة من الإعدادات
  Future<void> sendTestNotification({
    PrayerAlertMode mode = PrayerAlertMode.adhan,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) return;

    final effectiveMode =
        mode == PrayerAlertMode.silent ? PrayerAlertMode.gentle : mode;
    final channelId =
        NotificationScheduleBuilder.channelIdForMode(effectiveMode);
    final soundResource =
        NotificationScheduleBuilder.soundResourceForMode(effectiveMode);

    await _plugin.show(
      id: 9999,
      title: 'تجربة تنبيه الأذان — إسلام',
      body: 'تنبيهات أوقات الصلاة تعمل بنجاح (${effectiveMode.arabicLabel})',
      notificationDetails: _notificationDetailsFor(
        channelId: channelId,
        soundResource: soundResource,
        isPreReminder: false,
      ),
      payload: 'test',
    );
  }

  NotificationDetails _notificationDetailsFor({
    required String channelId,
    required String soundResource,
    required bool isPreReminder,
  }) {
    final channelName = switch (channelId) {
      NotificationChannelIds.adhan => 'الأذان الكامل',
      NotificationChannelIds.takbir => 'تكبيرة الصلاة',
      NotificationChannelIds.reminder => 'التنبيه قبل الصلاة',
      _ => 'تنبيه الصلاة اللطيف',
    };

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: isPreReminder ? Importance.high : Importance.max,
        priority: isPreReminder ? Priority.high : Priority.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(soundResource),
        audioAttributesUsage: isPreReminder
            ? AudioAttributesUsage.notification
            : AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        actions: const [
          AndroidNotificationAction(
            'stop_adhan',
            'إيقاف',
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
      ),
    );
  }
}
