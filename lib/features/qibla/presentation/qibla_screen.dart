import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/features/qibla/data/compass_service.dart';
import 'package:islam/features/qibla/domain/qibla_calculator.dart';
import 'package:islam/features/qibla/presentation/widgets/qibla_compass_painter.dart';
import 'package:islam/l10n/app_localizations.dart';

final qiblaCalculatorProvider = Provider<QiblaCalculator>(
  (_) => const QiblaCalculator(),
);

final compassServiceProvider = Provider<CompassService>(
  (_) => const CompassService(),
);

final qiblaStyleProvider =
    NotifierProvider<QiblaStyleNotifier, QiblaCompassStyle>(
  QiblaStyleNotifier.new,
);

class QiblaStyleNotifier extends Notifier<QiblaCompassStyle> {
  static const _kStyle = 'qibla_compass_style';

  @override
  QiblaCompassStyle build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return QiblaCompassStyle.fromKey(prefs.getString(_kStyle));
  }

  Future<void> setStyle(QiblaCompassStyle style) async {
    state = style;
    await ref.read(sharedPreferencesProvider).setString(_kStyle, style.key);
  }
}

/// شاشة بوصلة القبلة المتكاملة بـ 3 أنماط فنية + اهتزاز عند التطابق + دليل المعايرة + وضع بديل
class QiblaScreen extends ConsumerStatefulWidget {
  const QiblaScreen({super.key});

