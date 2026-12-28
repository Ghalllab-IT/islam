import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/zakat/domain/zakat_calculator.dart';

class ZakatPreferences {
  const ZakatPreferences({
    required this.currency,
    required this.gold24GramPrice,
    required this.silverGramPrice,
    required this.nisabBasis,
  });

  final ZakatCurrency currency;
  final double gold24GramPrice;
  final double silverGramPrice;
  final ZakatNisabBasis nisabBasis;

  ZakatPreferences copyWith({
    ZakatCurrency? currency,
    double? gold24GramPrice,
    double? silverGramPrice,
    ZakatNisabBasis? nisabBasis,
  }) =>
      ZakatPreferences(
        currency: currency ?? this.currency,
        gold24GramPrice: gold24GramPrice ?? this.gold24GramPrice,
        silverGramPrice: silverGramPrice ?? this.silverGramPrice,
        nisabBasis: nisabBasis ?? this.nisabBasis,
      );
}

class ZakatPrefsNotifier extends Notifier<ZakatPreferences> {
  static const _kCurrency = 'zakat_currency_code';
  static const _kGoldPrice = 'zakat_gold24_price';
  static const _kSilverPrice = 'zakat_silver_price';
  static const _kBasis = 'zakat_nisab_basis';

  @override
  ZakatPreferences build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final currency = ZakatCurrency.fromCode(prefs.getString(_kCurrency));
    return ZakatPreferences(
      currency: currency,
      gold24GramPrice:
          prefs.getDouble(_kGoldPrice) ?? currency.defaultGold24Price,
      silverGramPrice:
          prefs.getDouble(_kSilverPrice) ?? currency.defaultSilverPrice,
      nisabBasis: ZakatNisabBasis.fromKey(prefs.getString(_kBasis)),
    );
  }

  Future<void> _save(ZakatPreferences next) async {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_kCurrency, next.currency.code);
    await prefs.setDouble(_kGoldPrice, next.gold24GramPrice);
    await prefs.setDouble(_kSilverPrice, next.silverGramPrice);
    await prefs.setString(_kBasis, next.nisabBasis.key);
  }

  Future<void> setCurrency(ZakatCurrency currency) => _save(
        state.copyWith(
          currency: currency,
          gold24GramPrice: currency.defaultGold24Price,
          silverGramPrice: currency.defaultSilverPrice,
        ),
      );

  Future<void> setGoldPrice(double price) =>
      _save(state.copyWith(gold24GramPrice: price.clamp(0.0, 1e12)));

  Future<void> setSilverPrice(double price) =>
      _save(state.copyWith(silverGramPrice: price.clamp(0.0, 1e12)));

  Future<void> setNisabBasis(ZakatNisabBasis basis) =>
      _save(state.copyWith(nisabBasis: basis));
}

final zakatCalculatorProvider = Provider<ZakatCalculator>(
  (_) => const ZakatCalculator(),
);

final zakatPrefsProvider =
    NotifierProvider<ZakatPrefsNotifier, ZakatPreferences>(
  ZakatPrefsNotifier.new,
);
