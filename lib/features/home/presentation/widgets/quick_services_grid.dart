import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/l10n/app_localizations.dart';

class IslamicServiceItem {
  const IslamicServiceItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.isAvailable,
    this.upcomingPhaseLabel,
  });

  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final bool isAvailable;
  final String? upcomingPhaseLabel;
}

/// شبكة الخدمات الإسلامية السريعة في الشاشة الرئيسية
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
        id: 'tafsirs',
        title: 'التفاسير',
        icon: Icons.library_books_rounded,
        color: Color(0xFF0E7C66),
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'library',
        title: 'المكتبة',
        icon: Icons.menu_book_outlined,
        color: Color(0xFF6B4E9B),
        isAvailable: true,
      ),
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
        color: Color(0xFF2B6CB0),
        isAvailable: true,
      ),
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
      IslamicServiceItem(
        id: 'traveler',
        title: l10n.serviceTraveler,
        icon: Icons.luggage_rounded,
        color: AppColors.serviceTraveler,
        isAvailable: true,
      ),
      const IslamicServiceItem(
        id: 'search',
        title: 'بحث سريع',
        icon: Icons.search_rounded,
        color: Color(0xFFB7791F),
        isAvailable: true,
      ),
      IslamicServiceItem(
        id: 'adhan',
        title: l10n.serviceNotifications,
        icon: Icons.notifications_active_rounded,
        color: AppColors.serviceAdhan,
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
            Text(
              l10n.servicesTitle,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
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
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 14,
                crossAxisSpacing: 8,
                childAspectRatio: 0.86,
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
    final bgColor = item.color.withValues(alpha: isDark ? 0.22 : 0.12);
    final iconColor = isDark
        ? Color.lerp(item.color, Colors.white, 0.35)!
        : item.color;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: item.color.withValues(alpha: isDark ? 0.35 : 0.20),
                  ),
                ),
                child: Icon(item.icon, color: iconColor, size: 24),
              ),
              if (!item.isAvailable)
                PositionedDirectional(
                  top: -3,
                  end: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.navySurfaceElevated
                          : const Color(0xFFEEF2F1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: Text(
                      AppLocalizations.of(context).comingSoon,
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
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
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
