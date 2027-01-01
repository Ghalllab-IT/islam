import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/app_haptics.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/adhkar/presentation/widgets/dhikr_image_card_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// قارئ الأذكار التفاعلي (مستوحى من الصورة 2 بالكامل مجاناً بدون أقفال أو إعلانات):
/// - تبديل الأذكار الكاملة / المختصرة
/// - إظهار / إخفاء الدليل وتخريج الحديث
/// - التصفح بطاقة ببطاقة (مع عدّاد دائري كبير) أو التصفح الرأسي
/// - نسخ بالتشكيل أو بدونه + مشاركة نص أو بطاقة مصوّرة + إضافة ذكر خاص
class AdhkarReaderScreen extends ConsumerStatefulWidget {
  const AdhkarReaderScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  ConsumerState<AdhkarReaderScreen> createState() => _AdhkarReaderScreenState();
}

class _AdhkarReaderScreenState extends ConsumerState<AdhkarReaderScreen> {
  final PageController _pageController = PageController();
  final Map<String, int> _counts = <String, int>{};
  int _currentIndex = 0;
  bool _celebratedCompletion = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTapDhikr(
    List<DhikrItem> items,
    int index,
    DhikrCategory category,
    AdhkarPreferences prefs,
  ) {
    final item = items[index];
    final current = _counts[item.id] ?? 0;
    if (current >= item.repeatCount) return;

    final next = current + 1;
    setState(() => _counts[item.id] = next);
    ref.read(dailyAdhkarProgressProvider.notifier).recordTap();

    final completedItem = next >= item.repeatCount;
    if (prefs.hapticEnabled) {
      if (completedItem) {
        AppHaptics.complete();
      } else {
        AppHaptics.tick();
      }
    }

    // التحقق من إتمام كامل القسم
    final allDone = items.every((i) => (_counts[i.id] ?? 0) >= i.repeatCount);
    if (allDone && !_celebratedCompletion) {
      _celebratedCompletion = true;
      ref
          .read(dailyAdhkarProgressProvider.notifier)
          .markCategoryCompleted(category.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).adhkarCompletedMsg),
          ),
        );
      }
    } else if (completedItem &&
        prefs.viewMode == AdhkarViewMode.cards &&
        index < items.length - 1) {
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        if (mounted && _pageController.hasClients) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  void _resetAll() {
    setState(() {
      _counts.clear();
      _currentIndex = 0;
      _celebratedCompletion = false;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  Future<void> _showAddCustomDialog(String categoryId) async {
    final textCtrl = TextEditingController();
    final evidenceCtrl = TextEditingController();
    int repeat = 1;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(AppLocalizations.of(context).adhkarAddCustom),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نص الذكر أو الدعاء',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: evidenceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الفضل أو الملاحظة (اختياري)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'عدد التكرار:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed:
                          repeat > 1 ? () => setLocal(() => repeat--) : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Text(
                      '$repeat',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      onPressed: () => setLocal(() => repeat++),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(AppLocalizations.of(context).close),
            ),
            FilledButton(
              onPressed: () async {
                if (textCtrl.text.trim().isEmpty) return;
                await ref.read(customAdhkarProvider.notifier).addCustomDhikr(
                      categoryId: categoryId,
                      text: textCtrl.text,
                      repeatCount: repeat,
                      evidence: evidenceCtrl.text,
                    );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text(AppLocalizations.of(context).save),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
    evidenceCtrl.dispose();
  }

  void _showCopyShareSheet(DhikrCategory category, DhikrItem item) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(l10n.copyWithTashkeel),
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: item.formattedWithTashkeel(category.title)),
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${l10n.copiedSuccess} (بالتشكيل)')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.text_fields_rounded),
              title: Text(l10n.copyWithoutTashkeel),
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text: item.formattedWithoutTashkeel(category.title),
                  ),
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${l10n.copiedSuccess} (بدون تشكيل)'),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(l10n.shareAsText),
              onTap: () {
                Navigator.of(ctx).pop();
                SharePlus.instance.share(
                  ShareParams(
                    text: item.formattedWithTashkeel(category.title),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.shareAsImageCard),
              onTap: () {
                Navigator.of(ctx).pop();
                showDhikrImageCardSheet(
                  context: context,
                  categoryTitle: category.title,
                  item: item,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showReaderOptionsSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final prefs = ref.watch(adhkarPrefsProvider);
          final notifier = ref.read(adhkarPrefsProvider.notifier);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'خيارات عرض الأذكار',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AdhkarViewMode>(
                    segments: [
                      ButtonSegment(
                        value: AdhkarViewMode.cards,
                        label: Text(l10n.adhkarCardsView),
                        icon: const Icon(Icons.style_outlined, size: 17),
                      ),
                      ButtonSegment(
                        value: AdhkarViewMode.verticalList,
                        label: Text(l10n.adhkarVerticalView),
                        icon: const Icon(Icons.view_agenda_outlined, size: 17),
                      ),
                    ],
                    selected: {prefs.viewMode},
                    onSelectionChanged: (v) => notifier.setViewMode(v.first),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      l10n.fontSizeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    Text(
                      '${prefs.fontSize.round()}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: prefs.fontSize,
                  min: 16,
                  max: 30,
                  divisions: 14,
                  onChanged: notifier.setFontSize,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'اهتزاز لطيف عند التسبيح والعدّ',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: prefs.hapticEnabled,
                  onChanged: (_) => notifier.toggleHaptic(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bundleAsync = ref.watch(adhkarBundleProvider);
    final prefs = ref.watch(adhkarPrefsProvider);
    final customMap = ref.watch(customAdhkarProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return bundleAsync.when(
      loading: () => Scaffold(
        body: Center(child: CircularProgressIndicator(color: primary)),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('تعذّر تحميل الذكر: $err')),
      ),
      data: (bundle) {
        final category = bundle.findCategoryById(widget.categoryId);
        if (category == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.adhkarTitle)),
            body: const Center(child: Text('القسم غير متوفر')),
          );
        }

        final baseItems = category.itemsForMode(concise: prefs.conciseMode);
        final customItems = customMap[category.id] ?? const [];
        final items = [...baseItems, ...customItems];
        final safeIndex = _currentIndex.clamp(0, items.length - 1);
        final activeItem = items[safeIndex];
        final completedItemsCount = items
            .where((i) => (_counts[i.id] ?? 0) >= i.repeatCount)
            .length;
        final totalRatio =
            items.isEmpty ? 0.0 : completedItemsCount / items.length;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              category.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: l10n.adhkarAddCustom,
                onPressed: () => _showAddCustomDialog(category.id),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
              IconButton(
                tooltip: prefs.viewMode == AdhkarViewMode.cards
                    ? l10n.adhkarVerticalView
                    : l10n.adhkarCardsView,
                onPressed: () => ref
                    .read(adhkarPrefsProvider.notifier)
                    .setViewMode(
                      prefs.viewMode == AdhkarViewMode.cards
                          ? AdhkarViewMode.verticalList
                          : AdhkarViewMode.cards,
                    ),
                icon: Icon(
                  prefs.viewMode == AdhkarViewMode.cards
                      ? Icons.view_agenda_outlined
                      : Icons.style_outlined,
                ),
              ),
              IconButton(
                tooltip: 'خيارات العرض',
                onPressed: _showReaderOptionsSheet,
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          body: Column(
            children: [
              // شريط التقدم الكلي في أعلى الصفحة
              LinearProgressIndicator(
                value: totalRatio,
                minHeight: 4,
                backgroundColor: primary.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation(primary),
              ),

              // مبدّل الأذكار الكاملة / المختصرة (كما في الصورة 2)
              if (category.supportsConciseMode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(l10n.adhkarFullMode),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(l10n.adhkarConciseMode),
                        ),
                      ],
                      selected: {prefs.conciseMode},
                      onSelectionChanged: (v) {
                        ref
                            .read(adhkarPrefsProvider.notifier)
                            .setConciseMode(v.first);
                        setState(() => _currentIndex = 0);
                        if (_pageController.hasClients) {
                          _pageController.jumpToPage(0);
                        }
                      },
                    ),
                  ),
                ),

              // المحتوى الرئيسي: بطاقة ببطاقة مع عدّاد دائري OR قائمة رأسية
              Expanded(
                child: prefs.viewMode == AdhkarViewMode.cards
                    ? Column(
                        children: [
                          Expanded(
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: items.length,
                              onPageChanged: (idx) =>
                                  setState(() => _currentIndex = idx),
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return _DhikrCardPage(
                                  item: item,
                                  prefs: prefs,
                                  isDark: isDark,
                                  primary: primary,
                                  onToggleEvidence: () => ref
                                      .read(adhkarPrefsProvider.notifier)
                                      .toggleShowEvidence(),
                                  onDeleteCustom: item.isCustom
                                      ? () => ref
                                          .read(customAdhkarProvider.notifier)
                                          .deleteCustomDhikr(
                                            category.id,
                                            item.id,
                                          )
                                      : null,
                                );
                              },
                            ),
                          ),

                          // لوحة العدّاد الدائري المركزي + أدوات المشاركة والنسخ (مستوحاة من الصورة 2 بدون إعلانات)
                          _CardCounterDock(
                            item: activeItem,
                            currentCount: _counts[activeItem.id] ?? 0,
                            currentPosition: safeIndex + 1,
                            totalItems: items.length,
                            useArabicDigits: useArabicDigits,
                            primary: primary,
                            isDark: isDark,
                            onTapCounter: () => _onTapDhikr(
                              items,
                              safeIndex,
                              category,
                              prefs,
                            ),
                            onShareCopy: () =>
                                _showCopyShareSheet(category, activeItem),
                            onReset: _resetAll,
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final count = _counts[item.id] ?? 0;
                          final isDone = count >= item.repeatCount;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    item.text,
                                    textAlign: TextAlign.justify,
                                    style: TextStyle(
                                      fontFamily: 'AmiriQuran',
                                      fontSize: prefs.fontSize + 2,
                                      height: 2.0,
                                    ),
                                  ),
                                  if (prefs.showEvidence &&
                                      item.evidence.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: primary.withValues(
                                          alpha: isDark ? 0.14 : 0.07,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        item.evidence,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          height: 1.6,
                                          color: isDark
                                              ? AppColors.darkTextSecondary
                                              : AppColors.lightTextSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.icon(
                                          onPressed: isDone
                                              ? null
                                              : () => _onTapDhikr(
                                                    items,
                                                    index,
                                                    category,
                                                    prefs,
                                                  ),
                                          style: FilledButton.styleFrom(
                                            minimumSize:
                                                const Size.fromHeight(44),
                                            backgroundColor: isDone
                                                ? AppColors.emerald
                                                : primary,
                                          ),
                                          icon: Icon(
                                            isDone
                                                ? Icons.check_circle_rounded
                                                : Icons.touch_app_rounded,
                                            size: 18,
                                          ),
                                          label: Text(
                                            isDone
                                                ? 'تم الذكر'
                                                : '${ArabicFormatters.formatInt(count, useArabicDigits: useArabicDigits)} / ${ArabicFormatters.formatInt(item.repeatCount, useArabicDigits: useArabicDigits)}',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.outlined(
                                        onPressed: () =>
                                            _showCopyShareSheet(category, item),
                                        icon: const Icon(
                                          Icons.share_outlined,
                                          size: 20,
                                        ),
                                      ),
                                      if (item.isCustom)
                                        IconButton(
                                          onPressed: () => ref
                                              .read(
                                                customAdhkarProvider.notifier,
                                              )
                                              .deleteCustomDhikr(
                                                category.id,
                                                item.id,
                                              ),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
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
}

class _DhikrCardPage extends StatelessWidget {
  const _DhikrCardPage({
    required this.item,
    required this.prefs,
    required this.isDark,
    required this.primary,
    required this.onToggleEvidence,
    this.onDeleteCustom,
  });

  final DhikrItem item;
  final AdhkarPreferences prefs;
  final bool isDark;
  final Color primary;
  final VoidCallback onToggleEvidence;
  final VoidCallback? onDeleteCustom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SelectableText(
                item.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: prefs.fontSize + 3,
                  height: 2.05,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: onToggleEvidence,
                icon: Icon(
                  prefs.showEvidence
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: primary,
                ),
                label: Text(
                  prefs.showEvidence
                      ? l10n.adhkarHideEvidence
                      : l10n.adhkarShowEvidence,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
              const Spacer(),
              if (onDeleteCustom != null)
                TextButton.icon(
                  onPressed: onDeleteCustom,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('حذف'),
                ),
            ],
          ),
          if (prefs.showEvidence && item.evidence.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: primary.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                item.evidence,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.75,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CardCounterDock extends StatelessWidget {
  const _CardCounterDock({
    required this.item,
    required this.currentCount,
    required this.currentPosition,
    required this.totalItems,
    required this.useArabicDigits,
    required this.primary,
    required this.isDark,
    required this.onTapCounter,
    required this.onShareCopy,
    required this.onReset,
  });

  final DhikrItem item;
  final int currentCount;
  final int currentPosition;
  final int totalItems;
  final bool useArabicDigits;
  final Color primary;
  final bool isDark;
  final VoidCallback onTapCounter;
  final VoidCallback onShareCopy;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDone = currentCount >= item.repeatCount;
    final progress = (currentCount / item.repeatCount).clamp(0.0, 1.0);
    final countStr = ArabicFormatters.formatInt(
      currentCount,
      useArabicDigits: useArabicDigits,
    );
    final repeatStr = ArabicFormatters.formatInt(
      item.repeatCount,
      useArabicDigits: useArabicDigits,
    );
    final posStr =
        '${ArabicFormatters.formatInt(currentPosition, useArabicDigits: useArabicDigits)}/${ArabicFormatters.formatInt(totalItems, useArabicDigits: useArabicDigits)}';

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // شريط البيانات العلوي (عدد مرات الذكر • العدّاد الحالي • إجمالي الأذكار) فوق منطقة الضغط حتى لا تغطيه اليد
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        l10n.adhkarRepeatCount,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        repeatStr,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // بطاقة الرقم الحالي بارزة وواضحة فوق زر الضغط
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minWidth: 84),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isDone
                        ? AppColors.gold.withValues(alpha: isDark ? 0.24 : 0.16)
                        : primary.withValues(alpha: isDark ? 0.22 : 0.11),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDone
                          ? AppColors.gold
                          : primary.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    countStr,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: isDone ? AppColors.gold : primary,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                Expanded(
                  child: Column(
                    children: [
                      Text(
                        l10n.adhkarTotalProgress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        posStr,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // منطقة الضغط السفلية المريحة للإبهام مع زري النسخ والإعادة على الجانبين
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onShareCopy,
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text(
                      'نسخ ومشاركة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: onTapCounter,
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 84,
                          height: 84,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 6,
                            backgroundColor: primary.withValues(alpha: 0.16),
                            valueColor: AlwaysStoppedAnimation(
                              isDone ? AppColors.gold : primary,
                            ),
                            strokeCap: StrokeCap.round,
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDone
                                ? primary
                                : primary.withValues(alpha: isDark ? 0.26 : 0.14),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isDone
                                ? Icons.check_rounded
                                : Icons.touch_app_rounded,
                            size: 32,
                            color: isDone
                                ? (isDark ? AppColors.navyDeep : Colors.white)
                                : primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      l10n.tasbihReset,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
