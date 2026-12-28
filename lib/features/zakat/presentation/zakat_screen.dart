import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/zakat/domain/zakat_calculator.dart';
import 'package:islam/features/zakat/presentation/zakat_provider.dart';
import 'package:islam/l10n/app_localizations.dart';
import 'package:share_plus/share_plus.dart';

/// حاسبة الزكاة الشاملة (مال + ذهب 24/21/18 + فضة + عروض تجارة وديون) 100% محلياً
class ZakatScreen extends ConsumerStatefulWidget {
  const ZakatScreen({super.key});

  @override
  ConsumerState<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends ConsumerState<ZakatScreen> {
  final _cashCtrl = TextEditingController();
  final _gold24Ctrl = TextEditingController();
  final _gold21Ctrl = TextEditingController();
  final _gold18Ctrl = TextEditingController();
  final _silverCtrl = TextEditingController();
  final _tradeCtrl = TextEditingController();
  final _receivablesCtrl = TextEditingController();
  final _debtsCtrl = TextEditingController();
  late final TextEditingController _goldPriceCtrl;
  late final TextEditingController _silverPriceCtrl;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(zakatPrefsProvider);
    _goldPriceCtrl = TextEditingController(
      text: _cleanNum(prefs.gold24GramPrice),
    );
    _silverPriceCtrl = TextEditingController(
      text: _cleanNum(prefs.silverGramPrice),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _cashCtrl,
      _gold24Ctrl,
      _gold21Ctrl,
      _gold18Ctrl,
      _silverCtrl,
      _tradeCtrl,
      _receivablesCtrl,
      _debtsCtrl,
      _goldPriceCtrl,
      _silverPriceCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _cleanNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  static double _parse(TextEditingController c) {
    final normalized = c.text
        .trim()
        .replaceAll(',', '')
        .replaceAll('،', '')
        .replaceAll('٠', '0')
        .replaceAll('١', '1')
        .replaceAll('٢', '2')
        .replaceAll('٣', '3')
        .replaceAll('٤', '4')
        .replaceAll('٥', '5')
        .replaceAll('٦', '6')
        .replaceAll('٧', '7')
        .replaceAll('٨', '8')
        .replaceAll('٩', '9');
    return double.tryParse(normalized) ?? 0.0;
  }

  void _resetInputs() {
    for (final c in [
      _cashCtrl,
      _gold24Ctrl,
      _gold21Ctrl,
      _gold18Ctrl,
      _silverCtrl,
      _tradeCtrl,
      _receivablesCtrl,
      _debtsCtrl,
    ]) {
      c.clear();
    }
    setState(() {});
  }

  String _formatMoney(double amount, ZakatCurrency currency, bool arabicDigits) {
    final formatted = NumberFormat('#,##0.##', 'en_US').format(amount);
    return '${ArabicFormatters.formatDigits(formatted, useArabicDigits: arabicDigits)} ${currency.symbol}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(zakatPrefsProvider);
    final calc = ref.watch(zakatCalculatorProvider);
    final useArabicDigits = ref.watch(settingsProvider).useArabicDigits;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final result = calc.calculate(
      ZakatInput(
        cashAndSavings: _parse(_cashCtrl),
        gold24Grams: _parse(_gold24Ctrl),
        gold21Grams: _parse(_gold21Ctrl),
        gold18Grams: _parse(_gold18Ctrl),
        silverGrams: _parse(_silverCtrl),
        tradeGoodsValue: _parse(_tradeCtrl),
        receivableDebts: _parse(_receivablesCtrl),
        owedDebts: _parse(_debtsCtrl),
        gold24GramPrice: prefs.gold24GramPrice,
        silverGramPrice: prefs.silverGramPrice,
        nisabBasis: prefs.nisabBasis,
      ),
    );

    final netStr = _formatMoney(
      result.netZakatableAmount,
      prefs.currency,
      useArabicDigits,
    );
    final nisabStr = _formatMoney(
      result.nisabThreshold,
      prefs.currency,
      useArabicDigits,
    );
    final dueStr = _formatMoney(
      result.zakatDueAmount,
      prefs.currency,
      useArabicDigits,
    );

    String buildSummaryText() => [
          '🕌 ملخص حساب الزكاة — تطبيق ${AppBranding.appNameAr}',
          '• معيار النصاب: ${prefs.nisabBasis.arabicLabel} ($nisabStr)',
          '• صافي المال الخاضع للزكاة: $netStr',
          if (result.pureGold24EquivalentGrams > 0)
            '• مكافئ الذهب الخالص (عيار 24): ${result.pureGold24EquivalentGrams.toStringAsFixed(1)} جم',
          '• الحكم: ${result.isZakatDue ? l10n.zakatEligible : l10n.zakatNotEligible}',
          if (result.isZakatDue) '• ${l10n.zakatDueLabel}: $dueStr',
        ].join('\n');

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.zakatTitle),
        actions: [
          IconButton(
            tooltip: 'تصفير الحقول',
            onPressed: _resetInputs,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          // 1. بطاقة النتيجة الفورية
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: result.isZakatDue
                    ? const [
                        Color(0xFF0A4D40),
                        Color(0xFF0D6E5B),
                        Color(0xFF13314A),
                      ]
                    : [
                        isDark ? AppColors.darkCard : const Color(0xFF223645),
                        isDark
                            ? AppColors.navySurfaceElevated
                            : const Color(0xFF162531),
                      ],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (result.isZakatDue
                            ? AppColors.goldDark
                            : Colors.white)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    result.isZakatDue
                        ? l10n.zakatEligible
                        : l10n.zakatNotEligible,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          result.isZakatDue ? AppColors.goldDark : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.zakatDueLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    dueStr,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ResultMiniStat(
                        label: 'صافي المال',
                        value: netStr,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ResultMiniStat(
                        label: 'قيمة النصاب',
                        value: nisabStr,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: buildSummaryText()),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.copiedSuccess)),
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('نسخ الملخص'),
                    ),
                    TextButton.icon(
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(text: buildSummaryText()),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.goldDark,
                      ),
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('مشاركة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. العملة وسعر الجرام المحلي ومعيار النصاب
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.currency_exchange_rounded,
                          color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'العملة وسعر الذهب والفضة المحلي',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in ZakatCurrency.values)
                        ChoiceChip(
                          label: Text('${c.arabicName} (${c.symbol})'),
                          selected: prefs.currency == c,
                          onSelected: (_) async {
                            await ref
                                .read(zakatPrefsProvider.notifier)
                                .setCurrency(c);
                            _goldPriceCtrl.text =
                                _cleanNum(c.defaultGold24Price);
                            _silverPriceCtrl.text =
                                _cleanNum(c.defaultSilverPrice);
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _NumField(
                          controller: _goldPriceCtrl,
                          label: 'سعر جرام الذهب (24)',
                          suffix: prefs.currency.symbol,
                          onChanged: (_) => ref
                              .read(zakatPrefsProvider.notifier)
                              .setGoldPrice(_parse(_goldPriceCtrl)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _NumField(
                          controller: _silverPriceCtrl,
                          label: 'سعر جرام الفضة',
                          suffix: prefs.currency.symbol,
                          onChanged: (_) => ref
                              .read(zakatPrefsProvider.notifier)
                              .setSilverPrice(_parse(_silverPriceCtrl)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ZakatNisabBasis>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ZakatNisabBasis.gold85g,
                          label: Text('نصاب الذهب (85 جم)'),
                        ),
                        ButtonSegment(
                          value: ZakatNisabBasis.silver595g,
                          label: Text('نصاب الفضة (595 جم)'),
                        ),
                      ],
                      selected: {prefs.nisabBasis},
                      onSelectionChanged: (v) => ref
                          .read(zakatPrefsProvider.notifier)
                          .setNisabBasis(v.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. المال والمدّخرات
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_balance_wallet_rounded,
                          color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'النقد والمدّخرات البنكية',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _NumField(
                    controller: _cashCtrl,
                    label: 'إجمالي النقد والرصيد البنكي الذي حال عليه الحول',
                    suffix: prefs.currency.symbol,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 4. الذهب (24 / 21 / 18) والفضة
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.diamond_outlined,
                          color: AppColors.gold, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'الذهب والفضة (بالجرام)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _NumField(
                          controller: _gold24Ctrl,
                          label: 'ذهب عيار 24',
                          suffix: 'جم',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _NumField(
                          controller: _gold21Ctrl,
                          label: 'ذهب عيار 21',
                          suffix: 'جم',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _NumField(
                          controller: _gold18Ctrl,
                          label: 'ذهب عيار 18',
                          suffix: 'جم',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _NumField(
                          controller: _silverCtrl,
                          label: 'الفضة',
                          suffix: 'جم',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 5. عروض التجارة والديون
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storefront_rounded, color: primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'عروض التجارة والديون',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _NumField(
                    controller: _tradeCtrl,
                    label: 'قيمة بضائع التجارة المعدّة للبيع',
                    suffix: prefs.currency.symbol,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  _NumField(
                    controller: _receivablesCtrl,
                    label: 'ديون لك عند الآخرين (مرجوّة السداد)',
                    suffix: prefs.currency.symbol,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  _NumField(
                    controller: _debtsCtrl,
                    label: 'ديون حالّة عليك (تُخصم من الوعاء)',
                    suffix: prefs.currency.symbol,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 6. نبذة فقهية ميسّرة
          Card(
            color: primary.withValues(alpha: isDark ? 0.12 : 0.06),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ضوابط ميسّرة للزكاة',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• تجب الزكاة إذا بلغ المال النصاب (85 جم ذهب عيار 24 أو 595 جم فضة) وحال عليه حولٌ هجريٌ كامل.\n'
                    '• المقدار الواجب هو ربع العشر (2.5% — أي قسمة صافي المال على 40).\n'
                    '• تأكد من تحديث سعر جرام الذهب حسب سعر السوق المحلي في بلدك يوم إخراج الزكاة.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: secondaryText,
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

class _ResultMiniStat extends StatelessWidget {
  const _ResultMiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.controller,
    required this.label,
    required this.suffix,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
