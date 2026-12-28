import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/streak/data/streak_repository.dart';

class StreakNotifier extends Notifier<StreakState> {
  @override
  StreakState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final repo = StreakRepository(prefs);
    return repo.load();
  }

  Future<void> recordTodayVisit([DateTime? now]) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final repo = StreakRepository(prefs);
    final updated = await repo.recordDailyVisit(now ?? DateTime.now());
    state = updated;
  }
}

final streakProvider = NotifierProvider<StreakNotifier, StreakState>(
  StreakNotifier.new,
);
