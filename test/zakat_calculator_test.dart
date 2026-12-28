import 'package:flutter_test/flutter_test.dart';
import 'package:islam/features/zakat/domain/zakat_calculator.dart';

void main() {
  const calc = ZakatCalculator();

  group('ZakatCalculator Shariah Nisab & 2.5% calculation', () {
    test('calculates pure 24K equivalent from 21K/18K gold and checks 85g Nisab', () {
      // 96 جم عيار 21 = 84 جم عيار 24 (أقل من النصاب بـ 1 جم)
      final below = calc.calculate(
        const ZakatInput(
          gold21Grams: 96,
          gold24GramPrice: 300,
          silverGramPrice: 4,
          nisabBasis: ZakatNisabBasis.gold85g,
        ),
      );
      expect(below.pureGold24EquivalentGrams, closeTo(84.0, 0.01));
      expect(below.isZakatDue, isFalse);
      expect(below.zakatDueAmount, 0);

      // 80 جم عيار 24 + 8 جم عيار 18 (= 6 جم خالص) -> إجمالي 86 جم >= 85 جم
      final above = calc.calculate(
        const ZakatInput(
          gold24Grams: 80,
          gold18Grams: 8,
          gold24GramPrice: 300,
          silverGramPrice: 4,
          nisabBasis: ZakatNisabBasis.gold85g,
        ),
      );
      expect(above.pureGold24EquivalentGrams, closeTo(86.0, 0.01));
      expect(above.netZakatableAmount, closeTo(25800.0, 0.01));
      expect(above.isZakatDue, isTrue);
      expect(above.zakatDueAmount, closeTo(645.0, 0.01)); // 2.5%
    });

    test('handles cash, trade goods, receivables, owed debts, and silver Nisab', () {
      final res = calc.calculate(
        const ZakatInput(
          cashAndSavings: 40000,
          tradeGoodsValue: 20000,
          receivableDebts: 10000,
          owedDebts: 30000,
          gold24GramPrice: 300,
          silverGramPrice: 4,
          nisabBasis: ZakatNisabBasis.silver595g, // 595 * 4 = 2380
        ),
      );

      expect(res.totalAssets, 70000);
      expect(res.netZakatableAmount, 40000);
      expect(res.nisabThreshold, 2380);
      expect(res.isZakatDue, isTrue);
      expect(res.zakatDueAmount, 1000); // 40000 * 2.5%
    });
  });
}
