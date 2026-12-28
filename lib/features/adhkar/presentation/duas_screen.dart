import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:islam/features/adhkar/presentation/adhkar_providers.dart';
import 'package:islam/features/adhkar/presentation/widgets/dhikr_image_card_sheet.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// شاشة الأدعية المأثورة: أدعية قرآنية + أدعية الأنبياء + أدعية نبوية + أدعيتي الخاصة
class DuasScreen extends ConsumerStatefulWidget {
  const DuasScreen({super.key});

  @override
  ConsumerState<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends ConsumerState<DuasScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showAddDuaDialog() async {
    final textCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).duasAddMine),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'اكتب دعاءك هنا',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة أو عنوان (اختياري)',
                  border: OutlineInputBorder(),
                ),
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
              await ref
                  .read(personalDuasProvider.notifier)
                  .addDua(textCtrl.text, note: noteCtrl.text);
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                _tabController.animateTo(3);
              }
            },
            child: Text(AppLocalizations.of(context).save),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final bundleAsync = ref.watch(adhkarBundleProvider);
    final myDuas = ref.watch(personalDuasProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.duasTitle),
        bottom: TabBar(
          controller: _tabController,
          labelColor: primary,
          indicatorColor: primary,
          labelStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
          tabs: [
            Tab(text: l10n.duasTabQuranic),
            Tab(text: l10n.duasTabProphets),
            Tab(text: l10n.duasTabProphetic),
            Tab(text: l10n.duasTabMine),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDuaDialog,
        backgroundColor: primary,
        foregroundColor: isDark ? AppColors.navyDeep : Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.duasAddMine),
      ),
      body: bundleAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: primary)),
        error: (err, _) => Center(child: Text('تعذّر التحميل: $err')),
        data: (bundle) {
          return TabBarView(
            controller: _tabController,
            children: [
              _DuaListView(
                categoryTitle: 'أدعية قرآنية',
                items: bundle.quranicDuas,
              ),
              _DuaListView(
                categoryTitle: 'أدعية الأنبياء',
                items: bundle.prophetsDuas,
              ),
              _DuaListView(
                categoryTitle: 'أدعية نبوية جامعة',
                items: bundle.propheticDuas,
              ),
              myDuas.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          'احفظ أدعيتك الخاصة هنا بالضغط على زر «${l10n.duasAddMine}» بالأسفل.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                    )
                  : _DuaListView(
                      categoryTitle: 'أدعيتي الخاصة',
                      items: myDuas,
                      onDelete: (id) =>
                          ref.read(personalDuasProvider.notifier).deleteDua(id),
                    ),
            ],
          );
        },
      ),
    );
  }
}

class _DuaListView extends StatelessWidget {
  const _DuaListView({
    required this.categoryTitle,
    required this.items,
    this.onDelete,
  });

  final String categoryTitle;
  final List<DhikrItem> items;
  final ValueChanged<String>? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final dua = items[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(
                  dua.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 21,
                    height: 2.0,
                  ),
                ),
                if (dua.evidence.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    dua.evidence,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: l10n.copyWithTashkeel,
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(
                            text: dua.formattedWithTashkeel(categoryTitle),
                          ),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.copiedSuccess)),
                        );
                      },
                      icon: Icon(Icons.copy_rounded, size: 20, color: primary),
                    ),
                    IconButton(
                      tooltip: l10n.copyWithoutTashkeel,
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(
                            text: dua.formattedWithoutTashkeel(categoryTitle),
                          ),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('${l10n.copiedSuccess} (بدون تشكيل)'),
                          ),
                        );
                      },
                      icon: Icon(
                        Icons.text_fields_rounded,
                        size: 20,
                        color: primary,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.shareAsText,
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(
                          text: dua.formattedWithTashkeel(categoryTitle),
                        ),
                      ),
                      icon:
                          Icon(Icons.share_outlined, size: 20, color: primary),
                    ),
                    IconButton(
                      tooltip: l10n.shareAsImageCard,
                      onPressed: () => showDhikrImageCardSheet(
                        context: context,
                        categoryTitle: categoryTitle,
                        item: dua,
                      ),
                      icon:
                          Icon(Icons.image_outlined, size: 20, color: primary),
                    ),
                    if (onDelete != null)
                      IconButton(
                        tooltip: 'حذف',
                        onPressed: () => onDelete!(dua.id),
                        icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
