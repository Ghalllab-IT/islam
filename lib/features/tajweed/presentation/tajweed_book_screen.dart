import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/tajweed/data/tajweed_book_data.dart';
import 'package:islam/features/tajweed/domain/tajweed_book_models.dart';

/// شاشة «كتاب التجويد الشامل المصوّر» — ٨ أبواب مفصّلة مع جداول مقارنة وأمثلة قرآنية ملوّنة
class TajweedBookScreen extends ConsumerStatefulWidget {
  const TajweedBookScreen({
    super.key,
    this.initialChapterId,
  });

  final String? initialChapterId;

  @override
  ConsumerState<TajweedBookScreen> createState() => _TajweedBookScreenState();
}

class _TajweedBookScreenState extends ConsumerState<TajweedBookScreen> {
  late String _selectedChapterId;
  String _query = '';
  bool _showSearch = false;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialChapterId;
    final hasMatch = initial != null &&
        TajweedBookData.chapters.any((c) => c.id == initial);
    _selectedChapterId =
        hasMatch ? initial : TajweedBookData.chapters.first.id;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final normQ =
        CitiesRepository.normalizeArabic(_query.trim().toLowerCase());
    final isSearching = normQ.length >= 2;

    final activeChapter = TajweedBookData.chapters.firstWhere(
      (c) => c.id == _selectedChapterId,
      orElse: () => TajweedBookData.chapters.first,
    );

    final searchHits = <({TajweedChapter chapter, TajweedLesson lesson})>[];
    if (isSearching) {
      for (final ch in TajweedBookData.chapters) {
        for (final ls in ch.lessons) {
          final hay = CitiesRepository.normalizeArabic(
            '${ch.title} ${ls.searchableText}'.toLowerCase(),
          );
          if (hay.contains(normQ)) {
            searchHits.add((chapter: ch, lesson: ls));
          }
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('كتاب التجويد الشامل'),
        actions: [
          IconButton(
            tooltip: 'بحث في أحكام التجويد',
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) {
                  _query = '';
                  _searchCtrl.clear();
                }
              });
            },
            icon: Icon(
              _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
        children: [
          if (_showSearch) ...[
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث عن حكم (مثل: القلقلة، الإخفاء، المد اللازم، الراء)...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // بطاقة دليل ألوان مصحف التجويد التفاعلي
          if (!isSearching) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.07),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: primary.withValues(alpha: 0.22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.palette_outlined, size: 18, color: primary),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'مفتاح ألوان مصحف التجويد (اضغط على أي لون للانتقال لبابه)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final cat in TajweedColorCategory.values)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: cat.colorFor(isDark: isDark),
                              shape: BoxShape.circle,
                            ),
                          ),
                          label: Text(
                            cat.shortLabel,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () =>
                              setState(() => _selectedChapterId = cat.chapterId),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // شريط الأبواب الثمانية للتنقل الفوري
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: TajweedBookData.chapters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final ch = TajweedBookData.chapters[idx];
                  final selected = ch.id == _selectedChapterId;
                  final n = ArabicFormatters.formatInt(
                    ch.number,
                    useArabicDigits: useArabicDigits,
                  );
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedChapterId = ch.id),
                    label: Text(
                      '$n. ${ch.title}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // ترويسة الباب النشط
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF0A4D40), Color(0xFF13314A)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.goldDark.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      activeChapter.icon,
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
                          activeChapter.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          activeChapter.subtitle,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // دروس الباب النشط
            for (final lesson in activeChapter.lessons)
              _TajweedLessonCard(
                lesson: lesson,
                isDark: isDark,
                primary: primary,
                secondaryText: secondaryText,
              ),

            // أزرار الانتقال بين الأبواب في الأسفل
            const SizedBox(height: 8),
            Row(
              children: [
                if (activeChapter.number > 1)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _selectedChapterId =
                            TajweedBookData.chapters[activeChapter.number - 2]
                                .id;
                      }),
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('الباب السابق'),
                    ),
                  ),
                if (activeChapter.number > 1 &&
                    activeChapter.number < TajweedBookData.chapters.length)
                  const SizedBox(width: 10),
                if (activeChapter.number < TajweedBookData.chapters.length)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => setState(() {
                        _selectedChapterId =
                            TajweedBookData.chapters[activeChapter.number].id;
                      }),
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('الباب التالي'),
                    ),
                  ),
              ],
            ),
          ] else ...[
            if (searchHits.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'لا توجد نتائج لـ «$_query» في كتاب التجويد.',
                    style: TextStyle(color: secondaryText),
                  ),
                ),
              )
            else
              for (final hit in searchHits)
                _TajweedLessonCard(
                  lesson: hit.lesson,
                  chapterBadge: hit.chapter.title,
                  isDark: isDark,
                  primary: primary,
                  secondaryText: secondaryText,
                ),
          ],
        ],
      ),
    );
  }
}

