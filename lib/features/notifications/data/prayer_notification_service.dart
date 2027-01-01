import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/app_settings.dart';
import 'package:islam/features/notifications/domain/notification_schedule_builder.dart';
import 'package:islam/features/notifications/domain/smart_reminders_models.dart';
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
      '@drawable/ic_stat_islam',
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

    // إزالة قنوات v1 و v2 القديمة حتى يعتمد أندرويد قنوات v3 بصوت الأذان والتكبيرة المحدثين
    for (final legacyId in const [
      'prayer_channel_adhan_v1',
      'prayer_channel_takbir_v1',
      'prayer_channel_gentle_v1',
      'prayer_channel_reminder_v1',
      'prayer_channel_adhan_v2',
      'prayer_channel_takbir_v2',
      'prayer_channel_gentle_v2',
      'prayer_channel_reminder_v2',
    ]) {
      try {
        await androidPlugin.deleteNotificationChannel(channelId: legacyId);
      } catch (_) {}
    }

    const channels = [
      AndroidNotificationChannel(
        NotificationChannelIds.adhan,
        'الأذان الكامل',
        description: 'تنبيهات دخول وقت الصلاة بصوت الأذان الكامل',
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
        description: 'تنبيهات دخول وقت الصلاة بصوت التكبيرة القصيرة',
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
      AndroidNotificationChannel(
        NotificationChannelIds.smartReminders,
        'التذكيرات الدورية والأدعية والتسبيح',
        description:
            'إشعارات متجددة للتسبيح والأدعية والصلاة على النبي ﷺ والسنن',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          NotificationSoundResources.gentleChime,
        ),
      ),
      AndroidNotificationChannel(
        'islam_admin_channel',
        'تنبيهات التحديث والأذكار الجديدة',
        description: 'إشعارات التحديثات الجديدة والأذكار المتجددة من تطبيق إسلام',
        importance: Importance.high,
        playSound: true,
      ),
    ];

    for (final channel in channels) {
      try {
        await androidPlugin.createNotificationChannel(channel);
      } catch (e) {
        debugPrint('Channel creation warning (${channel.id}): $e');
      }
    }
  }

  /// طلب إذن عرض الإشعارات فقط (دون تحويل المستخدم لإعدادات المنبّه)
  Future<bool> requestNotificationPermissionOnly() async {
    if (kIsWeb) return true;
    await initialize();

    bool granted = true;

    final androidPlugin = _androidPlugin;
    if (androidPlugin != null) {
      try {
        final alreadyEnabled = await androidPlugin.areNotificationsEnabled();
        if (alreadyEnabled == true) {
          granted = true;
        } else {
          final notifGranted =
              await androidPlugin.requestNotificationsPermission();
          if (notifGranted != null) {
            granted = notifGranted;
          } else {
            granted = (await androidPlugin.areNotificationsEnabled()) ?? true;
          }
        }
      } catch (e) {
        debugPrint('Android notification permission warning: $e');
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

  /// طلب أذونات الإشعارات والمنبه الدقيق (Android 12–16 و iOS)
  Future<bool> requestPermissions() async {
    final granted = await requestNotificationPermissionOnly();
    if (kIsWeb) return granted;

    final androidPlugin = _androidPlugin;
    if (androidPlugin != null) {
      try {
        final canExact = await androidPlugin.canScheduleExactNotifications();
        if (canExact == false) {
          await androidPlugin.requestExactAlarmsPermission();
        }
      } catch (e) {
        debugPrint('Android exact alarm permission warning: $e');
      }
    }

    return granted;
  }

  /// إعادة جدولة جميع تنبيهات الصلوات لمدة 7 أيام قادمة بدقة عالية
  Future<int> rescheduleAll(
    AppSettings settings, {
    RemotePrayerRule? remoteOverride,
  }) async {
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
      remoteOverride: remoteOverride,
    );

    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final req in pending) {
        if (req.id >= 1000 && req.id < 8000) {
          await _plugin.cancel(id: req.id);
        }
      }
    } catch (e) {
      debugPrint('Failed to cancel previous prayer alerts: $e');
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

      final ok = await _zonedScheduleWithFallback(
        id: alert.id,
        title: alert.title,
        body: alert.body,
        scheduledDate: tzDate,
        primaryDetails: details,
        androidScheduleMode: scheduleMode,
        payload: '${alert.prayer.storageKey}:${alert.isPreReminder}',
      );
      if (ok) scheduledCount++;
    }

    return scheduledCount;
  }

  /// جدولة إشعار موقّت مع بديل تلقائي بنغمة النظام في حال رفض أي جهاز الصوت المخصص
  Future<bool> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails primaryDetails,
    required AndroidScheduleMode androidScheduleMode,
    DateTimeComponents? matchDateTimeComponents,
    String? payload,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: primaryDetails,
        androidScheduleMode: androidScheduleMode,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
      return true;
    } catch (e) {
      debugPrint('Primary schedule failed for $id ($e); trying fallback...');
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: _fallbackNotificationDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
          payload: payload,
        );
        return true;
      } catch (fallbackErr) {
        debugPrint('Fallback schedule failed for $id: $fallbackErr');
        return false;
      }
    }
  }

  NotificationDetails _fallbackNotificationDetails() =>
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'prayer_channel_fallback_v2',
          'تنبيهات الصلاة والتذكيرات (افتراضي)',
          icon: '@drawable/ic_stat_islam',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          visibility: NotificationVisibility.public,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
      );

  static const int _khatmahReminderId = 8800;

  /// جدولة تذكير يومي متكرر لورد الختمة على قناة التنبيهات اللطيفة
  Future<void> scheduleKhatmahDailyReminder({
    required int hour,
    required int minute,
    required int wirdPages,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) return;

    try {
      await _plugin.cancel(id: _khatmahReminderId);
    } catch (_) {}

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _zonedScheduleWithFallback(
      id: _khatmahReminderId,
      title: 'حان موعد ورد الختمة اليومي 📖',
      body: 'وردك اليوم ($wirdPages صفحة) — اللهم بارك لنا في القرآن الكريم',
      scheduledDate: scheduled,
      primaryDetails: _notificationDetailsFor(
        channelId: NotificationChannelIds.reminder,
        soundResource: NotificationSoundResources.gentleChime,
        isPreReminder: true,
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'khatmah_reminder',
    );
  }

  Future<void> cancelKhatmahReminder() async {
    if (kIsWeb) return;
    if (_androidPlugin == null && _iosPlugin == null) return;
    try {
      await _plugin.cancel(id: _khatmahReminderId);
    } catch (_) {}
  }

  static const int adhkarMorningReminderId = 8901;
  static const int adhkarEveningReminderId = 8902;
  static const int adhkarSleepReminderId = 8903;

  /// جدولة تذكير يومي اختياري لأذكار الصباح أو المساء أو النوم
  Future<void> scheduleAdhkarReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) return;

    try {
      await _plugin.cancel(id: id);
    } catch (_) {}

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    bool canUseExact = false;
    if (_androidPlugin != null) {
      try {
        canUseExact =
            (await _androidPlugin!.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        canUseExact = false;
      }
    }

    await _zonedScheduleWithFallback(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      primaryDetails: _notificationDetailsFor(
        channelId: NotificationChannelIds.reminder,
        soundResource: NotificationSoundResources.gentleChime,
        isPreReminder: true,
      ),
      androidScheduleMode: canUseExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'adhkar_reminder:$id',
    );
  }

  Future<void> cancelAdhkarReminder(int id) async {
    if (kIsWeb) return;
    if (_androidPlugin == null && _iosPlugin == null) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// جدولة تذكير لمناسبة إسلامية أو الأيام البيض (معرّفات 9001..9050)
  Future<bool> scheduleOccasionReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    if (kIsWeb) return false;
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) return false;
    if (!scheduledAt.isAfter(DateTime.now())) return false;

    try {
      await _plugin.cancel(id: id);
    } catch (_) {}

    final tzDate = tz.TZDateTime.from(scheduledAt.toUtc(), tz.local);
    return _zonedScheduleWithFallback(
      id: id,
      title: title,
      body: body,
      scheduledDate: tzDate,
      primaryDetails: _notificationDetailsFor(
        channelId: NotificationChannelIds.reminder,
        soundResource: NotificationSoundResources.gentleChime,
        isPreReminder: true,
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'occasion:$id',
    );
  }

  Future<void> cancelOccasionReminder(int id) async {
    if (kIsWeb) return;
    if (_androidPlugin == null && _iosPlugin == null) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// إرسال إشعار تجريبي فوري لاختبار الصوت والقناة من الإعدادات
  Future<NotificationTestResult> sendTestNotification({
    PrayerAlertMode mode = PrayerAlertMode.adhan,
  }) async {
    if (kIsWeb) {
      return const NotificationTestResult.error(
        'تجربة التنبيه الصوتي متاحة على هواتف أندرويد و iOS.',
      );
    }
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) {
      return const NotificationTestResult.sent();
    }

    final permitted = await requestNotificationPermissionOnly();
    if (!permitted) {
      return const NotificationTestResult.permissionDenied();
    }

    final effectiveMode =
        mode == PrayerAlertMode.silent ? PrayerAlertMode.gentle : mode;
    final channelId =
        NotificationScheduleBuilder.channelIdForMode(effectiveMode);
    final soundResource =
        NotificationScheduleBuilder.soundResourceForMode(effectiveMode);

    try {
      await _plugin.cancel(id: 9999);
    } catch (_) {}

    try {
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
      return const NotificationTestResult.sent();
    } catch (e) {
      debugPrint('Custom sound test notification failed, retrying fallback: $e');
      try {
        await _plugin.show(
          id: 9999,
          title: 'تجربة تنبيه الأذان — إسلام',
          body: 'تنبيهات أوقات الصلاة تعمل بنجاح (نغمة النظام الافتراضية)',
          notificationDetails: _fallbackNotificationDetails(),
          payload: 'test',
        );
        return const NotificationTestResult.sent();
      } catch (fallbackErr) {
        return NotificationTestResult.error(
          'تعذّر عرض التنبيه الآن. تأكد من تفعيل إشعارات التطبيق من إعدادات الهاتف ($fallbackErr).',
        );
      }
    }
  }

  /// جدولة تنبيه تجريبي بعد 5 ثوانٍ للتحقق من عمل الجدولة بالخلفية حتى مع قفل الشاشة
  Future<NotificationTestResult> scheduleTestIn5Seconds() async {
    if (kIsWeb) {
      return const NotificationTestResult.error(
        'الجدولة بالخلفية متاحة على هواتف أندرويد و iOS.',
      );
    }
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) {
      return const NotificationTestResult.sent();
    }

    final permitted = await requestNotificationPermissionOnly();
    if (!permitted) {
      return const NotificationTestResult.permissionDenied();
    }

    bool canExact = true;
    final androidPlugin = _androidPlugin;
    if (androidPlugin != null) {
      try {
        canExact =
            (await androidPlugin.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        canExact = false;
      }
    }

    final fireAt = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));
    final ok = await _zonedScheduleWithFallback(
      id: 9998,
      title: 'نجحت تجربة الجدولة بالخلفية — إسلام',
      body: 'المنبّه المجدول يعمل بنجاح! ستصلك مواقيت الصلاة في وقتها بإذن الله.',
      scheduledDate: fireAt,
      primaryDetails: _notificationDetailsFor(
        channelId: NotificationChannelIds.takbir,
        soundResource: NotificationSoundResources.takbir,
        isPreReminder: false,
      ),
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'test_5s',
    );
    return ok
        ? const NotificationTestResult.sent()
        : const NotificationTestResult.error(
            'تعذّر جدولة التنبيه التجريبي. تأكد من السماح بالمنبّهات الدقيقة للتطبيق.',
          );
  }

  /// قراءة حالة الإشعارات المجدولة والأذونات مباشرة للعرض في لوحة فحص الإعدادات
  Future<NotificationDiagnostics> getDiagnostics() async {
    if (kIsWeb) {
      return const NotificationDiagnostics(
        notificationsEnabled: false,
        exactAlarmsEnabled: false,
        pendingCount: 0,
      );
    }
    await initialize();
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null && _iosPlugin == null) {
      return const NotificationDiagnostics(
        notificationsEnabled: true,
        exactAlarmsEnabled: true,
        pendingCount: 0,
      );
    }

    bool notifEnabled = true;
    bool exactEnabled = true;
    int pendingCount = 0;

    if (androidPlugin != null) {
      try {
        notifEnabled = (await androidPlugin.areNotificationsEnabled()) ?? true;
      } catch (_) {}
      try {
        exactEnabled =
            (await androidPlugin.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        exactEnabled = false;
      }
    }

    try {
      final pending = await _plugin.pendingNotificationRequests();
      pendingCount = pending.length;
    } catch (_) {}

    return NotificationDiagnostics(
      notificationsEnabled: notifEnabled,
      exactAlarmsEnabled: exactEnabled,
      pendingCount: pendingCount,
    );
  }

  /// جدولة التذكيرات الدورية (التسبيح والأدعية والصلاة على النبي ﷺ) وتذكيرات السنن (الجمعة، الضحى، قيام الليل)
  Future<int> rescheduleSmartReminders(SmartRemindersSettings settings) async {
    if (kIsWeb) return 0;
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) return 0;

    // إلغاء التذكيرات الدورية والسنن السابقة في النطاق 8100..8210 دون المساس بالأذان أو الختمة
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final req in pending) {
        if (req.id >= 8100 && req.id <= 8210) {
          await _plugin.cancel(id: req.id);
        }
      }
    } catch (e) {
      debugPrint('Failed to cancel previous smart reminders: $e');
    }

    final now = DateTime.now();
    int scheduledCount = 0;

    // 1. التذكيرات الدورية المتجددة (36 موعداً قادماً خارج ساعات الهدوء الليلي)
    final slots = SmartRemindersScheduleBuilder.buildPeriodicSlots(
      settings: settings,
      now: now,
    );
    for (final slot in slots) {
      final tzDate = tz.TZDateTime.from(slot.scheduledAt.toUtc(), tz.local);
      final ok = await _zonedScheduleWithFallback(
        id: slot.id,
        title: slot.message.title,
        body: slot.message.body,
        scheduledDate: tzDate,
        primaryDetails: _smartReminderNotificationDetails(slot.message),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'smart_periodic:${slot.message.id}',
      );
      if (ok) scheduledCount++;
    }

    // 2. تذكير سنن يوم الجمعة (سورة الكهف صباحاً + ساعة الاستجابة عصراً)
    if (settings.fridayEnabled) {
      final fridayMorningAt = SmartRemindersScheduleBuilder.nextFridayAt(
        now,
        settings.fridayHour,
        settings.fridayMinute,
      );
      final okMorning = await _zonedScheduleWithFallback(
        id: SmartRemindersScheduleBuilder.fridayMorningId,
        title: SmartRemindersCatalog.fridayMorning.title,
        body: SmartRemindersCatalog.fridayMorning.body,
        scheduledDate: tz.TZDateTime.from(fridayMorningAt.toUtc(), tz.local),
        primaryDetails:
            _smartReminderNotificationDetails(SmartRemindersCatalog.fridayMorning),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'smart_friday_morning',
      );
      if (okMorning) scheduledCount++;

      final fridayAfternoonAt = SmartRemindersScheduleBuilder.nextFridayAt(
        now,
        16,
        30,
      );
      final okAfternoon = await _zonedScheduleWithFallback(
        id: SmartRemindersScheduleBuilder.fridayAfternoonId,
        title: SmartRemindersCatalog.fridayAfternoon.title,
        body: SmartRemindersCatalog.fridayAfternoon.body,
        scheduledDate: tz.TZDateTime.from(fridayAfternoonAt.toUtc(), tz.local),
        primaryDetails: _smartReminderNotificationDetails(
          SmartRemindersCatalog.fridayAfternoon,
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'smart_friday_afternoon',
      );
      if (okAfternoon) scheduledCount++;
    }

    // 3. تذكير صلاة الضحى اليومي
    if (settings.duhaEnabled) {
      final duhaAt = SmartRemindersScheduleBuilder.nextDailyAt(
        now,
        settings.duhaHour,
        settings.duhaMinute,
      );
      final okDuha = await _zonedScheduleWithFallback(
        id: SmartRemindersScheduleBuilder.duhaId,
        title: SmartRemindersCatalog.duhaPrayer.title,
        body: SmartRemindersCatalog.duhaPrayer.body,
        scheduledDate: tz.TZDateTime.from(duhaAt.toUtc(), tz.local),
        primaryDetails:
            _smartReminderNotificationDetails(SmartRemindersCatalog.duhaPrayer),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'smart_duha',
      );
      if (okDuha) scheduledCount++;
    }

    // 4. تذكير قيام الليل والوتر اليومي
    if (settings.qiyamEnabled) {
      final qiyamAt = SmartRemindersScheduleBuilder.nextDailyAt(
        now,
        settings.qiyamHour,
        settings.qiyamMinute,
      );
      final okQiyam = await _zonedScheduleWithFallback(
        id: SmartRemindersScheduleBuilder.qiyamId,
        title: SmartRemindersCatalog.qiyamPrayer.title,
        body: SmartRemindersCatalog.qiyamPrayer.body,
        scheduledDate: tz.TZDateTime.from(qiyamAt.toUtc(), tz.local),
        primaryDetails:
            _smartReminderNotificationDetails(SmartRemindersCatalog.qiyamPrayer),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'smart_qiyam',
      );
      if (okQiyam) scheduledCount++;
    }

    return scheduledCount;
  }

  /// إرسال إشعار معاينة فوري لشكل تذكير الذكر/الدعاء على الهاتف
  Future<NotificationTestResult> sendSmartReminderPreview(
    SmartReminderMessage message,
  ) async {
    if (kIsWeb) {
      return const NotificationTestResult.error(
        'تجربة الإشعار الفعلي متاحة على هواتف أندرويد و iOS.',
      );
    }
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) {
      return const NotificationTestResult.sent();
    }

    final permitted = await requestNotificationPermissionOnly();
    if (!permitted) {
      return const NotificationTestResult.permissionDenied();
    }

    try {
      await _plugin.cancel(id: 9997);
    } catch (_) {}

    try {
      await _plugin.show(
        id: 9997,
        title: message.title,
        body: message.body,
        notificationDetails: _smartReminderNotificationDetails(message),
        payload: 'smart_preview:${message.id}',
      );
      return const NotificationTestResult.sent();
    } catch (e) {
      debugPrint('Smart reminder preview failed, trying fallback: $e');
      try {
        await _plugin.show(
          id: 9997,
          title: message.title,
          body: message.expandedNotificationText,
          notificationDetails: _fallbackNotificationDetails(),
          payload: 'smart_preview:${message.id}',
        );
        return const NotificationTestResult.sent();
      } catch (fallbackErr) {
        return NotificationTestResult.error(
          'تعذّر عرض الإشعار الآن. تأكد من تفعيل إشعارات التطبيق ($fallbackErr).',
        );
      }
    }
  }

  /// جدولة إشعار معاينة للذكر/الدعاء بعد 5 ثوانٍ لتجربة ظهوره على شاشة القفل
  Future<NotificationTestResult> scheduleSmartReminderPreviewIn5Seconds(
    SmartReminderMessage message,
  ) async {
    if (kIsWeb) {
      return const NotificationTestResult.error(
        'تجربة الجدولة بالخلفية متاحة على هواتف أندرويد و iOS.',
      );
    }
    await initialize();
    if (_androidPlugin == null && _iosPlugin == null) {
      return const NotificationTestResult.sent();
    }

    final permitted = await requestNotificationPermissionOnly();
    if (!permitted) {
      return const NotificationTestResult.permissionDenied();
    }

    bool canExact = true;
    final androidPlugin = _androidPlugin;
    if (androidPlugin != null) {
      try {
        canExact =
            (await androidPlugin.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        canExact = false;
      }
    }

    final fireAt = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));
    final ok = await _zonedScheduleWithFallback(
      id: 9996,
      title: message.title,
      body: message.body,
      scheduledDate: fireAt,
      primaryDetails: _smartReminderNotificationDetails(message),
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'smart_preview_5s:${message.id}',
    );
    return ok
        ? const NotificationTestResult.sent()
        : const NotificationTestResult.error(
            'تعذّر جدولة إشعار التجربة. تأكد من السماح بالإشعارات للتطبيق.',
          );
  }

  NotificationDetails _smartReminderNotificationDetails(
    SmartReminderMessage message,
  ) {
    final styleInfo = BigTextStyleInformation(
      message.expandedNotificationText,
      contentTitle: message.title,
      summaryText: 'تطبيق إسلام • تذكير لطيف',
    );

    return NotificationDetails(
      android: AndroidNotificationDetails(
        NotificationChannelIds.smartReminders,
        'التذكيرات الدورية والأدعية والتسبيح',
        channelDescription:
            'إشعارات متجددة للتسبيح والأدعية والصلاة على النبي ﷺ والسنن',
        icon: '@drawable/ic_stat_islam',
        color: const Color(0xFF0A4D40),
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound(
          NotificationSoundResources.gentleChime,
        ),
        styleInformation: styleInfo,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: false,
      ),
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
        icon: '@drawable/ic_stat_islam',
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

  /// عرض إشعار فوري للإشعارات الإدارية أو إشعارات التحديث (عبر FCM أو المزامنة المحلية)
  Future<void> showInstantAdminNotification({
    required String title,
    required String body,
    String payload = 'admin_general',
    int? notificationId,
  }) async {
    if (kIsWeb) return;
    await initialize();
    try {
      final id =
          notificationId ?? (94000 + (DateTime.now().millisecondsSinceEpoch % 5000));
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'islam_admin_channel',
            'تنبيهات التحديث والأذكار الجديدة',
            channelDescription:
                'إشعارات التحديثات الجديدة والأذكار المتجددة من تطبيق إسلام',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_stat_islam',
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('showInstantAdminNotification warning: $e');
    }
  }
}

enum NotificationTestStatus { sent, permissionDenied, error }

class NotificationTestResult {
  const NotificationTestResult.sent()
      : status = NotificationTestStatus.sent,
        message = null;

  const NotificationTestResult.permissionDenied()
      : status = NotificationTestStatus.permissionDenied,
        message =
            'إذن الإشعارات غير مفعّل. يرجى السماح بالإشعارات لتطبيق «إسلام» من إعدادات الهاتف.';

  const NotificationTestResult.error(this.message)
      : status = NotificationTestStatus.error;

  final NotificationTestStatus status;
  final String? message;

  bool get isSent => status == NotificationTestStatus.sent;
}

class NotificationDiagnostics {
  const NotificationDiagnostics({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
    required this.pendingCount,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;
  final int pendingCount;
}
