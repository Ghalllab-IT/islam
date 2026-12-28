import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:islam/features/tasbih/data/tasbih_repository.dart';
import 'package:islam/features/tasbih/domain/tasbih_models.dart';

final tasbihRepositoryProvider = Provider<TasbihRepository>(
  (ref) => TasbihRepository(ref.watch(sharedPreferencesProvider)),
);

class TasbihNotifier extends Notifier<TasbihState> {
  @override
  TasbihState build() {
    return ref.watch(tasbihRepositoryProvider).load();
  }

  Future<void> _update(TasbihState next) async {
    state = next;
    await ref.read(tasbihRepositoryProvider).save(next);
  }

  Future<TasbihState> increment([DateTime? now]) async {
    final todayKey = StreakRepository.formatDateKey(now ?? DateTime.now());
    final isSameDay = state.todayDateKey == todayKey;
    final next = state.copyWith(
      currentCount: state.currentCount + 1,
      todayDateKey: todayKey,
      todayTotal: isSameDay ? state.todayTotal + 1 : 1,
      lifetimeTotal: state.lifetimeTotal + 1,
    );
    await _update(next);
    return next;
  }

  Future<void> resetCurrent() => _update(state.copyWith(currentCount: 0));

  Future<void> selectItem(String id) => _update(
        state.copyWith(selectedId: id, currentCount: 0),
      );

  Future<void> setMode(TasbihMode mode) => _update(state.copyWith(mode: mode));

  Future<void> setBeadTheme(TasbihBeadTheme theme) =>
      _update(state.copyWith(beadTheme: theme));

  Future<void> toggleHaptic() =>
      _update(state.copyWith(hapticEnabled: !state.hapticEnabled));

  Future<void> addCustomItem({
    required String text,
    required int target,
    String virtue = '',
  }) async {
    final item = TasbihItem(
      id: 'ts_custom_${DateTime.now().millisecondsSinceEpoch}',
      text: text.trim(),
      target: target.clamp(0, 10000),
      virtue: virtue.trim().isEmpty
          ? 'تسبيح مخصّص محفوظ محلياً في جهازك.'
          : virtue.trim(),
      isCustom: true,
    );
    final nextItems = List<TasbihItem>.unmodifiable([...state.items, item]);
    await _update(
      state.copyWith(
        items: nextItems,
        selectedId: item.id,
        currentCount: 0,
      ),
    );
  }

  Future<void> deleteCustomItem(String id) async {
    final remaining =
        state.items.where((i) => i.id != id).toList(growable: false);
    if (remaining.isEmpty) return;
    final nextSelected =
        state.selectedId == id ? remaining.first.id : state.selectedId;
    await _update(
      state.copyWith(
        items: List<TasbihItem>.unmodifiable(remaining),
        selectedId: nextSelected,
        currentCount: state.selectedId == id ? 0 : state.currentCount,
      ),
    );
  }
}

final tasbihProvider = NotifierProvider<TasbihNotifier, TasbihState>(
  TasbihNotifier.new,
);
