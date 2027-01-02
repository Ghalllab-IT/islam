import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/khatmah/presentation/khatmah_provider.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/data/madinah_mushaf_service.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/madinah_mushaf_provider.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';
import 'package:islam/features/quran/presentation/widgets/madinah_download_manager_sheet.dart';
import 'package:islam/features/quran/presentation/widgets/tafsir_manager_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة فهرس المصحف الشريف: متابعة القراءة + الختمة + البحث الفوري + السور (114) + الأجزاء (30) + العلامات
class QuranHomeScreen extends ConsumerStatefulWidget {
  const QuranHomeScreen({super.key});

  @override
  ConsumerState<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends ConsumerState<QuranHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openReader({
    required int page,
    int? surah,
    int? ayah,
    int? wirdEndPage,
  }) {
    final params = <String, String>{
      'page': page.toString(),
      if (surah != null) 'surah': surah.toString(),
      if (ayah != null) 'ayah': ayah.toString(),
      if (wirdEndPage != null) 'wirdEnd': wirdEndPage.toString(),
    };
    context.push(Uri(path: '/quran/read', queryParameters: params).toString());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final datasetAsync = ref.watch(quranDatasetProvider);
    final lastRead = ref.watch(lastReadProvider);
    final bookmarks = ref.watch(bookmarksProvider);
    final khatmah = ref.watch(khatmahProvider);
    final madinahState = ref.watch(madinahMushafProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.quranTitle),
        actions: [
          IconButton(
            tooltip: 'تحميل مصحف المدينة (1405هـ)',
            onPressed: () => showMadinahDownloadManagerSheet(context),
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
          IconButton(
            tooltip: 'التسميع الصوتي للتحفيظ',
            onPressed: () => context.push('/hifz-recitation'),
            icon: const Icon(Icons.mic_rounded),
          ),
          IconButton(
            tooltip: 'كتاب التجويد الشامل',
            onPressed: () => context.push('/tajweed-book'),
            icon: const Icon(Icons.palette_outlined),
          ),
          IconButton(
            tooltip: 'إدارة التفاسير (9)',
            onPressed: () => showTafsirManagerSheet(context),
            icon: const Icon(Icons.library_books_outlined),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: TextButton.icon(
              onPressed: () => context.push('/khatmah'),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: Text(l10n.serviceKhatmah),
            ),
          ),
        ],
      ),
      body: datasetAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, _) => Center(child: Text('تعذّر تحميل المصحف: $err')),
        data: (dataset) {
          final isSearching = _query.trim().length >= 2;
          final isCompactHeight = MediaQuery.sizeOf(context).height < 520;
          return Column(
            children: [
              // بطاقة متابعة القراءة السريعة + وصول سريع للختمة
              Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, isCompactHeight ? 6 : 8),
                child: _ContinueReadingBanner(
                  lastRead: lastRead,
                  khatmahProgressPercent: khatmah?.progressPercent,
                  useArabicDigits: useArabicDigits,
                  onContinueTap: () {
                    if (lastRead != null) {
                      _openReader(
                        page: lastRead.page,
                        surah: lastRead.surahNumber,
                        ayah: lastRead.ayahNumber,
                      );
                    } else {
                      _openReader(page: 1, surah: 1);
                    }
                  },
                  onKhatmahTap: () => context.push('/khatmah'),
                ),
              ),

              // بطاقة تحميل مصحف المدينة النبوية كاملاً (604 صفحات) — تُخفى في الوضع الأفقي الضيق وتبقى أيقونتها في الشريط العلوي
              if (!isCompactHeight)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _MadinahOfflineQuickCard(
                    state: madinahState,
                    useArabicDigits: useArabicDigits,
                    onOpenManager: () => showMadinahDownloadManagerSheet(context),
                    onQuickAction: () {
                      final n = ref.read(madinahMushafProvider.notifier);
                      if (madinahState.isBulkDownloading) {
                        n.pauseFullDownload();
                      } else {
                        n.startOrResumeFullDownload();
                      }
                    },
                  ),
                ),