  @override
  ConsumerState<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends ConsumerState<QiblaScreen> {
  StreamSubscription<CompassReading>? _sub;
  CompassReading _reading = const CompassReading(
    heading: 0,
    accuracy: CompassAccuracy.high,
    hasSensor: false,
  );
  bool _hasReceivedEvent = false;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(compassServiceProvider).readings().listen((reading) {
      if (!mounted) return;
      final loc = ref.read(settingsProvider).location;
      final qibla = ref
          .read(qiblaCalculatorProvider)
          .calculate(latitude: loc.latitude, longitude: loc.longitude);
      final alignedNow = reading.hasSensor &&
          QiblaCalculator.isAligned(
            deviceHeading: reading.heading,
            qiblaBearing: qibla.bearingDegrees,
          );

      if (alignedNow && !_wasAligned) {
        HapticFeedback.mediumImpact();
      }
      _wasAligned = alignedNow;

      setState(() {
        _hasReceivedEvent = true;
        _reading = reading;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _showCalibrationGuide() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '∞',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppLocalizations.of(context).qiblaCalibrate,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'حرّك هاتفك في الهواء على شكل الرقم (8) أو علامة اللانهاية (∞) ثلاث مرات متتالية، وابتعد عن الأجسام المعدنية والمغناطيس للحصول على أعلى دقة للبوصلة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.65),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(AppLocalizations.of(context).done),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final style = ref.watch(qiblaStyleProvider);
    final qibla = ref.watch(qiblaCalculatorProvider).calculate(
          latitude: settings.location.latitude,
          longitude: settings.location.longitude,
        );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final hasSensor = _hasReceivedEvent && _reading.hasSensor;
    final delta = QiblaCalculator.shortestDeltaDegrees(
      deviceHeading: _reading.heading,
      qiblaBearing: qibla.bearingDegrees,
    );
    final isAligned = hasSensor && delta.abs() <= 3.0;

    final bearingInt = qibla.bearingDegrees.round();
    final bearingStr = ArabicFormatters.formatInt(
      bearingInt,
      useArabicDigits: settings.useArabicDigits,
    );
    final distanceStr = ArabicFormatters.formatInt(
      qibla.distanceKm.round(),
      useArabicDigits: settings.useArabicDigits,
    );
    final deltaAbsStr = ArabicFormatters.formatInt(
      delta.abs().round(),
      useArabicDigits: settings.useArabicDigits,
    );

    final statusText = !hasSensor
        ? '${l10n.qiblaAngleLabel}: $bearingStr° (${qibla.directionLabelAr})'
        : (isAligned
            ? l10n.qiblaAligned
            : (delta > 0
                ? '${l10n.qiblaTurnRight} ($deltaAbsStr°)'
                : '${l10n.qiblaTurnLeft} ($deltaAbsStr°)'));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.qiblaTitle),
        actions: [
          IconButton(
            tooltip: l10n.qiblaCalibrate,
            onPressed: _showCalibrationGuide,
            icon: const Icon(Icons.explore_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // بطاقة المدينة الحالية مع إمكانية التحديث الفوري
          Card(
            child: ListTile(
              onTap: () => showCityPickerSheet(context),
              leading: CircleAvatar(
                backgroundColor: primary.withValues(alpha: 0.12),
                child: Icon(Icons.location_on_rounded, color: primary),
              ),
              title: Text(
                settings.location.displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'اتجاه الكعبة المشرفة: ${qibla.directionLabelAr} ($bearingStr°)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: secondaryText),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          ),
          const SizedBox(height: 12),

          // اختيار شكل البوصلة (3 أنماط)
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<QiblaCompassStyle>(
              showSelectedIcon: false,
              segments: [
                for (final s in QiblaCompassStyle.values)
                  ButtonSegment(
                    value: s,
                    label: Text(
                      s.arabicName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
              selected: {style},
              onSelectionChanged: (v) =>
                  ref.read(qiblaStyleProvider.notifier).setStyle(v.first),
            ),
          ),
          const SizedBox(height: 16),

          // شارة حالة التطابق مع القبلة
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isAligned
                  ? AppColors.gold.withValues(alpha: isDark ? 0.24 : 0.16)
                  : primary.withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isAligned
                    ? AppColors.gold
                    : primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isAligned
                      ? Icons.verified_rounded
                      : (hasSensor
                          ? Icons.navigation_rounded
                          : Icons.explore_rounded),
                  color: isAligned ? AppColors.gold : primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isAligned ? AppColors.gold : primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // القرص التفاعلي لبوصلة القبلة
          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: CustomPaint(
                painter: QiblaCompassPainter(
                  headingDegrees: _reading.heading,
                  qiblaBearingDegrees: qibla.bearingDegrees,
                  style: style,
                  isAligned: isAligned,
                  isDark: isDark,
                  hasSensor: hasSensor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // بطاقات المعلومات (زاوية القبلة + المسافة لمكة + الدقة)
          Row(
            children: [
              Expanded(
                child: _QiblaMetricCard(
                  icon: Icons.architecture_rounded,
                  label: l10n.qiblaAngleLabel,
                  value: '$bearingStr°',
                  sub: qibla.directionLabelAr,
                  primary: primary,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QiblaMetricCard(
                  icon: Icons.mosque_rounded,
                  label: l10n.qiblaDistanceLabel,
                  value: '$distanceStr كم',
                  sub: 'إلى الكعبة',
                  primary: primary,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // تنبيه المعايرة أو الوضع البديل للهواتف بدون مستشعر مغناطيسي
          if (!hasSensor)
            Card(
              color: AppColors.gold.withValues(alpha: isDark ? 0.14 : 0.1),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.qiblaNoSensorTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${l10n.qiblaNoSensorDesc} وجّه الشمال (ش) إلى الشمال الحقيقي وسيدلّك رمز الكعبة الذهبي على القبلة ($bearingStr° ${qibla.directionLabelAr}).',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.55,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: ListTile(
                onTap: _showCalibrationGuide,
                leading: Icon(
                  _reading.needsCalibration
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  color: _reading.needsCalibration ? AppColors.gold : primary,
                ),
                title: Text(
                  'دقة المستشعر: ${_reading.accuracyLabelAr}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  _reading.needsCalibration
                      ? 'اضغط هنا لمعايرة البوصلة بحركة ∞'
                      : 'ضع الهاتف بشكل أفقي وبعيداً عن المعادن لأفضل دقة',
                  style: TextStyle(fontSize: 12, color: secondaryText),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
        ],
      ),
    );
  }
}

class _QiblaMetricCard extends StatelessWidget {
  const _QiblaMetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.primary,
    required this.isDark,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color primary;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          children: [
            Icon(icon, color: primary, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
