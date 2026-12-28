import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/tasbih/domain/tasbih_models.dart';
import 'package:islam/features/tasbih/presentation/tasbih_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TasbihNotifier & TasbihRepository', () {
    Future<ProviderContainer> createContainer() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      return ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
    }

    test('increments counters, detects target 33 completion, and preserves totals on reset', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(tasbihProvider.notifier);
      final initial = container.read(tasbihProvider);
      expect(initial.items.length, 8);
      expect(initial.activeItem.target, 33);
      expect(initial.currentCount, 0);
      expect(initial.justHitTarget, isFalse);

      final fixedNow = DateTime(2026, 12, 28, 12, 0);
      for (int i = 0; i < 32; i++) {
        final s = await notifier.increment(fixedNow);
        expect(s.justHitTarget, isFalse);
      }

      final atTarget = await notifier.increment(fixedNow);
      expect(atTarget.currentCount, 33);
      expect(atTarget.todayTotal, 33);
      expect(atTarget.lifetimeTotal, 33);
      expect(atTarget.justHitTarget, isTrue);
      expect(atTarget.cycleProgress, 1.0);

      await notifier.resetCurrent();
      final afterReset = container.read(tasbihProvider);
      expect(afterReset.currentCount, 0);
      expect(afterReset.todayTotal, 33);
      expect(afterReset.lifetimeTotal, 33);
    });

    test('adds, persists, selects, and deletes custom Tasbih items and switches bead themes/modes', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      final notifier1 = container1.read(tasbihProvider.notifier);

      await notifier1.setMode(TasbihMode.counter);
      await notifier1.setBeadTheme(TasbihBeadTheme.goldAmber);
      await notifier1.addCustomItem(
        text: 'اللهم اغفر لي ولوالدي',
        target: 70,
        virtue: 'دعاء مخصّص',
      );
      await notifier1.increment(DateTime(2026, 12, 28, 14, 0));

      final customId = container1.read(tasbihProvider).selectedId;
      container1.dispose();

      // إعادة القراءة من SharedPreferences للتحقق من حفظ التعديلات محلياً
      final container2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container2.dispose);

      final reloaded = container2.read(tasbihProvider);
      expect(reloaded.mode, TasbihMode.counter);
      expect(reloaded.beadTheme, TasbihBeadTheme.goldAmber);
      expect(reloaded.items.length, 9);
      expect(reloaded.selectedId, customId);
      expect(reloaded.activeItem.text, 'اللهم اغفر لي ولوالدي');
      expect(reloaded.activeItem.target, 70);
      expect(reloaded.currentCount, 1);

      await container2.read(tasbihProvider.notifier).deleteCustomItem(customId);
      final afterDelete = container2.read(tasbihProvider);
      expect(afterDelete.items.length, 8);
      expect(afterDelete.selectedId, TasbihState.builtInPresets.first.id);
    });
  });
}
