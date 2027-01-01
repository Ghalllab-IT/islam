import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/router/app_router.dart';
import 'package:islam/core/services/app_update_service.dart';
import 'package:islam/core/services/auth_service.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/services/push_notification_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_theme.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:islam/features/streak/presentation/streak_provider.dart';
import 'package:islam/features/widgets/prayer_widget_sync_service.dart';
import 'package:islam/l10n/app_localizations.dart';

class IslamApp extends ConsumerStatefulWidget {
  const IslamApp({super.key});

  @override
  ConsumerState<IslamApp> createState() => _IslamAppState();
}

class _IslamAppState extends ConsumerState<IslamApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // تسجيل الزيارة اليومية + مزامنة الأذكار بالكيلوبايت + تهيئة إشعارات FCM + التحقق من الجلسة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(streakProvider.notifier).recordTodayVisit();
      unawaited(ref.read(authProvider.notifier).refreshSessionSilently());
      unawaited(ref.read(dynamicContentProvider.notifier).syncSilentlyOnce());
      unawaited(
        PushNotificationService.initialize(
          localNotifications: ref.read(prayerNotificationServiceProvider),
          onAdhkarPushReceived: () {
            if (mounted) {
              unawaited(
                ref
                    .read(dynamicContentProvider.notifier)
                    .syncNow(notifyNewAnnouncements: true),
              );
            }
          },
          onUpdatePushReceived: () {
            if (mounted) {
              unawaited(
                ref
                    .read(appUpdateProvider.notifier)
                    .checkForUpdates(manual: true),
              );
            }
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(dynamicContentProvider.notifier).syncOnResume());
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(appRouterProvider);

    // تفعيل المزامنة التلقائية لجدولة الأذان والتذكيرات الدورية وأذكار الصباح والمساء وويدجت الشاشة الرئيسية
    ref.watch(notificationSyncProvider);
    ref.watch(smartRemindersSyncProvider);
    ref.watch(adhkarRemindersSyncProvider);
    ref.watch(prayerWidgetSyncProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: AppBranding.appNameAr,
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      routerConfig: router,
    );
  }
}
