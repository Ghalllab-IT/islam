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

/// قارئ المكتبة العلمية (عرض شعر مشطور للمتون + بطاقات حديثية + فصول علمية + تكبير الخط + بحث داخلي + نسخ ومشاركة)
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
  final _searchCtrl = TextEditingController();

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

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(libraryBooksProvider);
    final fontSize = ref.watch(libraryFontSizeProvider);
    final bookmarks = ref.watch(libraryBookmarksProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return booksAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('المكتبة العلمية')),
        body: Center(child: CircularProgressIndicator(color: primary)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('المكتبة العلمية')),
        body: const Center(child: Text('تعذّر تحميل الكتاب.')),
      ),
      data: (books) {
        final book = books.cast<LibraryBook?>().firstWhere(
              (b) => b?.id == widget.bookId,
              orElse: () => null,
            );
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('المكتبة العلمية')),
            body: const Center(child: Text('الكتاب غير موجود.')),
          );
        }

        final normQ =
            CitiesRepository.normalizeArabic(_query.trim().toLowerCase());

        final visibleSections = <LibrarySection>[];
        for (final sec in book.sections) {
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

        return Scaffold(
          appBar: AppBar(
            title: Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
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
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // شريط البحث الداخلي عند تفعيله
              if (_showSearch) ...[
                TextField(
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
                const SizedBox(height: 12),
              ],

              // بطاقة تعريفية بالمتن أو الكتاب
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primary.withValues(alpha: 0.2)),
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
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (visibleSections.isEmpty)
                Padding(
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

              for (final sec in visibleSections) ...[
                if (book.sections.length > 1)
                  Padding(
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
                            sec.title,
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
                for (final item in sec.items)
                  _buildItemCard(
                    book: book,
                    item: item,
                    fontSize: fontSize,
                    isBookmarked:
                        bookmarks.contains('${book.id}:${item.number}'),
                    isHighlighted: widget.initialItemNumber == item.number,
                    useArabicDigits: useArabicDigits,
                    primary: primary,
                    secondaryText: secondaryText,
                  ),
              ],
            ],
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
            ? BorderSide(color: AppColors.gold, width: 1.6)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // شريط الرقم والعنوان وأزرار المفضلة والنسخ والمشاركة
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
                    item.title.isNotEmpty
                        ? item.title
                        : (item.isPoetry ? 'البيت $numStr' : ''),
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

            // عرض النص: أبيات مشطورة للمتون الشعرية، أو نص منسّق للأحاديث والنثر
            if (item.isPoetry) ...[
              SelectableText(
                item.sadr,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: fontSize + 1,
                  height: 1.85,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                item.ajuz,
                textAlign: TextAlign.left,
                style: TextStyle(
                  fontSize: fontSize + 1,
                  height: 1.85,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ] else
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
