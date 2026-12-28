import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/prayer_times/presentation/widgets/city_picker_sheet.dart';
import 'package:islam/features/traveler/presentation/traveler_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة «خدمة المسافر»: وضع المسافر، تبديل المدينة السريع، أحكام القصر والجمع، وأدعية السفر من حصن المسلم
class TravelerScreen extends ConsumerWidget {
  const TravelerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final traveler = ref.watch(travelerProvider);
    final bundleAsync = ref.watch(adhkarBundleProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.travelerTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          // 1. بطاقة حالة وضع المسافر والتحكم السريع بالموقع
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: traveler.isTravelerMode
                    ? const [
                        Color(0xFF0A4D40),
                        Color(0xFF0D6E5B),
                        Color(0xFF13314A),
                      ]
                    : [
                        isDark ? AppColors.darkCard : const Color(0xFF23395B),
                        isDark
                            ? AppColors.navySurfaceElevated
                            : const Color(0xFF15253D),
                      ],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.goldDark.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.luggage_rounded,
                        color: AppColors.goldDark,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            traveler.isTravelerMode
                                ? l10n.travelerModeActive
                                : l10n.travelerModeInactive,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'الموقع الحالي: ${settings.location.displayLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: traveler.isTravelerMode,
                      onChanged: (val) => ref
                          .read(travelerProvider.notifier)
                          .setTravelerMode(val),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => showCityPickerSheet(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                        ),
                        icon: const Icon(Icons.my_location_rounded, size: 17),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'تغيير المدينة',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (traveler.isTravelerMode &&
                        traveler.homeCity != null &&
                        traveler.homeCity!.id != settings.location.id) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await ref
                                .read(travelerProvider.notifier)
                                .returnToHomeCity();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'حمداً لله على السلامة! تمت العودة إلى ${traveler.homeCity!.displayLabel}',
                                ),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.goldDark,
                            foregroundColor: AppColors.navyDeep,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                          ),
                          icon: const Icon(Icons.home_rounded, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'العودة لمدينتي',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. جدول قصر الصلوات للمسافر
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.mosque_rounded, color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'عدد ركعات الصلاة للمسافر (القصر)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const _PrayerQasrRow(
                    name: 'صلاة الفجر',
                    normal: '2 ركعتان',
                    travel: '2 ركعتان (لا تُقصر)',
                    isShortened: false,
                  ),
                  const Divider(height: 14),
                  const _PrayerQasrRow(
                    name: 'صلاة الظهر',
                    normal: '4 ركعات',
                    travel: '2 ركعتان (قصر + تُجمع مع العصر)',
                    isShortened: true,
                  ),
                  const Divider(height: 14),
                  const _PrayerQasrRow(
                    name: 'صلاة العصر',
                    normal: '4 ركعات',
                    travel: '2 ركعتان (قصر + تُجمع مع الظهر)',
                    isShortened: true,
                  ),
                  const Divider(height: 14),
                  const _PrayerQasrRow(
                    name: 'صلاة المغرب',
                    normal: '3 ركعات',
                    travel: '3 ركعات (لا تُقصر + تُجمع مع العشاء)',
                    isShortened: false,
                  ),
                  const Divider(height: 14),
                  const _PrayerQasrRow(
                    name: 'صلاة العشاء',
                    normal: '4 ركعات',
                    travel: '2 ركعتان (قصر + تُجمع مع المغرب)',
                    isShortened: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. أحكام السفر المختصرة
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.menu_book_rounded, color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'ملخص رخص وأحكام السفر',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• مسافة القصر عند جمهور الفقهاء نحو 80–85 كم، ويبدأ الترخص بمجاوزة عمران البلد.\n'
                    '• يصح جمع التقديم (في وقت الأولى) وجمع التأخير (في وقت الثانية) بين الظهر والعصر، وبين المغرب والعشاء.\n'
                    '• لا تُقصر الصلاة إذا ائتمَّ المسافر بإمام مقيم، بل يُتمّها أربعاً متابعةً لإمامه.\n'
                    '• للمسافر المسح على الخفين ثلاثة أيام بلياليهن (72 ساعة)، ورخصة الفطر في رمضان مع القضاء لاحقاً.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.65,
                      color: secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. أدعية السفر من «حصن المسلم» المحلي
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(
              'أدعية وأذكار السفر (من حصن المسلم)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          bundleAsync.when(
            loading: () => Center(child: CircularProgressIndicator(color: primary)),
            error: (_, _) => const SizedBox.shrink(),
            data: (bundle) {
              const orderedTravelIds = [
                'hisn_ch_96', // دعاء السفر
                'hisn_ch_95', // دعاء الركوب
                'hisn_ch_97', // دعاء دخول القرية أو البلدة
                'hisn_ch_99', // الدعاء إذا تعس المركوب
                'hisn_ch_100', // دعاء المسافر للمقيم
                'hisn_ch_101', // دعاء المقيم للمسافر
                'hisn_ch_102', // التكبير والتسبيح في سير السفر
                'hisn_ch_103', // دعاء المسافر إذا أسحر
                'hisn_ch_104', // الدعاء إذا نزل منزلاً في سفر
                'hisn_ch_105', // ذكر الرجوع من السفر
              ];
              final allHisn = [
                for (final g in bundle.hisnGroups) ...g.chapters,
              ];
              final byId = {for (final c in allHisn) c.id: c};
              final travelChapters = [
                for (final id in orderedTravelIds)
                  if (byId.containsKey(id)) byId[id]!,
              ];
              return Card(
                child: Column(
                  children: [
                    for (int i = 0; i < travelChapters.length; i++) ...[
                      ListTile(
                        onTap: () => context
                            .push('/adhkar/read/${travelChapters[i].id}'),
                        leading: CircleAvatar(
                          radius: 17,
                          backgroundColor: primary.withValues(alpha: 0.12),
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            size: 17,
                            color: primary,
                          ),
                        ),
                        title: Text(
                          travelChapters[i].title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                      if (i < travelChapters.length - 1)
                        const Divider(height: 1),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PrayerQasrRow extends StatelessWidget {
  const _PrayerQasrRow({
    required this.name,
    required this.normal,
    required this.travel,
    required this.isShortened,
  });

  final String name;
  final String normal;
  final String travel;
  final bool isShortened;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        Expanded(
          flex: 4,
          child: Text(
            travel,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isShortened ? primary : null,
            ),
          ),
        ),
      ],
    );
  }
}
