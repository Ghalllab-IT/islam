import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/l10n/app_localizations.dart';

/// موسوعة «حصن المسلم» الكاملة (132 باباً مصنّفة موضوعياً كما في الصورتين 5 و 6)
class HisnMuslimScreen extends ConsumerStatefulWidget {
  const HisnMuslimScreen({super.key});

  @override
  ConsumerState<HisnMuslimScreen> createState() => _HisnMuslimScreenState();
}

class _HisnMuslimScreenState extends ConsumerState<HisnMuslimScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openGroupSheet(HisnThemeGroup group, bool useArabicDigits) {
    if (group.chapters.length == 1) {
      context.push('/adhkar/read/${group.chapters.first.id}');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.68,
          maxChildSize: 0.92,
          builder: (ctx, controller) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    Icon(_iconForKey(group.iconKey), color: primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        group.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${ArabicFormatters.formatInt(group.chapters.length, useArabicDigits: useArabicDigits)} باب',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: group.chapters.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final ch = group.chapters[idx];
                    return ListTile(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        context.push('/adhkar/read/${ch.id}');
                      },
                      title: Text(
                        ch.title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${ArabicFormatters.formatInt(ch.items.length, useArabicDigits: useArabicDigits)} ذكر',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static IconData _iconForKey(String key) {
    return switch (key) {
      'bedtime' => Icons.bedtime_rounded,
      'wb_sunny' => Icons.wb_sunny_rounded,
      'home' => Icons.home_rounded,
      'mosque' => Icons.mosque_rounded,
      'notifications' => Icons.notifications_active_rounded,
      'restaurant' => Icons.restaurant_rounded,
      'luggage' => Icons.luggage_rounded,
      'healing' => Icons.healing_rounded,
      'shield' => Icons.shield_rounded,
      'cloud' => Icons.cloud_rounded,
      'explore' => Icons.explore_rounded,
      'auto_awesome' => Icons.auto_awesome_rounded,
      _ => Icons.people_alt_rounded,
    };
  }

  static Color _colorForIndex(int index) {
    const palette = [
      Color(0xFF0D7C66),
      Color(0xFFD98B2B),
      Color(0xFF1B5E8A),
      Color(0xFF5A7D36),
      Color(0xFF6B3FA0),
      Color(0xFFC46A2B),
      Color(0xFF2E6F7E),
      Color(0xFFB44C4C),
      Color(0xFF23395B),
      Color(0xFF0E7C94),
      Color(0xFF8C6239),
      Color(0xFF2B6F5C),
      Color(0xFF475B6B),
    ];
    return palette[index % palette.length];
  }

  static String _formatChaptersCount(
    int count, {
    required bool useArabicDigits,
  }) {
    if (count == 1) return 'باب واحد';
    if (count == 2) return 'بابان';
    final numStr = ArabicFormatters.formatInt(
      count,
      useArabicDigits: useArabicDigits,
    );
    if (count >= 3 && count <= 10) return '$numStr أبواب';
    return '$numStr باباً';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final bundleAsync = ref.watch(adhkarBundleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adhkarHisn)),
      body: bundleAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, _) => Center(child: Text('تعذّر التحميل: $err')),
        data: (bundle) {
          final normQ =
              CitiesRepository.normalizeArabic(_query.trim().toLowerCase());
          final isSearching = normQ.length >= 2;
          final matchingChapters = isSearching
              ? bundle.allHisnChapters
                  .where(
                    (c) => CitiesRepository.normalizeArabic(
                      c.title.toLowerCase(),
                    ).contains(normQ),
                  )
                  .toList(growable: false)
              : const <DhikrCategory>[];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              // هيدر حصن المسلم الأنيق
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF0A4D40), Color(0xFF0D6E5B), Color(0xFF13314A)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.shield_rounded,
                      color: AppColors.goldDark,
                      size: 34,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'أذكار من صحيح السنة النبوية',
                      style: TextStyle(
                        color: AppColors.goldDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '﴿ يَا أَيُّهَا الَّذِينَ آمَنُوا اذْكُرُوا اللَّهَ ذِكْرًا كَثِيرًا ۝ وَسَبِّحُوهُ بُكْرَةً وَأَصِيلًا ﴾',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'AmiriQuran',
                        color: Colors.white,
                        fontSize: 17,
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${ArabicFormatters.formatInt(bundle.allHisnChapters.length, useArabicDigits: useArabicDigits)} باباً مصنّفاً — 100% بدون إنترنت',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // بحث فوري في أبواب حصن المسلم
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث في أبواب حصن المسلم (مثلاً: السفر، المطر، الهم)...',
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
              const SizedBox(height: 14),

              if (isSearching)
                matchingChapters.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(child: Text('لا توجد أبواب مطابقة لبحثك')),
                      )
                    : Column(
                        children: [
                          for (final ch in matchingChapters)
                            Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                onTap: () =>
                                    context.push('/adhkar/read/${ch.id}'),
                                title: Text(
                                  ch.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded),
                              ),
                            ),
                        ],
                      )
              else
                // شبكة بطاقات المجموعات من عمودين (مستوحاة من الصورتين 5 و 6)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: bundle.hisnGroups.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.72,
                  ),
                  itemBuilder: (context, index) {
                    final group = bundle.hisnGroups[index];
                    final color = _colorForIndex(index);
                    final iconColor = isDark
                        ? Color.lerp(color, Colors.white, 0.35)!
                        : color;
                    return Card(
                      child: InkWell(
                        onTap: () => _openGroupSheet(group, useArabicDigits),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: color.withValues(
                                    alpha: isDark ? 0.22 : 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  _iconForKey(group.iconKey),
                                  color: iconColor,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      group.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _formatChaptersCount(
                                        group.chapters.length,
                                        useArabicDigits: useArabicDigits,
                                      ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: iconColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
