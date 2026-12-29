import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:islam/features/library/presentation/library_providers.dart';
import 'package:islam/features/prayer_times/data/cities_repository.dart';
import 'package:islam/features/quran/presentation/widgets/tafsir_manager_sheet.dart';

/// شاشة «المكتبة العلمية والمتون»:
/// - كتاب التجويد الشامل (مدمج 100% بدون إنترنت)
/// - 7 متون وأربعينيات مدمجة (الجزرية، تحفة الأطفال، النووية، القدسية، البيقونية، الأصول الثلاثة، القواعد الأربع)
/// - 10 كتب دينية موثّقة قابلة للتحميل حسب الطلب + اختصار تحميل التفاسير الـ 6 الموسوعية
class LibraryHubScreen extends ConsumerStatefulWidget {
  const LibraryHubScreen({super.key});

  @override
  ConsumerState<LibraryHubScreen> createState() => _LibraryHubScreenState();
}

class _LibraryHubScreenState extends ConsumerState<LibraryHubScreen> {
  String _selectedCategory = 'الكل';
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(libraryBooksProvider);
    final downloads = ref.watch(libraryDownloadsProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المكتبة العلمية والمتون'),
        actions: [
          IconButton(
            tooltip: 'البحث الشامل السريع',
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: booksAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (_, _) => const Center(
          child: Text('تعذّر تحميل المكتبة المحلية.'),
        ),
        data: (books) {
          final categories = ['الكل', ...{for (final b in books) b.category}];
          final normQ =
              CitiesRepository.normalizeArabic(_query.trim().toLowerCase());
          final repo = ref.read(libraryRepositoryProvider);
          final contentHits = normQ.length >= 2
              ? repo.search(books, _query, maxResults: 30)
              : const <LibrarySearchHit>[];

          final filteredBooks = books.where((b) {
            if (_selectedCategory != 'الكل' &&
                b.category != _selectedCategory) {
              return false;
            }
            if (normQ.isEmpty) return true;
            return CitiesRepository.normalizeArabic(
              '${b.title} ${b.author} ${b.subtitle} ${b.category}'.toLowerCase(),
            ).contains(normQ);
          }).toList(growable: false);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            children: [
              // البطاقة الترحيبية العلوية
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0xFF0A4D40),
                      Color(0xFF0D6E5B),
                      Color(0xFF13314A),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.goldDark.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        color: AppColors.goldDark,
                        size: 27,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'متون طالب العلم والأربعينيات',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'كتاب التجويد الشامل • الجزرية • تحفة الأطفال • النووية • القدسية • البيقونية • الأصول الثلاثة • القواعد الأربع + ١٠ كتب دينية للتحميل حسب الطلب',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // بطاقة كتاب التجويد الشامل المدمج (وصول بارز ومباشر)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: AppColors.gold.withValues(alpha: 0.55),
                    width: 1.3,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.push('/tajweed-book'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0D6E5B), Color(0xFF198A74)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.record_voice_over_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'كتاب التجويد الشامل المصوّر',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.gold.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      '٨ أبواب + جداول',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.gold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'مخارج الحروف الـ ١٧، الصفات، أحكام النون والميم والمدود والقلقلة والوقف مع أمثلة قرآنية ملوّنة — بدون إنترنت',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryText,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),

              // حقل البحث السريع داخل المكتبة
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث في المتون والأحاديث بدون تشكيل...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 19),
                        )
                      : null,
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // تصفية حسب التصنيف
              if (normQ.length < 2) ...[
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final cat = categories[idx];
                      final selected = cat == _selectedCategory;
                      return ChoiceChip(
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                        label: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),

                // قائمة الكتب والمتون المدمجة
                for (final book in filteredBooks)
                  _LibraryBookCard(
                    book: book,
                    primary: primary,
                    secondaryText: secondaryText,
                    useArabicDigits: useArabicDigits,
                    onTap: () => context.push('/library/${book.id}'),
                  ),

                const SizedBox(height: 18),

                // قسم الكتب الدينية والتفاسير الإضافية القابلة للتحميل حسب الطلب
                Row(
                  children: [
                    Icon(
                      Icons.cloud_download_outlined,
                      size: 20,
                      color: primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'كتب وتفاسير إضافية للتحميل حسب الطلب',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'تُحفَظ الكتب المحمّلة مضغوطة على هاتفك وتعمل بعدها 100% بدون إنترنت.',
                  style: TextStyle(fontSize: 12, color: secondaryText),
                ),
                if (downloads.lastError != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      downloads.lastError!,
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                ],
                const SizedBox(height: 10),

                // اختصار مباشر لإدارة وتحميل التفاسير الـ 6 الموسوعية
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: primary.withValues(alpha: isDark ? 0.16 : 0.07),
                  child: ListTile(
                    onTap: () => showTafsirManagerSheet(context),
                    leading: CircleAvatar(
                      backgroundColor: primary.withValues(alpha: 0.18),
                      child: Icon(
                        Icons.library_books_rounded,
                        color: primary,
                        size: 21,
                      ),
                    ),
                    title: const Text(
                      'موسوعات التفسير الست الإضافية',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'الطبري • ابن عطية • النسفي • زاد المسير • أضواء البيان • التحرير والتنوير',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ),

                // قائمة الكتب العشرة الدينية القابلة للتحميل حسب الطلب
                for (final meta in DownloadableLibraryBook.catalog)
                  _DownloadableBookTile(
                    meta: meta,
                    isDownloaded: downloads.isDownloaded(meta.id),
                    isDownloading: downloads.isDownloading(meta.id),
                    progress: downloads.progressFor(meta.id),
                    primary: primary,
                    secondaryText: secondaryText,
                    onDownload: () =>
                        ref.read(libraryDownloadsProvider.notifier).download(meta),
                    onOpen: () => context.push('/library/${meta.id}'),
                    onDelete: () => ref
                        .read(libraryDownloadsProvider.notifier)
                        .delete(meta.id),
                  ),
              ] else ...[
                // نتائج البحث السريع داخل نصوص الكتب
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'نتائج البحث داخل المكتبة (${ArabicFormatters.formatInt(contentHits.length, useArabicDigits: useArabicDigits)})',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
                if (contentHits.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'لا توجد نتائج مطابقة لـ «$_query» داخل المكتبة.',
                          style: TextStyle(color: secondaryText),
                        ),
                      ),
                    ),
                  )
                else
                  for (final hit in contentHits)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => context.push(
                          '/library/${hit.book.id}?item=${hit.item.number}',
                        ),
                        title: Text(
                          '${hit.book.title} • ${hit.item.title.isNotEmpty ? hit.item.title : hit.sectionTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            hit.item.fullDisplayText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, height: 1.5),
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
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

class _DownloadableBookTile extends StatelessWidget {
  const _DownloadableBookTile({
    required this.meta,
    required this.isDownloaded,
    required this.isDownloading,
    required this.progress,
    required this.primary,
    required this.secondaryText,
    required this.onDownload,
    required this.onOpen,
    required this.onDelete,
  });

  final DownloadableLibraryBook meta;
  final bool isDownloaded;
  final bool isDownloading;
  final double progress;
  final Color primary;
  final Color secondaryText;
  final VoidCallback onDownload;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: isDownloaded ? onOpen : (isDownloading ? null : onDownload),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: (isDownloaded ? primary : AppColors.gold)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isDownloaded
                          ? Icons.menu_book_rounded
                          : Icons.cloud_download_rounded,
                      color: isDownloaded ? primary : AppColors.gold,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${meta.author} • ${meta.approxSizeLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          meta.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: secondaryText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (isDownloading)
                    SizedBox(
                      width: 42,
                      child: Text(
                        '${(progress * 100).round()}%',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    )
                  else if (isDownloaded)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton.tonal(
                          onPressed: onOpen,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(0, 34),
                          ),
                          child: const Text(
                            'قراءة',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف من الجهاز',
                          visualDensity: VisualDensity.compact,
                          onPressed: onDelete,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: secondaryText,
                          ),
                        ),
                      ],
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: onDownload,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 34),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('تحميل', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
              if (isDownloading) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.02, 1.0),
                    minHeight: 5,
                    color: primary,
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

class _LibraryBookCard extends StatelessWidget {
  const _LibraryBookCard({
    required this.book,
    required this.primary,
    required this.secondaryText,
    required this.useArabicDigits,
    required this.onTap,
  });

  final LibraryBook book;
  final Color primary;
  final Color secondaryText;
  final bool useArabicDigits;
  final VoidCallback onTap;

  IconData _iconFor(LibraryBookType type) => switch (type) {
        LibraryBookType.poetry => Icons.format_quote_rounded,
        LibraryBookType.hadith => Icons.menu_book_rounded,
        LibraryBookType.prose => Icons.article_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final countText = ArabicFormatters.formatDigits(
      book.type.unitLabelAr(book.itemCount),
      useArabicDigits: useArabicDigits,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_iconFor(book.type), color: primary, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            countText,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      book.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
