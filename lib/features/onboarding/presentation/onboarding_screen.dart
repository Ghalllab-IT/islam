import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/theme/prayer_sky_palette.dart';
import 'package:islam/features/home/presentation/widgets/mosque_silhouette_painter.dart';
import 'package:islam/features/notifications/presentation/notification_provider.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة الترحيب السريعة ذات الخطوتين عند أول تشغيل للتطبيق
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  int _step = 0;
  bool _detectingGps = false;
  bool _notificationsGranted = false;
  bool _awaitingSettingsReturn = false;
  String? _statusMessage;
  bool _isSuccessMessage = false;
  bool _needsLocationService = false;
  bool _needsAppSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _awaitingSettingsReturn &&
        !_detectingGps) {
      _awaitingSettingsReturn = false;
      _detectLocation();
    }
  }

  Future<void> _detectLocation() async {
    setState(() {
      _detectingGps = true;
      _statusMessage = null;
      _isSuccessMessage = false;
      _needsLocationService = false;
      _needsAppSettings = false;
    });

    final result =
        await ref.read(locationServiceProvider).detectCurrentLocation();

    if (!mounted) return;
    if (result.isSuccess && result.location != null) {
      await ref.read(settingsProvider.notifier).setLocation(result.location!);
      if (!mounted) return;
      setState(() {
        _detectingGps = false;
        _isSuccessMessage = true;
        _statusMessage =
            'تم جلب موقعك الفعلي وحفظه محلياً — يمكنك إغلاق الموقع (GPS) الآن بأمان.';
      });
    } else {
      setState(() {
        _detectingGps = false;
        _isSuccessMessage = false;
        _statusMessage = result.errorMessage;
        _needsLocationService = result.needsLocationService;
        _needsAppSettings = result.needsAppSettings;
      });
    }
  }

  Future<void> _openLocationOrAppSettings() async {
    final service = ref.read(locationServiceProvider);
    _awaitingSettingsReturn = true;
    if (_needsLocationService) {
      await service.openLocationSettings();
    } else if (_needsAppSettings) {
      await service.openAppSettings();
    }
  }

  Future<void> _enableNotifications() async {
    final service = ref.read(prayerNotificationServiceProvider);
    final granted = await service.requestPermissions();
    if (!mounted) return;
    setState(() {
      _notificationsGranted = granted;
    });
  }

  Future<void> _finishOnboarding() async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      body: Column(
        children: [
          // هيدر مسجد ترحيبي هادئ
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(32),
            ),
            child: SizedBox(
              height: 215 + MediaQuery.paddingOf(context).top,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: MosqueSilhouettePainter(
                      palette: PrayerSkyPalette.forPhase(
                        _step == 0 ? DayPhase.maghrib : DayPhase.isha,
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            l10n.onboardingWelcomeTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(color: Colors.black38, blurRadius: 8),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.appTagline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // مؤشر الخطوتين
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _StepDot(active: _step == 0),
                              const SizedBox(width: 8),
                              _StepDot(active: _step == 1),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // محتوى الخطوة الحالية
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: _step == 0
                    ? _Step1Location(
                        key: const ValueKey('step_location'),
                        cityLabel: settings.location.displayLabel,
                        isDetecting: _detectingGps,
                        statusMessage: _statusMessage,
                        isSuccessMessage: _isSuccessMessage,
                        needsLocationService: _needsLocationService,
                        needsAppSettings: _needsAppSettings,
                        primary: primary,
                        secondaryText: secondaryText,
                        onDetectGps: _detectLocation,
                        onOpenSettings: _openLocationOrAppSettings,
                        onChooseManual: () => showCityPickerSheet(context),
                      )
                    : _Step2Notifications(
                        key: const ValueKey('step_notifications'),
                        granted: _notificationsGranted,
                        primary: primary,
                        secondaryText: secondaryText,
                        onEnable: _enableNotifications,
                      ),
              ),
            ),
          ),

          // أزرار المتابعة السفلية
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: _step == 0
                        ? () => setState(() => _step = 1)
                        : _finishOnboarding,
                    child: Text(_step == 0 ? l10n.next : l10n.startApp),
                  ),
                  if (_step == 1 && !_notificationsGranted) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _finishOnboarding,
                      child: Text(l10n.skipForNow),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: active ? 28 : 9,
      height: 9,
      decoration: BoxDecoration(
        color: active ? AppColors.goldDark : Colors.white.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

class _Step1Location extends StatelessWidget {
  const _Step1Location({
    super.key,
    required this.cityLabel,
    required this.isDetecting,
    required this.statusMessage,
    required this.isSuccessMessage,
    required this.needsLocationService,
    required this.needsAppSettings,
    required this.primary,
    required this.secondaryText,
    required this.onDetectGps,
    required this.onOpenSettings,
    required this.onChooseManual,
  });

  final String cityLabel;
  final bool isDetecting;
  final String? statusMessage;
  final bool isSuccessMessage;
  final bool needsLocationService;
  final bool needsAppSettings;
  final Color primary;
  final Color secondaryText;
  final VoidCallback onDetectGps;
  final VoidCallback onOpenSettings;
  final VoidCallback onChooseManual;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: primary.withValues(alpha: 0.12),
          child: Icon(Icons.location_on_rounded, color: primary, size: 34),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.onboardingStep1Title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingStep1Desc,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.6, color: secondaryText),
        ),
        const SizedBox(height: 20),

        // بطاقة الموقع المختار حالياً
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.locationSelected(cityLabel),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (statusMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            statusMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              fontWeight: isSuccessMessage ? FontWeight.w600 : FontWeight.w500,
              color: isSuccessMessage
                  ? primary
                  : Theme.of(context).colorScheme.error,
            ),
          ),
        ],

        if (needsLocationService || needsAppSettings) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: onOpenSettings,
            icon: const Icon(Icons.location_searching_rounded, size: 19),
            label: Text(
              needsLocationService
                  ? 'تفعيل الموقع (GPS) لمرة واحدة الآن'
                  : 'فتح إعدادات الإذن',
            ),
          ),
        ],

        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: isDetecting ? null : onDetectGps,
          icon: isDetecting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location_rounded),
          label: Text(
            isDetecting ? l10n.detectingLocation : l10n.detectLocationGps,
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onChooseManual,
          icon: const Icon(Icons.search_rounded),
          label: Text(l10n.chooseCityManually),
        ),
      ],
    );
  }
}

class _Step2Notifications extends StatelessWidget {
  const _Step2Notifications({
    super.key,
    required this.granted,
    required this.primary,
    required this.secondaryText,
    required this.onEnable,
  });

  final bool granted;
  final Color primary;
  final Color secondaryText;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: primary.withValues(alpha: 0.12),
          child: Icon(
            granted
                ? Icons.notifications_active_rounded
                : Icons.notifications_none_rounded,
            color: primary,
            size: 34,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.onboardingStep2Title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingStep2Desc,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, height: 1.6, color: secondaryText),
        ),
        const SizedBox(height: 24),
        if (granted)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_rounded, color: primary),
                const SizedBox(width: 8),
                Text(
                  l10n.notificationsEnabled,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ],
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: onEnable,
            icon: const Icon(Icons.notifications_active_outlined),
            label: Text(l10n.enableNotifications),
          ),
      ],
    );
  }
}