              // حقل البحث الفوري في السور والآيات
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: l10n.quranSearchHint,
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
                    fillColor:
                        isDark ? AppColors.darkCard : AppColors.lightCard,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                  ),
                ),
              ),

              if (isSearching)
                Expanded(
                  child: _QuranSearchResults(
                    dataset: dataset,
                    query: _query,
                    useArabicDigits: useArabicDigits,
                    onOpenAyah: (surah, ayah) => _openReader(
                      page: ayah.page,
                      surah: surah.number,
                      ayah: ayah.ayahNumber,
                    ),
                  ),
                )
              else ...[
                // شريط تبويبات السور / الأجزاء / العلامات
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : AppColors.lightCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.24 : 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelColor: primary,
                      unselectedLabelColor: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                      labelStyle: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      tabs: [
                        Tab(text: l10n.quranTabSurahs),
                        Tab(text: l10n.quranTabJuz),
                        Tab(
                          text: bookmarks.isEmpty
                              ? l10n.quranTabBookmarks
                              : '${l10n.quranTabBookmarks} (${ArabicFormatters.formatInt(bookmarks.length, useArabicDigits: useArabicDigits)})',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // 1. فهرس السور الـ 114
                      ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: dataset.surahs.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final surah = dataset.surahs[index];
                          final numStr = ArabicFormatters.formatInt(
                            surah.number,
                            useArabicDigits: useArabicDigits,
                          );
                          final ayahsStr = l10n.surahCountAyahs(
                            ArabicFormatters.formatInt(
                              surah.ayahCount,
                              useArabicDigits: useArabicDigits,
                            ),
                          );
                          final pageStr = l10n.pageNumber(
                            ArabicFormatters.formatInt(
                              surah.firstPage,
                              useArabicDigits: useArabicDigits,
                            ),
                          );
                          return ListTile(
                            onTap: () => _openReader(
                              page: surah.firstPage,
                              surah: surah.number,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            leading: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.gold.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                numStr,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                            title: Text(
                              surah.nameAr,
                              style: const TextStyle(
                                fontFamily: 'KfgqpcHafs',
                                fontSize: 18.5,
                                height: 1.55,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '${surah.isMeccan ? l10n.revelationMeccan : l10n.revelationMedinan} • $ayahsStr',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary,
                                ),
                              ),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.navySurfaceElevated
                                    : AppColors.lightBackground,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                pageStr,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: primary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      // 2. فهرس الأجزاء الـ 30
                      ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: dataset.juzList.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final juz = dataset.juzList[index];
                          final jStr = ArabicFormatters.formatInt(
                            juz.juzNumber,
                            useArabicDigits: useArabicDigits,
                          );
                          final pageStr = l10n.pageNumber(
                            ArabicFormatters.formatInt(
                              juz.startPage,
                              useArabicDigits: useArabicDigits,
                            ),
                          );
                          return ListTile(
                            onTap: () => _openReader(
                              page: juz.startPage,
                              surah: juz.startSurah,
                              ayah: juz.startAyah,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.gold.withValues(alpha: 0.16),
                              child: Text(
                                jStr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                            title: Text(
                              '${l10n.juzNumber(jStr)} — ${juz.uiSurahNameAr}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              juz.snippet,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'KfgqpcHafs',
                                fontSize: 14,
                              ),
                            ),
                            trailing: Text(
                              pageStr,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          );
                        },
                      ),

                      // 3. العلامات المرجعية المحفوظة
                      bookmarks.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.bookmark_border_rounded,
                                      size: 48,
                                      color: primary.withValues(alpha: 0.45),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      l10n.noBookmarksYet,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.6,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.lightTextSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: bookmarks.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final bm = bookmarks[index];
                                final ayahStr = ArabicFormatters.formatInt(
                                  bm.ayahNumber,
                                  useArabicDigits: useArabicDigits,
                                );
                                final pageStr = l10n.pageNumber(
                                  ArabicFormatters.formatInt(
                                    bm.page,
                                    useArabicDigits: useArabicDigits,
                                  ),
                                );
                                return ListTile(
                                  onTap: () => _openReader(
                                    page: bm.page,
                                    surah: bm.surahNumber,
                                    ayah: bm.ayahNumber,
                                  ),
                                  leading: const Icon(
                                    Icons.bookmark_rounded,
                                    color: AppColors.gold,
                                  ),
                                  title: Text(
                                    '${bm.uiSurahNameAr} • ${l10n.ayahNumberLabel(ayahStr)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        bm.snippet,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'KfgqpcHafs',
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        pageStr,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: isDark
                                              ? AppColors.darkTextSecondary
                                              : AppColors.lightTextSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  isThreeLine: true,
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 20,
                                    ),
                                    onPressed: () => ref
                                        .read(bookmarksProvider.notifier)
                                        .removeByKey(bm.key),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ContinueReadingBanner extends StatelessWidget {
  const _ContinueReadingBanner({
    required this.lastRead,
    required this.khatmahProgressPercent,
    required this.useArabicDigits,
    required this.onContinueTap,
    required this.onKhatmahTap,
  });

  final LastReadPosition? lastRead;
  final int? khatmahProgressPercent;
  final bool useArabicDigits;
  final VoidCallback onContinueTap;
  final VoidCallback onKhatmahTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = lastRead != null
        ? '${lastRead!.uiSurahNameAr} • ${l10n.pageNumber(ArabicFormatters.formatInt(lastRead!.page, useArabicDigits: useArabicDigits))}'
        : 'سورة الفاتحة • ${l10n.pageNumber(ArabicFormatters.formatInt(1, useArabicDigits: useArabicDigits))}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF0A4D40), Color(0xFF0D6E5B), Color(0xFF13314A)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onContinueTap,
              borderRadius: BorderRadius.circular(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.menu_book_rounded,
                        color: AppColors.goldDark,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          lastRead != null
                              ? l10n.continueReading
                              : l10n.startReadingQuran,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.goldDark,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: onKhatmahTap,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(
              khatmahProgressPercent != null
                  ? 'الختمة ${ArabicFormatters.formatInt(khatmahProgressPercent!, useArabicDigits: useArabicDigits)}%'
                  : l10n.serviceKhatmah,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuranSearchResults extends ConsumerWidget {
  const _QuranSearchResults({
    required this.dataset,
    required this.query,
    required this.useArabicDigits,
    required this.onOpenAyah,
  });

  final QuranDataset dataset;
  final String query;
  final bool useArabicDigits;
  final void Function(QuranSurah surah, QuranAyah ayah) onOpenAyah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final repo = ref.watch(quranRepositoryProvider);

    final normQ = CitiesRepository.normalizeArabic(query.trim().toLowerCase());
    final matchingSurahs = dataset.surahs.where((s) {
      return CitiesRepository.normalizeArabic(s.nameAr.toLowerCase())
              .contains(normQ) ||
          s.nameEn.toLowerCase().contains(normQ);
    }).toList(growable: false);

    final ayahHits = repo.search(dataset, query, maxResults: 60);

    if (matchingSurahs.isEmpty && ayahHits.isEmpty) {
      return Center(child: Text(l10n.noSearchResults));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (matchingSurahs.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'السور المطابقة (${matchingSurahs.length})',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          for (final surah in matchingSurahs)
            ListTile(
              onTap: () => onOpenAyah(surah, surah.ayahs.first),
              leading: Icon(Icons.menu_book_rounded, color: primary),
              title: Text(
                surah.nameAr,
                style: const TextStyle(fontFamily: 'KfgqpcHafs', fontSize: 18),
              ),
              trailing: Text(
                l10n.pageNumber(
                  ArabicFormatters.formatInt(
                    surah.firstPage,
                    useArabicDigits: useArabicDigits,
                  ),
                ),
                style: TextStyle(color: primary, fontWeight: FontWeight.w700),
              ),
            ),
          const Divider(),
        ],
        if (ayahHits.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'الآيات المطابقة (${ayahHits.length})',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          for (final hit in ayahHits)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => onOpenAyah(hit.surah, hit.ayah),
                title: Text(
                  hit.ayah.uthmaniText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'KfgqpcHafs',
                    fontSize: 17,
                    height: 1.7,
                  ),
                ),
                subtitle: Text(
                  '${hit.surah.uiNameAr} • ${l10n.ayahNumberLabel(ArabicFormatters.formatInt(hit.ayah.ayahNumber, useArabicDigits: useArabicDigits))} • ${l10n.pageNumber(ArabicFormatters.formatInt(hit.ayah.page, useArabicDigits: useArabicDigits))}',
                  style: TextStyle(fontSize: 11.5, color: primary),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _MadinahOfflineQuickCard extends StatelessWidget {
  const _MadinahOfflineQuickCard({
    required this.state,
    required this.useArabicDigits,
    required this.onOpenManager,
    required this.onQuickAction,
  });

  final MadinahMushafState state;
  final bool useArabicDigits;
  final VoidCallback onOpenManager;
  final VoidCallback onQuickAction;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final downloadedStr = ArabicFormatters.formatInt(
      state.downloadedCount,
      useArabicDigits: useArabicDigits,
    );
    final totalStr = ArabicFormatters.formatInt(
      MadinahMushafService.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final pctStr = ArabicFormatters.formatInt(
      (state.progress * 100).round(),
      useArabicDigits: useArabicDigits,
    );

    return Material(
      color: primary.withValues(alpha: isDark ? 0.13 : 0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onOpenManager,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withValues(alpha: 0.22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      state.isComplete
                          ? Icons.offline_pin_rounded
                          : (state.isBulkDownloading
                              ? Icons.downloading_rounded
                              : Icons.download_for_offline_rounded),
                      color: primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.isComplete
                              ? 'مصحف المدينة محفوظ بالكامل'
                              : 'تحميل مصحف المدينة كاملاً (604 صفحات)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          state.isComplete
                              ? 'جاهز بدون إنترنت • ${state.diskSizeLabel} • اضغط للإدارة'
                              : state.isBulkDownloading
                                  ? 'جاري التحميل: $downloadedStr / $totalStr ($pctStr%)'
                                  : 'محفوظ $downloadedStr / $totalStr صفحة • الحجم الكامل ~35.6 م.ب',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.2, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (!state.isComplete)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: onQuickAction,
                      child: Text(
                        state.isBulkDownloading
                            ? 'إيقاف'
                            : (state.downloadedCount > 0 ? 'استئناف' : 'تحميل الكل'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Icon(Icons.chevron_right_rounded, color: primary, size: 20),
                ],
              ),
              if (state.isBulkDownloading) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: state.progress.clamp(0.01, 1.0),
                    minHeight: 5,
                    backgroundColor: primary.withValues(alpha: 0.14),
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
