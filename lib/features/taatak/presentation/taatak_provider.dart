import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/taatak/data/taatak_repository.dart';
import 'package:islam/features/taatak/domain/taatak_models.dart';

final taatakRepositoryProvider = Provider<TaatakRepository>(
  (ref) => TaatakRepository(ref.watch(sharedPreferencesProvider)),
);

class TaatakNotifier extends Notifier<Map<String, DailyTaatakRecord>> {
  @override
  Map<String, DailyTaatakRecord> build() {
    return ref.watch(taatakRepositoryProvider).loadAll();
  }

  DailyTaatakRecord recordFor(String dateKey) =>
      state[dateKey] ?? DailyTaatakRecord.empty(dateKey);

  Future<void> toggleItem(String dateKey, String itemId) async {
    final current = recordFor(dateKey);
    final nextComp = Set<String>.from(current.completedIds);
    final nextCong = Set<String>.from(current.congregationIds);

    if (nextComp.contains(itemId)) {
      nextComp.remove(itemId);
      nextCong.remove(itemId);
    } else {
      nextComp.add(itemId);
    }

    final updated = Map<String, DailyTaatakRecord>.from(state)
      ..[dateKey] = current.copyWith(
        completedIds: Set<String>.unmodifiable(nextComp),
        congregationIds: Set<String>.unmodifiable(nextCong),
      );
    state = Map<String, DailyTaatakRecord>.unmodifiable(updated);
    await ref.read(taatakRepositoryProvider).saveAll(state);
  }

  Future<void> toggleCongregation(String dateKey, String prayerId) async {
    final current = recordFor(dateKey);
    final nextComp = Set<String>.from(current.completedIds);
    final nextCong = Set<String>.from(current.congregationIds);

    if (nextCong.contains(prayerId)) {
      nextCong.remove(prayerId);
    } else {
      nextCong.add(prayerId);
      nextComp.add(prayerId); // أداء الصلاة جماعةً يعني إتمامها
    }

    final updated = Map<String, DailyTaatakRecord>.from(state)
      ..[dateKey] = current.copyWith(
        completedIds: Set<String>.unmodifiable(nextComp),
        congregationIds: Set<String>.unmodifiable(nextCong),
      );
    state = Map<String, DailyTaatakRecord>.unmodifiable(updated);
    await ref.read(taatakRepositoryProvider).saveAll(state);
  }
}

final taatakProvider =
    NotifierProvider<TaatakNotifier, Map<String, DailyTaatakRecord>>(
  TaatakNotifier.new,
);
