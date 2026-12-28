import 'dart:convert';

import 'package:islam/features/streak/data/streak_repository.dart';
import 'package:islam/features/tasbih/domain/tasbih_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TasbihRepository {
  const TasbihRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kCustomItems = 'tasbih_custom_items_json';
  static const _kSelectedId = 'tasbih_selected_id';
  static const _kCurrentCount = 'tasbih_current_count';
  static const _kTodayDate = 'tasbih_today_date';
  static const _kTodayTotal = 'tasbih_today_total';
  static const _kLifetimeTotal = 'tasbih_lifetime_total';
  static const _kMode = 'tasbih_mode';
  static const _kBeadTheme = 'tasbih_bead_theme';
  static const _kHaptic = 'tasbih_haptic_enabled';

  TasbihState load([DateTime? now]) {
    final todayKey = StreakRepository.formatDateKey(now ?? DateTime.now());
    final custom = <TasbihItem>[];
    final rawCustom = _prefs.getString(_kCustomItems);
    if (rawCustom != null && rawCustom.isNotEmpty) {
      try {
        final list = jsonDecode(rawCustom) as List<dynamic>;
        custom.addAll(
          list.map((e) => TasbihItem.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {}
    }

    final allItems = List<TasbihItem>.unmodifiable([
      ...TasbihState.builtInPresets,
      ...custom,
    ]);

    final savedDate = _prefs.getString(_kTodayDate);
    final todayTotal =
        savedDate == todayKey ? (_prefs.getInt(_kTodayTotal) ?? 0) : 0;

    return TasbihState(
      items: allItems,
      selectedId: _prefs.getString(_kSelectedId) ?? allItems.first.id,
      currentCount: _prefs.getInt(_kCurrentCount) ?? 0,
      todayTotal: todayTotal,
      todayDateKey: todayKey,
      lifetimeTotal: _prefs.getInt(_kLifetimeTotal) ?? 0,
      mode: TasbihMode.fromKey(_prefs.getString(_kMode)),
      beadTheme: TasbihBeadTheme.fromKey(_prefs.getString(_kBeadTheme)),
      hapticEnabled: _prefs.getBool(_kHaptic) ?? true,
    );
  }

  Future<void> save(TasbihState state) async {
    final customOnly =
        state.items.where((i) => i.isCustom).map((i) => i.toJson()).toList();
    await _prefs.setString(_kCustomItems, jsonEncode(customOnly));
    await _prefs.setString(_kSelectedId, state.selectedId);
    await _prefs.setInt(_kCurrentCount, state.currentCount);
    await _prefs.setString(_kTodayDate, state.todayDateKey);
    await _prefs.setInt(_kTodayTotal, state.todayTotal);
    await _prefs.setInt(_kLifetimeTotal, state.lifetimeTotal);
    await _prefs.setString(_kMode, state.mode.key);
    await _prefs.setString(_kBeadTheme, state.beadTheme.key);
    await _prefs.setBool(_kHaptic, state.hapticEnabled);
  }
}
