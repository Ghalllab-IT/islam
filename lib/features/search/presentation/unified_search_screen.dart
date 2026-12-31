import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/library/domain/library_models.dart';
import 'package:islam/features/library/presentation/library_providers.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';

enum _SearchScope {
  all('الكل'),
  quran('القرآن'),
  adhkar('الأذكار وحصن المسلم'),
  library('المكتبة والمتون');

  const _SearchScope(this.label);
  final String label;
}

/// شاشة «البحث السريع الموحّد» — بحث عربي فوري بدون تشكيل عبر القرآن، الأذكار وحصن المسلم، والمكتبة العلمية
class UnifiedSearchScreen extends ConsumerStatefulWidget {
  const UnifiedSearchScreen({super.key});

  @override
  ConsumerState<UnifiedSearchScreen> createState() =>
      _UnifiedSearchScreenState();
}

class _UnifiedSearchScreenState extends ConsumerState<UnifiedSearchScreen> {
  final _ctrl = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.all;

  static const _quickSuggestions = [
    'آية الكرسي',
    'سيد الاستغفار',
    'مخارج الحروف',
    'إنما الأعمال بالنيات',
    'المد اللازم',
    'الإحسان',
    'الصحيح',
    'التوحيد',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _applySuggestion(String term) {
    _ctrl.text = term;
    _ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: term.length),
    );
    setState(() => _query = term);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;

    final quranAsync = ref.watch(quranDatasetProvider);
    final adhkarAsync = ref.watch(adhkarBundleProvider);
    final libraryAsync = ref.watch(libraryBooksProvider);

    final trimmed = _query.trim();
    final hasQuery = trimmed.length >= 2;

    final quranHits = (hasQuery && quranAsync.hasValue)
        ? ref.read(quranRepositoryProvider).search(
              quranAsync.requireValue,
              trimmed,
              maxResults: 25,
            )
        : const <QuranSearchHit>[];

    final adhkarHits = (hasQuery && adhkarAsync.hasValue)
        ? ref.read(adhkarRepositoryProvider).search(
              adhkarAsync.requireValue,
              trimmed,
              maxResults: 25,
            )
        : const <AdhkarSearchHit>[];

    final libraryHits = (hasQuery && libraryAsync.hasValue)
        ? ref.read(libraryRepositoryProvider).search(
              libraryAsync.requireValue,
              trimmed,
              maxResults: 25,
            )
        : const <LibrarySearchHit>[];

    final totalCount =
        quranHits.length + adhkarHits.length + libraryHits.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('البحث السريع الشامل'),
      ),
      body: Column(
        children: [
          // شريط البحث العلوي + فلاتر النطاق
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث في القرآن، الأذكار، المتون، والأحاديث...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: 'مسح',
                            onPressed: () {
                              _ctrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 19),
                          )
                        : null,
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _SearchScope.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 7),
                    itemBuilder: (context, idx) {
                      final scope = _SearchScope.values[idx];
                      final count = switch (scope) {
                        _SearchScope.all => totalCount,
                        _SearchScope.quran => quranHits.length,
                        _SearchScope.adhkar => adhkarHits.length,
                        _SearchScope.library => libraryHits.length,
                      };
                      final label = hasQuery
                          ? '${scope.label} (${ArabicFormatters.formatInt(count, useArabicDigits: useArabicDigits)})'
                          : scope.label;
                      return ChoiceChip(
                        selected: _scope == scope,
                        onSelected: (_) => setState(() => _scope = scope),
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: _scope == scope
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: !hasQuery
                ? _buildEmptySuggestions(primary, secondaryText)
                : (totalCount == 0
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 46,
                                color: secondaryText,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'لا توجد نتائج مطابقة لـ «$trimmed»',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'جرّب كلمات مفتاحية أقصر بدون تشكيل.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                        children: [
                          if ((_scope == _SearchScope.all ||
                                  _scope == _SearchScope.quran) &&
                              quranHits.isNotEmpty) ...[
                            _SectionHeading(
                              icon: Icons.menu_book_rounded,
                              title: 'القرآن الكريم',
                              count: quranHits.length,
                              useArabicDigits: useArabicDigits,
                              primary: primary,
                            ),
                            for (final hit in quranHits)
                              Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  onTap: () => context.push(
                                    '/quran/read?page=${hit.ayah.page}&surah=${hit.surah.number}&ayah=${hit.ayah.ayahNumber}',
                                  ),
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
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '${hit.surah.uiNameAr} • آية ${ArabicFormatters.formatInt(hit.ayah.ayahNumber, useArabicDigits: useArabicDigits)} • ص ${ArabicFormatters.formatInt(hit.ayah.page, useArabicDigits: useArabicDigits)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: primary,
                                      ),
                                    ),
                                  ),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                ),
                              ),
                            const SizedBox(height: 10),
                          ],
                          if ((_scope == _SearchScope.all ||
                                  _scope == _SearchScope.library) &&
                              libraryHits.isNotEmpty) ...[
                            _SectionHeading(
                              icon: Icons.auto_stories_rounded,
                              title: 'المكتبة العلمية والمتون والأحاديث',
                              count: libraryHits.length,
                              useArabicDigits: useArabicDigits,
                              primary: primary,
                            ),
                            for (final hit in libraryHits)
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
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                ),
                              ),
                            const SizedBox(height: 10),
                          ],
                          if ((_scope == _SearchScope.all ||
                                  _scope == _SearchScope.adhkar) &&
                              adhkarHits.isNotEmpty) ...[
                            _SectionHeading(
                              icon: Icons.wb_sunny_outlined,
                              title: 'الأذكار وحصن المسلم',
                              count: adhkarHits.length,
                              useArabicDigits: useArabicDigits,
                              primary: primary,
                            ),
                            for (final hit in adhkarHits)
                              Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  onTap: () => context.push(
                                    '/adhkar/read/${hit.category.id}',
                                  ),
                                  title: Text(
                                    hit.category.title,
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
                                      hit.item.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                ),
                              ),
                          ],
                        ],
                      )),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySuggestions(Color primary, Color secondaryText) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: AppColors.gold, size: 21),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'بحث فوري موحّد بدون إنترنت',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'اكتب أي كلمة بدون تشكيل للبحث الفوري في آيات القرآن الكريم (6236 آية)، أذكار وحصن المسلم (132 باباً)، والمتون العلمية والأحاديث النووية والقدسية.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'جرّب البحث السريع:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _quickSuggestions)
                      ActionChip(
                        onPressed: () => _applySuggestion(s),
                        avatar: Icon(
                          Icons.search_rounded,
                          size: 15,
                          color: primary,
                        ),
                        label: Text(
                          s,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.count,
    required this.useArabicDigits,
    required this.primary,
  });

  final IconData icon;
  final String title;
  final int count;
  final bool useArabicDigits;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          Text(
            '${ArabicFormatters.formatInt(count, useArabicDigits: useArabicDigits)} نتيجة',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}
