import 'dart:convert';

import 'package:islam/features/khatmah/domain/khatmah_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class KhatmahRepository {
  const KhatmahRepository(this._prefs);

  final SharedPreferences _prefs;
  static const _kPlan = 'khatmah_active_plan_json';

  KhatmahPlan? load() {
    final raw = _prefs.getString(_kPlan);
    if (raw == null || raw.isEmpty) return null;
    try {
      return KhatmahPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(KhatmahPlan? plan) async {
    if (plan == null) {
      await _prefs.remove(_kPlan);
    } else {
      await _prefs.setString(_kPlan, jsonEncode(plan.toJson()));
    }
  }
}
