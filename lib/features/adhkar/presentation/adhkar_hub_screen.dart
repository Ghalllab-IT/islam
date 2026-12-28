import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/adhkar/presentation/widgets/adhkar_reminders_sheet.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// الشاشة الرئيسية لتبويب الأذكار (مستوحاة من الصورة 1 بهوية «إسلام» الهادئة بدون إعلانات)
class AdhkarHubScreen extends ConsumerStatefulWidget {
  const AdhkarHubScreen({super.key});

  @override
  ConsumerState<AdhkarHubScreen> createState() => _AdhkarHubScreenState();
}

class _AdhkarHubScreenState extends ConsumerState<AdhkarHubScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCategory(String categoryId) {
    context.push('/adhkar/read/$categoryId');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final settings = ref.watch(settingsProvider);
    final bundleAsync = ref.watch(adhkarBundleProvider);
    final progress = ref.watch(dailyAdhkarProgressProvider);
    final prefs = ref.watch(adhkarPrefsProvider);
    final hijriService = ref.watch(hijriDateServiceProvider);
    final todayHijri = hijriService.fromGregorian(
      DateTime.now(),
      hijriOffsetDays: settings.hijriOffset,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.adhkarTitle),
        actions: [
          IconButton(
            tooltip: l10n.adhkarRemindersTitle,
            onPressed: () => showAdhkarRemindersSheet(context),
            icon: const Icon(Icons.notifications_active_outlined),
          ),
        ],
      ),
      body: bundleAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, _) => Center(child: Text('تعذّر تحميل الأذكار: $err')),
        data: (bundle) {
          final isSearching = _query.trim().length >= 2;
          final completedToday = progress.completedCount;
          final goal = prefs.dailyGoalCategories;
          final goalRatio = (completedToday / goal).clamp(0.0, 1.0);

          final gridTiles = [
            _HubTileData(
              id: 'morning',
              title: l10n.adhkarMorning,
              icon: Icons.wb_sunny_rounded,
              color: const Color(0xFFD98B2B),
              doneToday: progress.completedCategoryIds.contains('morning'),
              onTap: () => _openCategory('morning'),
            ),
            _HubTileData(
              id: 'evening',
              title: l10n.adhkarEvening,
              icon: Icons.nights_stay_rounded,
              color: const Color(0xFF284B7A),
              doneToday: progress.completedCategoryIds.contains('evening'),
              onTap: () => _openCategory('evening'),
            ),
            _HubTileData(
              id: 'sleep',
              title: l10n.adhkarSleep,
              icon: Icons.bedtime_rounded,
              color: const Color(0xFF4A4E8A),
              doneToday: progress.completedCategoryIds.contains('sleep'),
              onTap: () => _openCategory('sleep'),
            ),
            _HubTileData(
              id: 'wakeup',
              title: l10n.adhkarWakeup,
              icon: Icons.wb_twilight_rounded,
              color: const Color(0xFFC46A2B),
              doneToday: progress.completedCategoryIds.contains('wakeup'),
              onTap: () => _openCategory('wakeup'),
            ),
            _HubTileData(
              id: 'after_prayer',
              title: l10n.adhkarAfterPrayer,
              icon: Icons.mosque_rounded,
              color: AppColors.emerald,
              doneToday: progress.completedCategoryIds.contains('after_prayer'),
              onTap: () => _openCategory('after_prayer'),
            ),
            _HubTileData(
              id: 'kunooz',
              title: l10n.adhkarKunooz,
              icon: Icons.diamond_rounded,
              color: const Color(0xFF0E7C94),
              doneToday: false,
              onTap: () => context.push('/adhkar/kunooz'),
            ),
            _HubTileData(
              id: 'tasbih',
              title: l10n.serviceTasbih,
              icon: Icons.grain_rounded,
              color: const Color(0xFF23395B),
              doneToday: false,
              onTap: () => context.push('/tasbih'),
            ),
            _HubTileData(
              id: 'hisn',
              title: l10n.adhkarHisn,
              icon: Icons.shield_rounded,
              color: const Color(0xFF1F7A54),
              doneToday: false,
              onTap: () => context.push('/adhkar/hisn'),
            ),
            _HubTileData(
              id: 'duas',
              title: l10n.serviceDuas,
              icon: Icons.volunteer_activism_rounded,
              color: const Color(0xFF8C6239),
              doneToday: false,
              onTap: () => context.push('/adhkar/duas'),
            ),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              // شريط البحث الفوري في الأذكار وحصن المسلم
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: l10n.adhkarSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear_rounded, size: 20),
                        )
                      : null,
                  filled: true,
                  fillColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color:
                          isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color:
                          isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (isSearching)
                _AdhkarSearchList(
                  bundle: bundle,
                  query: _query,
                  onTapCategory: _openCategory,
                )
              else ...[
                // بطاقة ورد الأذكار اليومي (مستوحاة من الصورة 1 بلمسة إسلامية هادئة)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFF0E2942),
                        Color(0xFF133D52),
                        Color(0xFF0D6E5B),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navy.withValues(alpha: 0.2),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.track_changes_rounded,
                              color: AppColors.goldDark,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.adhkarWirdTitle,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  todayHijri.formatAr(
                                    useArabicDigits: settings.useArabicDigits,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => showAdhkarRemindersSheet(context),
                            style: TextButton.styleFrom(
                              backgroundColor:
                                  AppColors.gold.withValues(alpha: 0.22),
                              foregroundColor: AppColors.goldDark,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              l10n.adhkarSetGoal,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: goalRatio,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.goldDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'أنجزت اليوم ${ArabicFormatters.formatInt(completedToday, useArabicDigits: settings.useArabicDigits)} من ${ArabicFormatters.formatInt(goal, useArabicDigits: settings.useArabicDigits)} أقسام',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 0,
                            child: Text(
                              '${ArabicFormatters.formatInt(progress.tapsToday, useArabicDigits: settings.useArabicDigits)} ذكر اليوم',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.goldDark.withValues(alpha: 0.95),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // شبكة فئات الأذكار والسبحة وحصن المسلم والكنوز والأدعية (3 أعمدة)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: gridTiles.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.92,
                  ),
                  itemBuilder: (context, index) {
                    final tile = gridTiles[index];
                    return _AdhkarHubCard(tile: tile, isDark: isDark);
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HubTileData {
  const _HubTileData({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.doneToday,
    required this.onTap,
  });

  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final bool doneToday;
  final VoidCallback onTap;
}

class _AdhkarHubCard extends StatelessWidget {
  const _AdhkarHubCard({required this.tile, required this.isDark});

  final _HubTileData tile;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final tint = tile.color.withValues(alpha: isDark ? 0.22 : 0.11);
    final iconColor =
        isDark ? Color.lerp(tile.color, Colors.white, 0.35)! : tile.color;

    return Card(
      child: InkWell(
        onTap: tile.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: tile.color.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(tile.icon, color: iconColor, size: 26),
                  ),
                  if (tile.doneToday)
                    const PositionedDirectional(
                      top: -5,
                      end: -5,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: AppColors.emerald,
                        child: Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tile.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdhkarSearchList extends ConsumerWidget {
  const _AdhkarSearchList({
    required this.bundle,
    required this.query,
    required this.onTapCategory,
  });

  final AdhkarBundle bundle;
  final String query;
  final ValueChanged<String> onTapCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(adhkarRepositoryProvider);
    final hits = repo.search(bundle, query);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    if (hits.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('لم يتم العثور على أذكار مطابقة لبحثك')),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'نتائج البحث (${hits.length})',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: primary,
            ),
          ),
        ),
        for (final hit in hits)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => onTapCategory(hit.category.id),
              title: Text(
                hit.item.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  hit.category.title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          ),
      ],
    );
  }
}
