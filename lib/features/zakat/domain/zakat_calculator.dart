enum ZakatNisabBasis {
  gold85g('gold85g', 'نصاب الذهب (85 جم عيار 24)'),
  silver595g('silver595g', 'نصاب الفضة (595 جم — الأحوط للفقراء)');

  const ZakatNisabBasis(this.key, this.arabicLabel);
  final String key;
  final String arabicLabel;

  static ZakatNisabBasis fromKey(String? key) =>
      ZakatNisabBasis.values.firstWhere(
        (b) => b.key == key,
        orElse: () => ZakatNisabBasis.gold85g,
      );
}

enum ZakatCurrency {
  sar(
    code: 'SAR',
    symbol: 'ر.س',
    arabicName: 'ريال سعودي',
    defaultGold24Price: 340.0,
    defaultSilverPrice: 4.0,
  ),
  yer(
    code: 'YER',
    symbol: 'ر.ي',
    arabicName: 'ريال يمني',
    defaultGold24Price: 48000.0,
    defaultSilverPrice: 550.0,
  ),
  usd(
    code: 'USD',
    symbol: '\$',
    arabicName: 'دولار أمريكي',
    defaultGold24Price: 90.0,
    defaultSilverPrice: 1.05,
  ),
  aed(
    code: 'AED',
    symbol: 'د.إ',
    arabicName: 'درهم إماراتي',
    defaultGold24Price: 332.0,
    defaultSilverPrice: 3.9,
  ),
  egp(
    code: 'EGP',
    symbol: 'ج.م',
    arabicName: 'جنيه مصري',
    defaultGold24Price: 4500.0,
    defaultSilverPrice: 52.0,
  ),
  kwd(
    code: 'KWD',
    symbol: 'د.ك',
    arabicName: 'دينار كويتي',
    defaultGold24Price: 28.0,
    defaultSilverPrice: 0.33,
  );

  const ZakatCurrency({
    required this.code,
    required this.symbol,
    required this.arabicName,
    required this.defaultGold24Price,
    required this.defaultSilverPrice,
  });

  final String code;
  final String symbol;
  final String arabicName;
  final double defaultGold24Price;
  final double defaultSilverPrice;

  static ZakatCurrency fromCode(String? code) =>
      ZakatCurrency.values.firstWhere(
        (c) => c.code == code,
        orElse: () => ZakatCurrency.sar,
      );
}

class ZakatInput {
  const ZakatInput({
    this.cashAndSavings = 0,
    this.gold24Grams = 0,
    this.gold21Grams = 0,
    this.gold18Grams = 0,
    this.silverGrams = 0,
    this.tradeGoodsValue = 0,
    this.receivableDebts = 0,
    this.owedDebts = 0,
    required this.gold24GramPrice,
    required this.silverGramPrice,
    this.nisabBasis = ZakatNisabBasis.gold85g,
  });

  final double cashAndSavings;
  final double gold24Grams;
  final double gold21Grams;
  final double gold18Grams;
  final double silverGrams;
  final double tradeGoodsValue;
  final double receivableDebts;
  final double owedDebts;
  final double gold24GramPrice;
  final double silverGramPrice;
  final ZakatNisabBasis nisabBasis;
}

class ZakatResult {
  const ZakatResult({
    required this.pureGold24EquivalentGrams,
    required this.goldValue,
    required this.silverValue,
    required this.totalAssets,
    required this.netZakatableAmount,
    required this.nisabThreshold,
    required this.isZakatDue,
    required this.zakatDueAmount,
  });

  final double pureGold24EquivalentGrams;
  final double goldValue;
  final double silverValue;
  final double totalAssets;
  final double netZakatableAmount;
  final double nisabThreshold;
  final bool isZakatDue;
  final double zakatDueAmount;
}

/// محرك حساب الزكاة الشرعي (نصاب 85 جم ذهب عيار 24 أو 595 جم فضة، بنسبة ربع العشر 2.5%)
class ZakatCalculator {
  const ZakatCalculator();

  static const double goldNisabGrams = 85.0;
  static const double silverNisabGrams = 595.0;
  static const double zakatRate = 0.025; // ربع العشر

  ZakatResult calculate(ZakatInput input) {
    final g24 = input.gold24Grams.clamp(0.0, double.infinity);
    final g21 = input.gold21Grams.clamp(0.0, double.infinity);
    final g18 = input.gold18Grams.clamp(0.0, double.infinity);
    final silver = input.silverGrams.clamp(0.0, double.infinity);

    final pureGoldGrams = g24 + (g21 * 21.0 / 24.0) + (g18 * 18.0 / 24.0);
    final goldPrice = input.gold24GramPrice.clamp(0.0, double.infinity);
    final silverPrice = input.silverGramPrice.clamp(0.0, double.infinity);

    final goldValue = pureGoldGrams * goldPrice;
    final silverValue = silver * silverPrice;
    final cash = input.cashAndSavings.clamp(0.0, double.infinity);
    final trade = input.tradeGoodsValue.clamp(0.0, double.infinity);
    final receivables = input.receivableDebts.clamp(0.0, double.infinity);
    final debts = input.owedDebts.clamp(0.0, double.infinity);

    final totalAssets = cash + goldValue + silverValue + trade + receivables;
    final net = (totalAssets - debts).clamp(0.0, double.infinity);

    final nisab = input.nisabBasis == ZakatNisabBasis.gold85g
        ? goldNisabGrams * goldPrice
        : silverNisabGrams * silverPrice;

    final eligible = nisab > 0 && net >= nisab;
    final due = eligible ? net * zakatRate : 0.0;

    return ZakatResult(
      pureGold24EquivalentGrams: pureGoldGrams,
      goldValue: goldValue,
      silverValue: silverValue,
      totalAssets: totalAssets,
      netZakatableAmount: net,
      nisabThreshold: nisab,
      isZakatDue: eligible,
      zakatDueAmount: due,
    );
  }
}
