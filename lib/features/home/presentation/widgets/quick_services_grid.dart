import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/home/presentation/widgets/islamic_service_icons.dart';
import 'package:islam/l10n/app_localizations.dart';

class IslamicServiceItem {
  const IslamicServiceItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.isAvailable,
    this.upcomingPhaseLabel,
    this.isNew = false,
  });

  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final bool isAvailable;
  final String? upcomingPhaseLabel;
  final bool isNew;
}

/// شبكة الخدمات الإسلامية السريعة في الشاشة الرئيسية بأيقونات فيكتور إسلامية مخصصة (5 صفوف × 4 أعمدة)
class QuickServicesGrid extends StatelessWidget {
  const QuickServicesGrid({
    super.key,
    required this.onServiceTap,
  });

  final ValueChanged<IslamicServiceItem> onServiceTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final items = [
      // الصف 1: خدمات القرآن الكريم والتجويد والتحفيظ
      IslamicServiceItem(
        id: 'quran',
        title: l10n.serviceQuran,
        icon: Icons.menu_book_rounded,
        color: AppColors.serviceQuran,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'khatmah',
        title: l10n.serviceKhatmah,
        icon: Icons.auto_stories_rounded,
        color: AppColors.serviceKhatmah,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'tajweed',
        title: 'التجويد',
        icon: Icons.palette_rounded,
        color: IslamicServicePalette.tajweed,
        isAvailable: true,
        isNew: true,
      ),
      const IslamicServiceItem(
        id: 'hifz',
        title: 'التسميع',
        icon: Icons.mic_rounded,
        color: IslamicServicePalette.hifz,
        isAvailable: true,
        isNew: true,
      ),

      // الصف 2: التفسير والمكتبة والبحث والكنوز
      const IslamicServiceItem(
        id: 'tafsirs',
        title: 'التفاسير',
        icon: Icons.library_books_rounded,
        color: IslamicServicePalette.tafsirs,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'library',
        title: 'المكتبة',
        icon: Icons.menu_book_outlined,
        color: IslamicServicePalette.library,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'search',
        title: 'بحث سريع',
        icon: Icons.search_rounded,
        color: Color(0xFFB7791F),
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'kunooz',
        title: 'كنوز الأجر',
        icon: Icons.auto_awesome_rounded,
        color: IslamicServicePalette.kunooz,
        isAvailable: true,
      ),

      // الصف 3: الأذكار والسبحة والأدعية وحصن المسلم
      IslamicServiceItem(
        id: 'adhkar',
        title: l10n.serviceAdhkar,
        icon: Icons.wb_sunny_outlined,
        color: AppColors.serviceAdhkar,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'tasbih',
        title: l10n.serviceTasbih,
        icon: Icons.grain_rounded,
        color: AppColors.serviceTasbih,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'duas',
        title: l10n.serviceDuas,
        icon: Icons.volunteer_activism_rounded,
        color: AppColors.serviceDuas,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'hisn',
        title: 'حصن المسلم',
        icon: Icons.shield_outlined,
        color: IslamicServicePalette.hisn,
        isAvailable: true,
      ),

      // الصف 4: القبلة والتقويم والزكاة وطاعاتك
      IslamicServiceItem(
        id: 'qibla',
        title: l10n.serviceQibla,
        icon: Icons.explore_rounded,
        color: AppColors.serviceQibla,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'calendar',
        title: l10n.serviceCalendar,
        icon: Icons.calendar_month_rounded,
        color: AppColors.serviceCalendar,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'zakat',
        title: l10n.serviceZakat,
        icon: Icons.calculate_rounded,
        color: AppColors.serviceZakat,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'taatak',
        title: l10n.serviceTaatak,
        icon: Icons.workspace_premium_rounded,
        color: AppColors.serviceTaatak,
        isAvailable: true,
      ),

      // الصف 5: المسافر والأذان والتذكيرات والإعدادات
      IslamicServiceItem(
        id: 'traveler',
        title: l10n.serviceTraveler,
        icon: Icons.luggage_rounded,
        color: AppColors.serviceTraveler,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'adhan',
        title: l10n.serviceNotifications,
        icon: Icons.notifications_active_rounded,
        color: AppColors.serviceAdhan,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'reminders',
        title: 'التذكيرات',
        icon: Icons.notifications_none_rounded,
        color: IslamicServicePalette.reminders,
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'settings',
        title: l10n.serviceSettings,
        icon: Icons.tune_rounded,
        color: AppColors.serviceSettings,
        isAvailable: true,
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.servicesTitle,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.offlineNotice,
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '٢٠ خدمة',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.emeraldLight
                          : AppColors.emerald,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 13,
                crossAxisSpacing: 8,
                childAspectRatio: 0.84,
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return _ServiceTile(
                  item: item,
                  isDark: isDark,
                  onTap: () => onServiceTap(item),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  final IslamicServiceItem item;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IslamicServiceBadge(
                serviceId: item.id,
                color: item.color,
                isDark: isDark,
                size: 52,
              ),
              if (item.isNew)
                PositionedDirectional(
                  top: -4,
                  end: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                    child: const Text(
                      'جديد',
                      style: TextStyle(
                        fontSize: 8.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.4,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
