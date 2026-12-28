import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/library/data/library_repository.dart';
import 'package:islam/features/library/domain/library_models.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(),
);

final libraryBooksProvider = FutureProvider<List<LibraryBook>>((ref) async {
  return ref.watch(libraryRepositoryProvider).loadBooks();
});

class LibraryFontSizeNotifier extends Notifier<double> {
  static const _kFontSize = 'library_reader_font_size';

  @override
  double build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return (prefs.getDouble(_kFontSize) ?? 16.5).clamp(13.0, 26.0);
  }

  Future<void> setSize(double next) async {
    final clamped = next.clamp(13.0, 26.0);
    state = clamped;
    await ref.read(sharedPreferencesProvider).setDouble(_kFontSize, clamped);
  }
}

final libraryFontSizeProvider =
    NotifierProvider<LibraryFontSizeNotifier, double>(
  LibraryFontSizeNotifier.new,
);

class LibraryBookmarksNotifier extends Notifier<Set<String>> {
  static const _kBookmarks = 'library_bookmarked_items_v1';

  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return Set.unmodifiable(prefs.getStringList(_kBookmarks) ?? const []);
  }

  Future<bool> toggle(String key) async {
    final next = Set<String>.from(state);
    final added = next.add(key);
    if (!added) next.remove(key);
    state = Set.unmodifiable(next);
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_kBookmarks, next.toList(growable: false));
    return added;
  }
}

final libraryBookmarksProvider =
    NotifierProvider<LibraryBookmarksNotifier, Set<String>>(
  LibraryBookmarksNotifier.new,
);
