import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/tajweed/data/tajweed_book_data.dart';
import 'package:islam/features/tajweed/domain/tajweed_book_models.dart';

/// شاشة «كتاب التجويد الشامل» — تصميم كتابي هادئ ومريح للعين
/// - شريط أبواب مختصر ومثبّت في الأعلى يترك مساحة القراءة واسعة غير متراكمة
/// - مفتاح ألوان مصحف التجويد في نافذة منبثقة أنيقة من الشريط العلوي
/// - أمثلة قرآنية بخط مجمع الملك فهد (KfgqpcHafs) متصلة الحروف 100% دون أي تقطّع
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
  static const Map<String, String> _shortChapterLabels = {
    'intro': 'المبادئ',
    'makharij': 'المخارج',
    'sifat': 'الصفات',
    'nun_sakinah': 'النون الساكنة',
    'meem_ghunnah': 'الميم والغنة',
    'madd': 'المدود',
    'qalqalah_tafkheem': 'القلقلة والراء',
    'waqf': 'الوقف',
  };

  late String _selectedChapterId;
  String _query = '';
  bool _showSearch = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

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
    _scrollController.dispose();
    super.dispose();
  }

  void _selectChapter(String chapterId) {
    if (_selectedChapterId == chapterId) return;
    setState(() => _selectedChapterId = chapterId);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _showColorLegendSheet(BuildContext context, bool isDark, Color primary) {
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.palette_outlined, color: primary, size: 22),
                const SizedBox(width: 8),
                const Text(
                  'مفتاح ألوان مصحف التجويد',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'اضغط على أي لون للانتقال مباشرة إلى شرحه في الكتاب',
              style: TextStyle(fontSize: 12.5, color: secondaryText),
            ),
            const SizedBox(height: 14),
            for (final cat in TajweedColorCategory.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _selectChapter(cat.chapterId);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: cat
                          .colorFor(isDark: isDark)
                          .withValues(alpha: isDark ? 0.14 : 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: cat
                            .colorFor(isDark: isDark)
                            .withValues(alpha: 0.30),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: cat.colorFor(isDark: isDark),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            cat.shortLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_left_rounded,
                          size: 18,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surfaceColor = Theme.of(context).colorScheme.surface;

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

    final chapterNumStr = ArabicFormatters.formatInt(
      activeChapter.number,
      useArabicDigits: useArabicDigits,
    );
    final totalChaptersStr = ArabicFormatters.formatInt(
      TajweedBookData.chapters.length,
      useArabicDigits: useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('كتاب التجويد الشامل'),
        actions: [
          IconButton(
            tooltip: 'مفتاح ألوان التجويد',
            onPressed: () => _showColorLegendSheet(context, isDark, primary),
            icon: Icon(Icons.palette_outlined, color: primary),
          ),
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
      body: Column(
        children: [
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث عن حكم (القلقلة، الإخفاء، المد اللازم، الراء)...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  filled: true,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

          // شريط الأبواب الثمانية المختصر والأنيق (يبقى ثابتاً لتنقل فوري بلا زحام)
          if (!isSearching)
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(
                  bottom: BorderSide(
                    color: borderColor.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                itemCount: TajweedBookData.chapters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final ch = TajweedBookData.chapters[idx];
                  final selected = ch.id == _selectedChapterId;
                  final n = ArabicFormatters.formatInt(
                    ch.number,
                    useArabicDigits: useArabicDigits,
                  );
                  final shortTitle = _shortChapterLabels[ch.id] ?? ch.title;

                  return GestureDetector(
                    onTap: () => _selectChapter(ch.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? primary
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.black.withValues(alpha: 0.04)),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$n. $shortTitle',
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: selected
                              ? Colors.white
                              : (isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // محتوى الكتاب الواسع والمريح للعين
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                if (!isSearching) ...[
                  // ترويسة الباب الهادئة (أسلوب كتابي نظيف بدون بطاقة داكنة مزدحمة)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: primary.withValues(
                              alpha: isDark ? 0.18 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            activeChapter.icon,
                            color: primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الباب $chapterNumStr من $totalChaptersStr',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                activeChapter.title,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                activeChapter.subtitle,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: secondaryText,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // دروس الباب النشط
                  for (final lesson in activeChapter.lessons)
                    _TajweedLessonCard(
                      lesson: lesson,
                      isDark: isDark,
                      primary: primary,
                      secondaryText: secondaryText,
                      borderColor: borderColor,
                    ),

                  // أزرار الانتقال بين الأبواب في الأسفل
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (activeChapter.number > 1)
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 46),
                            ),
                            onPressed: () => _selectChapter(
                              TajweedBookData
                                  .chapters[activeChapter.number - 2].id,
                            ),
                            icon: const Icon(Icons.chevron_left_rounded),
                            label: const Text('الباب السابق'),
                          ),
                        ),
                      if (activeChapter.number > 1 &&
                          activeChapter.number <
                              TajweedBookData.chapters.length)
                        const SizedBox(width: 10),
                      if (activeChapter.number <
                          TajweedBookData.chapters.length)
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 46),
                            ),
                            onPressed: () => _selectChapter(
                              TajweedBookData.chapters[activeChapter.number].id,
                            ),
                            icon: const Icon(Icons.chevron_right_rounded),
                            label: const Text('الباب التالي'),
                          ),
                        ),
                    ],
                  ),
                ] else ...[
                  if (searchHits.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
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
                        borderColor: borderColor,
                      ),
                ],
              ],
            ),
          ),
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
    required this.borderColor,
    this.chapterBadge,
  });

  final TajweedLesson lesson;
  final bool isDark;
  final Color primary;
  final Color secondaryText;
  final Color borderColor;
  final String? chapterBadge;

  /// فصل حروف الحكم عن الجملة التذكيرية بين قوسين لعرضها بشرائح مريحة ومرتبة
  ({List<String> letters, String? mnemonic}) _parseKeyLetters(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return (letters: const [], mnemonic: null);

    String lettersPart = trimmed;
    String? mnemonic;
    final openIdx = trimmed.indexOf('(');
    final closeIdx = trimmed.lastIndexOf(')');
    if (openIdx > 0 && closeIdx > openIdx) {
      lettersPart = trimmed.substring(0, openIdx).trim();
      mnemonic = trimmed.substring(openIdx + 1, closeIdx).trim();
    }

    final items = lettersPart
        .split(RegExp(r'[،,]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return (letters: items, mnemonic: mnemonic);
  }

  /// كشف خلايا رموز الوقف المصحفية لعرضها بخط مجمع الملك فهد بدقة تامة
  static bool _containsMushafSymbol(String text) {
    return text.contains('ے') ||
        text.contains('ۛ') ||
        text.contains('۞') ||
        text.contains('۩');
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = lesson.colorCategory?.colorFor(isDark: isDark) ?? primary;
    final parsedLetters = _parseKeyLetters(lesson.keyLetters);
    final bodyColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor.withValues(alpha: 0.85)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (chapterBadge != null) ...[
              Text(
                chapterBadge!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 4),
            ],

            // عنوان الدرس
            Row(
              children: [
                if (lesson.colorCategory != null) ...[
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Text(
                    lesson.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),

            // صندوق خلاصة القاعدة بحد جانبي لطيف
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: isDark ? 0.12 : 0.06),
                  border: BorderDirectional(
                    start: BorderSide(color: badgeColor, width: 4),
                  ),
                ),
                child: Text(
                  lesson.summary,
                  style: TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w600,
                    height: 1.7,
                    color: bodyColor,
                  ),
                ),
              ),
            ),

            // حروف الحكم كشرائح منفصلة أنيقة + الجملة التذكيرية تحتها بوضوح
            if (parsedLetters.letters.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'حروف الحكم',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final letter in parsedLetters.letters)
                    Container(
                      constraints: const BoxConstraints(minWidth: 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(
                          alpha: isDark ? 0.18 : 0.10,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        letter,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ),
                ],
              ),
              if (parsedLetters.mnemonic != null &&
                  parsedLetters.mnemonic!.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(
                  parsedLetters.mnemonic!,
                  style: TextStyle(
                    fontSize: 12,
                    color: secondaryText,
                    height: 1.5,
                  ),
                ),
              ],
            ],

            // فقرات الشرح المتنفسة والمريحة للعين
            if (lesson.paragraphs.isNotEmpty) ...[
              const SizedBox(height: 14),
              for (int i = 0; i < lesson.paragraphs.length; i++) ...[
                Text(
                  lesson.paragraphs[i],
                  style: TextStyle(
                    fontFamilyFallback: const ['KfgqpcHafs', 'AmiriQuran'],
                    fontSize: 13.8,
                    height: 1.85,
                    color: bodyColor,
                  ),
                ),
                if (i < lesson.paragraphs.length - 1)
                  const SizedBox(height: 10),
              ],
            ],

            // الأمثلة القرآنية بخط مجمع الملك فهد (بنفس الوزن الخطي 400 على جميع المقاطع لحفظ اتصال الحروف 100%)
            if (lesson.examples.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.auto_stories_outlined, size: 16, color: primary),
                  const SizedBox(width: 6),
                  Text(
                    'أمثلة قرآنية تطبيقية',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final ex in lesson.examples)
                _QuranExampleTile(
                  example: ex,
                  fallbackAccent: badgeColor,
                  isDark: isDark,
                  secondaryText: secondaryText,
                ),
            ],

            // الجداول المقارنة المنسّقة بمسافات مريحة
            for (final table in lesson.tables) ...[
              const SizedBox(height: 16),
              Text(
                table.title,
                style: TextStyle(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Table(
                  border: TableBorder.all(
                    color: borderColor.withValues(alpha: 0.85),
                    width: 0.8,
                  ),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: table.headers.length == 3
                      ? const {
                          0: FlexColumnWidth(1.2),
                          1: FlexColumnWidth(1.75),
                          2: FlexColumnWidth(1.35),
                        }
                      : const {
                          0: FlexColumnWidth(1.0),
                          1: FlexColumnWidth(2.3),
                        },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.22 : 0.10),
                      ),
                      children: [
                        for (final h in table.headers)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Text(
                              h,
                              style: TextStyle(
                                fontSize: 12.2,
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              child: Text(
                                table.rows[r][c],
                                textAlign: (c == 0 &&
                                        _containsMushafSymbol(table.rows[r][c]))
                                    ? TextAlign.center
                                    : TextAlign.start,
                                style: TextStyle(
                                  fontFamily: (c == 0 &&
                                          _containsMushafSymbol(
                                            table.rows[r][c],
                                          ))
                                      ? 'KfgqpcHafs'
                                      : null,
                                  fontFamilyFallback: const [
                                    'KfgqpcHafs',
                                    'AmiriQuran',
                                  ],
                                  fontSize: (c == 0 &&
                                          _containsMushafSymbol(
                                            table.rows[r][c],
                                          ))
                                      ? 17
                                      : 12.3,
                                  fontWeight: (c == 0 &&
                                          !_containsMushafSymbol(
                                            table.rows[r][c],
                                          ))
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  height: 1.6,
                                  color: bodyColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],

            // فائدة عملية في ختام الدرس
            if (lesson.practicalTip.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: isDark ? 0.14 : 0.09),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 18,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        lesson.practicalTip,
                        style: TextStyle(
                          fontSize: 12.6,
                          height: 1.65,
                          color: bodyColor,
                        ),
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

/// بطاقة مثال قرآني مصمّمة بهدوء وبخط مجمع الملك فهد مع الحفاظ الكامل على اتصال الحروف العربية
class _QuranExampleTile extends StatelessWidget {
  const _QuranExampleTile({
    required this.example,
    required this.fallbackAccent,
    required this.isDark,
    required this.secondaryText,
  });

  final TajweedExample example;
  final Color fallbackAccent;
  final bool isDark;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    final highlightColor =
        example.colorCategory?.colorFor(isDark: isDark) ?? fallbackAccent;
    final paperBg = isDark ? const Color(0xFF0E141B) : const Color(0xFFFCF8EE);
    final inkColor =
        isDark ? const Color(0xFFF3EFE6) : const Color(0xFF201A12);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: paperBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlightColor.withValues(alpha: isDark ? 0.32 : 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ملاحظة هامة: عدم تغيير fontWeight بين المقاطع مطلقاً حتى لا يفصل HarfBuzz اتصال الحروف العربية
          RichText(
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'KfgqpcHafs',
                fontFamilyFallback: const ['AmiriQuran'],
                fontSize: 27,
                fontWeight: FontWeight.w400,
                height: 1.85,
                color: inkColor,
              ),
              children: [
                if (example.before.isNotEmpty)
                  TextSpan(text: example.before),
                if (example.highlighted.isNotEmpty)
                  TextSpan(
                    text: example.highlighted,
                    style: TextStyle(color: highlightColor),
                  ),
                if (example.after.isNotEmpty) TextSpan(text: example.after),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            thickness: 0.7,
            color: highlightColor.withValues(alpha: 0.16),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  example.note,
                  style: TextStyle(
                    fontSize: 12,
                    color: secondaryText,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: highlightColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  example.surahRef,
                  style: TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w700,
                    color: highlightColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
