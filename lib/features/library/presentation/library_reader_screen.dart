import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:islam/features/library/presentation/library_providers.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:share_plus/share_plus.dart';

/// قارئ المكتبة العلمية:
/// - عرض صحيفة شعرية متصلة ومنظّمة بالأبواب والشطرين للمنظومات (الجزرية، تحفة الأطفال، البيقونية)
/// - عرض افتراضي فائق السرعة (Lazy) + فهرس أبواب للكتب الكبيرة المحمّلة (البخاري، مسلم، رياض الصالحين...)
/// - بحث داخلي بدون تشكيل، مفضّلة، تكبير الخط، ونسخ/مشاركة
class LibraryReaderScreen extends ConsumerStatefulWidget {
  const LibraryReaderScreen({
    super.key,
    required this.bookId,
    this.initialItemNumber,
  });

  final String bookId;
  final int? initialItemNumber;

  @override
  ConsumerState<LibraryReaderScreen> createState() =>
      _LibraryReaderScreenState();
}

class _LibraryReaderScreenState extends ConsumerState<LibraryReaderScreen> {
  String _query = '';
  bool _showSearch = false;
  bool _bookmarkedOnly = false;
  int? _selectedSectionIndex;
  int? _expandedPoetryVerse;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _expandedPoetryVerse = widget.initialItemNumber;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _copy(String text, String msg) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showChapterPicker(LibraryBook book, bool useArabicDigits) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                const Icon(Icons.list_alt_rounded, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'فهرس الأبواب (${ArabicFormatters.formatInt(book.sections.length, useArabicDigits: useArabicDigits)})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_selectedSectionIndex != null)
                  TextButton(
                    onPressed: () {
                      setState(() => _selectedSectionIndex = null);
                      Navigator.pop(ctx);
                    },
                    child: const Text('عرض الكل'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: book.sections.length + 1,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  return ListTile(
                    selected: _selectedSectionIndex == null,
                    leading: const Icon(Icons.menu_book_rounded, size: 20),
                    title: const Text('جميع الأبواب'),
                    onTap: () {
                      setState(() => _selectedSectionIndex = null);
                      Navigator.pop(ctx);
                    },
                  );
                }
                final secIdx = idx - 1;
                final sec = book.sections[secIdx];
                return ListTile(
                  selected: _selectedSectionIndex == secIdx,
                  leading: CircleAvatar(
                    radius: 14,
                    child: Text(
                      ArabicFormatters.formatInt(
                        secIdx + 1,
                        useArabicDigits: useArabicDigits,
                      ),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  title: Text(
                    sec.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    ArabicFormatters.formatInt(
                      sec.items.length,
                      useArabicDigits: useArabicDigits,
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    setState(() => _selectedSectionIndex = secIdx);
                    Navigator.pop(ctx);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bookAsync = ref.watch(libraryBookByIdProvider(widget.bookId));
    final fontSize = ref.watch(libraryFontSizeProvider);
    final bookmarks = ref.watch(libraryBookmarksProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return bookAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('المكتبة العلمية')),
        body: Center(child: CircularProgressIndicator(color: primary)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('المكتبة العلمية')),
        body: const Center(child: Text('تعذّر تحميل الكتاب.')),
      ),
      data: (book) {
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('المكتبة العلمية')),
            body: const Center(child: Text('الكتاب غير موجود أو لم يُحمَّل بعد.')),
          );
        }

        final normQ =
            CitiesRepository.normalizeArabic(_query.trim().toLowerCase());

        final sourceSections = _selectedSectionIndex != null &&
                _selectedSectionIndex! < book.sections.length
            ? [book.sections[_selectedSectionIndex!]]
            : book.sections;

        final visibleSections = <LibrarySection>[];
        for (final sec in sourceSections) {
          final filteredItems = sec.items.where((item) {
            final key = '${book.id}:${item.number}';
            if (_bookmarkedOnly && !bookmarks.contains(key)) return false;
            if (normQ.isEmpty) return true;
            return CitiesRepository.normalizeArabic(
                  item.searchableText.toLowerCase(),
                ).contains(normQ) ||
                CitiesRepository.normalizeArabic(
                  sec.title.toLowerCase(),
                ).contains(normQ);
          }).toList(growable: false);

          if (filteredItems.isNotEmpty) {
            visibleSections.add(
              LibrarySection(title: sec.title, items: filteredItems),
            );
          }
        }

        // للمنظومات الشعرية: تجميع كل باب في صحيفة شعرية واحدة متصلة بدل بطاقة لكل بيت
        final isPoetryBook = book.type == LibraryBookType.poetry;

        // بناء قائمة عناصر مسطّحة لـ ListView.builder لأداء 60fps حتى مع آلاف الأحاديث
        final rows = <_ReaderRow>[
          if (_showSearch) const _ReaderRow.searchBar(),
          const _ReaderRow.bookBanner(),
          if (book.sections.length > 2) const _ReaderRow.chapterBar(),
        ];

        if (visibleSections.isEmpty) {
          rows.add(const _ReaderRow.empty());
        } else if (isPoetryBook) {
          for (final sec in visibleSections) {
            rows.add(_ReaderRow.poetrySheet(sec));
          }
        } else {
          for (final sec in visibleSections) {
            if (book.sections.length > 1) {
              rows.add(_ReaderRow.sectionHeader(sec.title, sec.items.length));
            }
            for (final item in sec.items) {
              rows.add(_ReaderRow.itemCard(item));
            }
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (book.sections.length > 2)
                IconButton(
                  tooltip: 'فهرس الأبواب',
                  onPressed: () => _showChapterPicker(book, useArabicDigits),
                  icon: const Icon(Icons.list_alt_rounded, size: 21),
                ),
              IconButton(
                tooltip: 'بحث داخل الكتاب',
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
              IconButton(
                tooltip: 'المفضّلة فقط',
                onPressed: () =>
                    setState(() => _bookmarkedOnly = !_bookmarkedOnly),
                icon: Icon(
                  _bookmarkedOnly
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: _bookmarkedOnly ? AppColors.gold : null,
                ),
              ),
              IconButton(
                tooltip: 'تصغير الخط',
                onPressed: () => ref
                    .read(libraryFontSizeProvider.notifier)
                    .setSize(fontSize - 1.5),
                icon: const Icon(Icons.text_decrease_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'تكبير الخط',
                onPressed: () => ref
                    .read(libraryFontSizeProvider.notifier)
                    .setSize(fontSize + 1.5),
                icon: const Icon(Icons.text_increase_rounded, size: 20),
              ),
            ],
          ),
          body: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              return switch (row.kind) {
                _ReaderRowKind.searchBar => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث في «${book.title}» بدون تشكيل...',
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
                  ),
                _ReaderRowKind.bookBanner => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            book.author,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            book.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryText,
                              height: 1.45,
                            ),
                          ),
                          if (isPoetryBook) ...[
                            const SizedBox(height: 6),
                            Text(
                              'المس أي بيت لنسخه أو حفظه في المفضلة أو مشاركته',
                              style: TextStyle(
                                fontSize: 11,
                                color: primary.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                _ReaderRowKind.chapterBar => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () => _showChapterPicker(book, useArabicDigits),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.menu_book_rounded,
                              size: 18,
                              color: primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _selectedSectionIndex == null
                                    ? 'الفهرس: جميع الأبواب (${ArabicFormatters.formatInt(book.sections.length, useArabicDigits: useArabicDigits)})'
                                    : 'الباب: ${book.sections[_selectedSectionIndex!].title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                _ReaderRowKind.empty => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        _bookmarkedOnly
                            ? 'لم تقم بحفظ أي بيت أو حديث في المفضلة داخل هذا الكتاب بعد.'
                            : 'لا توجد نتائج مطابقة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: secondaryText),
                      ),
                    ),
                  ),
                _ReaderRowKind.poetrySheet => _PoetryChapterSheet(
                    book: book,
                    section: row.section!,
                    showHeader: book.sections.length > 1,
                    fontSize: fontSize,
                    bookmarks: bookmarks,
                    expandedVerseNumber: _expandedPoetryVerse,
                    highlightedVerseNumber: widget.initialItemNumber,
                    useArabicDigits: useArabicDigits,
                    primary: primary,
                    secondaryText: secondaryText,
                    isDark: isDark,
                    onSelectVerse: (verseNum) {
                      setState(() {
                        _expandedPoetryVerse =
                            _expandedPoetryVerse == verseNum ? null : verseNum;
                      });
                    },
                    onToggleBookmark: (key) =>
                        ref.read(libraryBookmarksProvider.notifier).toggle(key),
                    onCopy: _copy,
                  ),
                _ReaderRowKind.sectionHeader => Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row.sectionTitle!,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                _ReaderRowKind.itemCard => _buildItemCard(
                    book: book,
                    item: row.item!,
                    fontSize: fontSize,
                    isBookmarked:
                        bookmarks.contains('${book.id}:${row.item!.number}'),
                    isHighlighted: widget.initialItemNumber == row.item!.number,
                    useArabicDigits: useArabicDigits,
                    primary: primary,
                    secondaryText: secondaryText,
                  ),
              };
            },
          ),
        );
      },
    );
  }

  Widget _buildItemCard({
    required LibraryBook book,
    required LibraryItem item,
    required double fontSize,
    required bool isBookmarked,
    required bool isHighlighted,
    required bool useArabicDigits,
    required Color primary,
    required Color secondaryText,
  }) {
    final numStr = ArabicFormatters.formatInt(
      item.number,
      useArabicDigits: useArabicDigits,
    );
    final key = '${book.id}:${item.number}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isHighlighted
            ? const BorderSide(color: AppColors.gold, width: 1.6)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    numStr,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'حفظ في المفضلة',
                  onPressed: () =>
                      ref.read(libraryBookmarksProvider.notifier).toggle(key),
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 19,
                    color: isBookmarked ? AppColors.gold : secondaryText,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'نسخ',
                  onPressed: () => _copy(
                    '${item.fullDisplayText}\n\n— ${book.title}',
                    'تم النسخ إلى الحافظة',
                  ),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: secondaryText,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'مشاركة',
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      text: '${item.fullDisplayText}\n\n— ${book.title}',
                    ),
                  ),
                  icon: Icon(
                    Icons.share_outlined,
                    size: 18,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              item.text,
              style: TextStyle(
                fontSize: fontSize,
                height: 1.9,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صحيفة شعرية عربية متصلة لكل باب من أبواب المنظومة (الجزرية / تحفة الأطفال / البيقونية)
/// تعرض جميع أبيات الباب متسلسلة بنظام الشطرين دون فصل كل بيت في بطاقة مستقلة
class _PoetryChapterSheet extends StatelessWidget {
  const _PoetryChapterSheet({
    required this.book,
    required this.section,
    required this.showHeader,
    required this.fontSize,
    required this.bookmarks,
    required this.expandedVerseNumber,
    required this.highlightedVerseNumber,
    required this.useArabicDigits,
    required this.primary,
    required this.secondaryText,
    required this.isDark,
    required this.onSelectVerse,
    required this.onToggleBookmark,
    required this.onCopy,
  });

  final LibraryBook book;
  final LibrarySection section;
  final bool showHeader;
  final double fontSize;
  final Set<String> bookmarks;
  final int? expandedVerseNumber;
  final int? highlightedVerseNumber;
  final bool useArabicDigits;
  final Color primary;
  final Color secondaryText;
  final bool isDark;
  final ValueChanged<int> onSelectVerse;
  final ValueChanged<String> onToggleBookmark;
  final Future<void> Function(String text, String msg) onCopy;

  @override
  Widget build(BuildContext context) {
    final sheetBg = isDark ? AppColors.navySurface : const Color(0xFFFDF9F0);
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.gold.withValues(alpha: 0.45);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : AppColors.gold.withValues(alpha: 0.22);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ترويسة الباب المزخرفة أعلى الصحيفة الشعرية
          if (showHeader)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.20 : 0.10),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                border: Border(
                  bottom: BorderSide(color: borderColor, width: 0.9),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppColors.gold,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      section.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${ArabicFormatters.formatInt(section.items.length, useArabicDigits: useArabicDigits)} أبيات',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // تسلسل الأبيات داخل الصحيفة الواحدة المتصلة
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 500 && fontSize <= 18.5;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < section.items.length; i++) ...[
                    _buildVerseRow(
                      item: section.items[i],
                      index: i,
                      sideBySide: sideBySide,
                      dividerColor: dividerColor,
                    ),
                    if (i < section.items.length - 1)
                      Divider(height: 1, thickness: 0.7, color: dividerColor),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVerseRow({
    required LibraryItem item,
    required int index,
    required bool sideBySide,
    required Color dividerColor,
  }) {
    final key = '${book.id}:${item.number}';
    final isBookmarked = bookmarks.contains(key);
    final isExpanded = expandedVerseNumber == item.number;
    final isHighlighted = highlightedVerseNumber == item.number;
    final numStr = ArabicFormatters.formatInt(
      item.number,
      useArabicDigits: useArabicDigits,
    );

    final Color? rowBg = isHighlighted
        ? AppColors.gold.withValues(alpha: 0.18)
        : isExpanded
            ? primary.withValues(alpha: 0.08)
            : (index.isOdd
                ? (isDark
                    ? Colors.white.withValues(alpha: 0.025)
                    : AppColors.gold.withValues(alpha: 0.045))
                : null);

    final verseStyle = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: fontSize + 1.5,
      height: 1.85,
      fontWeight: FontWeight.w500,
    );

    return InkWell(
      onTap: () => onSelectVerse(item.number),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        color: rowBg,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // رقم البيت الصغير الهادئ على الهامش الأيمن
                SizedBox(
                  width: 28,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        numStr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isBookmarked ? AppColors.gold : secondaryText,
                        ),
                      ),
                      if (isBookmarked)
                        const Icon(
                          Icons.bookmark_rounded,
                          size: 13,
                          color: AppColors.gold,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // شطرا البيت (متقابلين في العرض الواسع، أو متدرّجين بأناقة في الجوال)
                Expanded(
                  child: sideBySide
                      ? Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.sadr,
                                textAlign: TextAlign.center,
                                style: verseStyle,
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '❖',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.gold.withValues(alpha: 0.75),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                item.ajuz,
                                textAlign: TextAlign.center,
                                style: verseStyle,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              item.sadr,
                              textAlign: TextAlign.right,
                              style: verseStyle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.ajuz,
                              textAlign: TextAlign.left,
                              style: verseStyle,
                            ),
                          ],
                        ),
                ),
              ],
            ),

            // شريط الإجراءات الهادئ يظهر فقط عند لمس البيت
            if (isExpanded) ...[
              const SizedBox(height: 8),
              Divider(height: 1, color: dividerColor),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => onToggleBookmark(key),
                    icon: Icon(
                      isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 16,
                      color: isBookmarked ? AppColors.gold : primary,
                    ),
                    label: Text(
                      isBookmarked ? 'محفوظ' : 'مفضلة',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => onCopy(
                      '${item.sadr}\n${item.ajuz}\n— ${book.title} (البيت $numStr)',
                      'تم نسخ البيت إلى الحافظة',
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ', style: TextStyle(fontSize: 12)),
                  ),
                  TextButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text:
                            '${item.sadr}\n${item.ajuz}\n— ${book.title} (البيت $numStr)',
                      ),
                    ),
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: const Text('مشاركة', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ReaderRowKind {
  searchBar,
  bookBanner,
  chapterBar,
  empty,
  poetrySheet,
  sectionHeader,
  itemCard,
}

class _ReaderRow {
  const _ReaderRow._({
    required this.kind,
    this.section,
    this.sectionTitle,
    this.sectionCount,
    this.item,
  });

  const _ReaderRow.searchBar() : this._(kind: _ReaderRowKind.searchBar);
  const _ReaderRow.bookBanner() : this._(kind: _ReaderRowKind.bookBanner);
  const _ReaderRow.chapterBar() : this._(kind: _ReaderRowKind.chapterBar);
  const _ReaderRow.empty() : this._(kind: _ReaderRowKind.empty);
  const _ReaderRow.poetrySheet(LibrarySection sec)
      : this._(kind: _ReaderRowKind.poetrySheet, section: sec);
  const _ReaderRow.sectionHeader(String title, int count)
      : this._(
          kind: _ReaderRowKind.sectionHeader,
          sectionTitle: title,
          sectionCount: count,
        );
  const _ReaderRow.itemCard(LibraryItem i)
      : this._(kind: _ReaderRowKind.itemCard, item: i);

  final _ReaderRowKind kind;
  final LibrarySection? section;
  final String? sectionTitle;
  final int? sectionCount;
  final LibraryItem? item;
}