class _TajweedLessonCard extends StatelessWidget {
  const _TajweedLessonCard({
    required this.lesson,
    required this.isDark,
    required this.primary,
    required this.secondaryText,
    this.chapterBadge,
  });

  final TajweedLesson lesson;
  final bool isDark;
  final Color primary;
  final Color secondaryText;
  final String? chapterBadge;

  @override
  Widget build(BuildContext context) {
    final badgeColor = lesson.colorCategory?.colorFor(isDark: isDark) ?? primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: badgeColor.withValues(alpha: 0.25),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (chapterBadge != null) ...[
              Text(
                chapterBadge!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 3),
            ],
            Row(
              children: [
                if (lesson.colorCategory != null) ...[
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    lesson.title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              lesson.summary,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.55,
              ),
            ),

            if (lesson.keyLetters.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حروفه: ',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        lesson.keyLetters,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),
            for (final p in lesson.paragraphs) ...[
              Text(
                p,
                style: TextStyle(
                  fontFamilyFallback: const ['KfgqpcHafs', 'AmiriQuran'],
                  fontSize: 13.5,
                  height: 1.75,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
            ],

            // الأمثلة القرآنية الملوّنة بخط مجمع الملك فهد
            if (lesson.examples.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'أمثلة قرآنية تطبيقية:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              for (final ex in lesson.examples)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0A1016)
                        : const Color(0xFFFBF6EA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (ex.colorCategory?.colorFor(isDark: isDark) ??
                              AppColors.gold)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RichText(
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        text: TextSpan(
                          style: TextStyle(
                            fontFamily: 'KfgqpcHafs',
                            fontSize: 23,
                            height: 1.75,
                            color: isDark
                                ? const Color(0xFFF3EFE6)
                                : const Color(0xFF201A12),
                          ),
                          children: [
                            TextSpan(text: ex.before),
                            TextSpan(
                              text: ex.highlighted,
                              style: TextStyle(
                                color: ex.colorCategory
                                        ?.colorFor(isDark: isDark) ??
                                    badgeColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: ex.after),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${ex.note} (${ex.surahRef})',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamilyFallback: const ['KfgqpcHafs', 'AmiriQuran'],
                          fontSize: 11.5,
                          color: secondaryText,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
            ],

            // الجداول التوضيحية المقارنة
            for (final table in lesson.tables) ...[
              const SizedBox(height: 8),
              Text(
                table.title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Table(
                  border: TableBorder.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                    width: 0.8,
                  ),
                  columnWidths: table.headers.length == 3
                      ? const {
                          0: FlexColumnWidth(1.2),
                          1: FlexColumnWidth(1.7),
                          2: FlexColumnWidth(1.4),
                        }
                      : const {
                          0: FlexColumnWidth(1.1),
                          1: FlexColumnWidth(2.2),
                        },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.25 : 0.12),
                      ),
                      children: [
                        for (final h in table.headers)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              h,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (int r = 0; r < table.rows.length; r++)
                      TableRow(
                        decoration: BoxDecoration(
                          color: r.isOdd
                              ? (isDark
                                  ? Colors.white.withValues(alpha: 0.03)
                                  : Colors.black.withValues(alpha: 0.02))
                              : null,
                        ),
                        children: [
                          for (int c = 0; c < table.rows[r].length; c++)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                table.rows[r][c],
                                style: TextStyle(
                                  fontFamilyFallback: const [
                                    'KfgqpcHafs',
                                    'AmiriQuran',
                                  ],
                                  fontSize: 12,
                                  fontWeight: c == 0
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  height: 1.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],

            if (lesson.practicalTip.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 17,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        lesson.practicalTip,
                        style: const TextStyle(fontSize: 12, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
