import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة «كنوز من الذكر» (10 أبواب تحفيزية من صحيح السنة كما في الصورة 4)
class KunoozScreen extends ConsumerWidget {
  const KunoozScreen({super.key});

  static IconData _iconFor(String key) {
    return switch (key) {
      'nights_stay' => Icons.nights_stay_rounded,
      'favorite' => Icons.favorite_rounded,
      'shield' => Icons.verified_user_rounded,
      'spa' => Icons.spa_rounded,
      'balance' => Icons.balance_rounded,
      'park' => Icons.park_rounded,
      'door_sliding' => Icons.meeting_room_rounded,
      'workspace_premium' => Icons.workspace_premium_rounded,
      'star' => Icons.star_rounded,
      'trending_up' => Icons.trending_up_rounded,
      _ => Icons.diamond_rounded,
    };
  }

  static Color _colorFor(int index) {
    const colors = [
      Color(0xFFD49B2A),
      Color(0xFFC85A5A),
      Color(0xFF0D7C66),
      Color(0xFF4D8B4E),
      Color(0xFF1B5E8A),
      Color(0xFF2B7A5E),
      Color(0xFF8C6239),
      Color(0xFFC28B2C),
      Color(0xFF6B3FA0),
      Color(0xFF0E7C94),
    ];
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final bundleAsync = ref.watch(adhkarBundleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adhkarKunooz)),
      body: bundleAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, _) => Center(child: Text('تعذّر التحميل: $err')),
        data: (bundle) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              // هيدر كنوز من الذكر
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0xFF0D2744),
                      Color(0xFF133B5C),
                      Color(0xFF0D6E5B),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.goldDark, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.diamond_rounded,
                        color: AppColors.goldDark,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'كنوز عظيمة من صحيح السنة',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أذكار يسيرة بأجور عظيمة موثّقة من الصحيحين وغيرهما',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // قائمة الكنوز العشرة
              for (int i = 0; i < bundle.kunooz.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _KunoozTile(
                    title: bundle.kunooz[i].title,
                    subtitle: bundle.kunooz[i].subtitle,
                    icon: _iconFor(bundle.kunooz[i].iconKey),
                    color: _colorFor(i),
                    isDark: isDark,
                    onTap: () =>
                        context.push('/adhkar/read/${bundle.kunooz[i].id}'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _KunoozTile extends StatelessWidget {
  const _KunoozTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        isDark ? Color.lerp(color, Colors.white, 0.32)! : color;
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.22 : 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: effectiveColor, size: 24),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        subtitle: subtitle.isNotEmpty
            ? Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              )
            : null,
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
