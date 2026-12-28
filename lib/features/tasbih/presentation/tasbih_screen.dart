import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/tasbih/domain/tasbih_models.dart';
import 'package:islam/features/tasbih/presentation/tasbih_provider.dart';
import 'package:islam/features/tasbih/presentation/widgets/animated_tasbih_beads.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة السبحة الإلكترونية التفاعلية (مستوحاة من الصورة 3 بهوية «إسلام» الهادئة بدون إعلانات أو أقفال)
class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});

  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends ConsumerState<TasbihScreen> {
  bool _showVirtue = true;

  Future<void> _onTapTasbih() async {
    final next = await ref.read(tasbihProvider.notifier).increment();
    if (next.hapticEnabled) {
      if (next.justHitTarget) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    }
    if (next.justHitTarget && mounted) {
      final targetStr = ArabicFormatters.formatInt(
        next.activeItem.target,
        useArabicDigits: ref.read(settingsProvider).useArabicDigits,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('ما شاء الله! أتممت $targetStr تسبيحة — تقبّل الله منك'),
          ),
        );
    }
  }

  void _showBeadThemePicker(TasbihBeadTheme current) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'اختر لون خرزات السبحة',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final theme in TasbihBeadTheme.values)
                  GestureDetector(
                    onTap: () {
                      ref.read(tasbihProvider.notifier).setBeadTheme(theme);
                      Navigator.of(ctx).pop();
                    },
                    child: Column(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              center: const Alignment(-0.35, -0.35),
                              colors: [
                                theme.highlight,
                                theme.mid,
                                theme.shadow,
                              ],
                            ),
                            border: current == theme
                                ? Border.all(
                                    color: AppColors.gold,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: current == theme
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          theme.arabicName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPresetsSheet(TasbihState state) {
    final l10n = AppLocalizations.of(context);
    final useArabicDigits = ref.read(settingsProvider).useArabicDigits;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (ctx, controller) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Row(
                  children: [
                    const Text(
                      'اختر الذكر أو أضف تسبيحاً',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _showAddCustomTasbihDialog();
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l10n.tasbihAddCustom),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: state.items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final item = state.items[idx];
                    final selected = item.id == state.selectedId;
                    return ListTile(
                      onTap: () {
                        ref.read(tasbihProvider.notifier).selectItem(item.id);
                        Navigator.of(ctx).pop();
                      },
                      title: Text(
                        item.text,
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: selected ? primary : null,
                        ),
                      ),
                      subtitle: Text(
                        item.target == 0
                            ? 'عدّاد مفتوح'
                            : '${l10n.tasbihTargetLabel}: ${ArabicFormatters.formatInt(item.target, useArabicDigits: useArabicDigits)}',
                      ),
                      trailing: item.isCustom
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () {
                                ref
                                    .read(tasbihProvider.notifier)
                                    .deleteCustomItem(item.id);
                                Navigator.of(ctx).pop();
                              },
                            )
                          : (selected
                              ? Icon(Icons.check_circle_rounded, color: primary)
                              : null),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddCustomTasbihDialog() async {
    final textCtrl = TextEditingController();
    final virtueCtrl = TextEditingController();
    int target = 33;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(AppLocalizations.of(context).tasbihAddCustom),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: textCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'نص التسبيح',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: virtueCtrl,
                  decoration: const InputDecoration(
                    labelText: 'فضل الذكر أو ملاحظة (اختياري)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final preset in [33, 100, 1000, 0])
                      ChoiceChip(
                        label: Text(preset == 0 ? 'مفتوح' : '$preset'),
                        selected: target == preset,
                        onSelected: (_) => setLocal(() => target = preset),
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
                await ref.read(tasbihProvider.notifier).addCustomItem(
                      text: textCtrl.text,
                      target: target,
                      virtue: virtueCtrl.text,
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
    virtueCtrl.dispose();
  }

  Future<void> _confirmReset(int currentCount) async {
    if (currentCount <= 5) {
      await ref.read(tasbihProvider.notifier).resetCurrent();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تصفير العدّاد الحالي'),
        content: const Text(
          'سيتم تصفير العدّاد الحالي فقط، مع الاحتفاظ بمجموع تسبيحك اليومي والكلي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(context).close),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppLocalizations.of(context).tasbihReset),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(tasbihProvider.notifier).resetCurrent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(tasbihProvider);
    final notifier = ref.read(tasbihProvider.notifier);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final active = state.activeItem;

    final countStr = ArabicFormatters.formatInt(
      state.currentCount,
      useArabicDigits: useArabicDigits,
    );
    final targetStr = active.target > 0
        ? ArabicFormatters.formatInt(
            active.target,
            useArabicDigits: useArabicDigits,
          )
        : '∞';
    final todayStr = ArabicFormatters.formatInt(
      state.todayTotal,
      useArabicDigits: useArabicDigits,
    );
    final lifetimeStr = ArabicFormatters.formatInt(
      state.lifetimeTotal,
      useArabicDigits: useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tasbihTitle),
        actions: [
          IconButton(
            tooltip: state.hapticEnabled ? 'إيقاف الاهتزاز' : 'تفعيل الاهتزاز',
            onPressed: notifier.toggleHaptic,
            icon: Icon(
              state.hapticEnabled
                  ? Icons.vibration_rounded
                  : Icons.smartphone_outlined,
              color: state.hapticEnabled ? primary : null,
            ),
          ),
          IconButton(
            tooltip: 'قائمة التسابيح',
            onPressed: () => _showPresetsSheet(state),
            icon: const Icon(Icons.format_list_bulleted_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط التحكم العلوي: لون الخرز + تبديل (السبحة | العدّاد)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showBeadThemePicker(state.beadTheme),
                  child: Tooltip(
                    message: 'تغيير لون الخرز',
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.35, -0.35),
                          colors: [
                            state.beadTheme.highlight,
                            state.beadTheme.mid,
                            state.beadTheme.shadow,
                          ],
                        ),
                        border: Border.all(
                          color: AppColors.gold,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SegmentedButton<TasbihMode>(
                    segments: [
                      ButtonSegment(
                        value: TasbihMode.beads,
                        label: Text(l10n.tasbihModeBeads),
                        icon: const Icon(Icons.grain_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: TasbihMode.counter,
                        label: Text(l10n.tasbihModeCounter),
                        icon: const Icon(
                          Icons.radio_button_checked_rounded,
                          size: 17,
                        ),
                      ),
                    ],
                    selected: {state.mode},
                    onSelectionChanged: (v) => notifier.setMode(v.first),
                  ),
                ),
              ],
            ),
          ),

          // بطاقة الذكر الحالي وفضل الذكر (مستوحاة من الصورة 3)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: InkWell(
                onTap: () => _showPresetsSheet(state),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(
                    children: [
                      Text(
                        active.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 22,
                          height: 1.85,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => setState(() => _showVirtue = !_showVirtue),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.tasbihVirtue,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                              Icon(
                                _showVirtue
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showVirtue && active.virtue.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          active.virtue,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.6,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // منطقة التسبيح الرئيسية التفاعلية (خرزات متحركة OR عدّاد دائري كبير)
          Expanded(
            child: state.mode == TasbihMode.beads
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedTasbihBeads(
                          count: state.currentCount,
                          theme: state.beadTheme,
                          onAdvance: _onTapTasbih,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اضغط أو اسحب الخرزات للتسبيح',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: GestureDetector(
                      onTap: _onTapTasbih,
                      child: SizedBox(
                        width: 210,
                        height: 210,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 210,
                              height: 210,
                              child: CircularProgressIndicator(
                                value: active.target > 0
                                    ? state.cycleProgress
                                    : 0.0,
                                strokeWidth: 11,
                                backgroundColor: primary.withValues(alpha: 0.14),
                                valueColor: AlwaysStoppedAnimation(primary),
                                strokeCap: StrokeCap.round,
                              ),
                            ),
                            Container(
                              width: 176,
                              height: 176,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    primary.withValues(alpha: isDark ? 0.28 : 0.16),
                                    primary.withValues(alpha: isDark ? 0.12 : 0.06),
                                  ],
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    countStr,
                                    style: TextStyle(
                                      fontSize: 48,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${l10n.tasbihTargetLabel}: $targetStr',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lightTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),

          // الشريط السفلي: العدّاد الحالي + زر الإعادة + إحصائيات اليوم والكلي
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                border: Border(
                  top: BorderSide(
                    color:
                        isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            '$countStr / $targetStr',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmReset(state.currentCount),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: AppColors.gold,
                          ),
                          label: Text(
                            l10n.tasbihReset,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _StatBadge(
                      label: l10n.tasbihTodayTotal,
                      value: todayStr,
                      isDark: isDark,
                      primary: primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _StatBadge(
                      label: l10n.tasbihLifetimeTotal,
                      value: lifetimeStr,
                      isDark: isDark,
                      primary: primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
    required this.isDark,
    required this.primary,
  });

  final String label;
  final String value;
  final bool isDark;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.navySurfaceElevated : AppColors.lightBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
