import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/quran/data/gharib_repository.dart';
import 'package:islam/features/quran/data/quran_repository.dart';
import 'package:islam/features/quran/data/quran_storage_repository.dart';
import 'package:islam/features/quran/domain/gharib_entry.dart';
import 'package:islam/features/quran/domain/quran_models.dart';

final quranRepositoryProvider = Provider<QuranRepository>(
  (ref) => QuranRepository(),
);

final gharibRepositoryProvider = Provider<GharibRepository>(
  (ref) => GharibRepository(),
);

final quranStorageRepositoryProvider = Provider<QuranStorageRepository>(
  (ref) => QuranStorageRepository(ref.watch(sharedPreferencesProvider)),
);

final quranDatasetProvider = FutureProvider<QuranDataset>((ref) async {
  return ref.watch(quranRepositoryProvider).loadQuran();
});

final quranTajweedMatrixProvider =
    FutureProvider<List<List<String>>>((ref) async {
  return ref.watch(quranRepositoryProvider).loadTajweedMatrix();
});

final quranGharibProvider = FutureProvider<GharibDataset>((ref) async {
  return ref.watch(gharibRepositoryProvider).loadGharib();
});

class LastReadNotifier extends Notifier<LastReadPosition?> {
  @override
  LastReadPosition? build() {
    return ref.watch(quranStorageRepositoryProvider).loadLastRead();
  }

  Future<void> updatePosition({
    required int surahNumber,
    required int ayahNumber,
    required int page,
    required String surahNameAr,
  }) async {
    final pos = LastReadPosition(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      page: page,
      surahNameAr: surahNameAr,
      updatedAtIso: DateTime.now().toIso8601String(),
    );
    state = pos;
    await ref.read(quranStorageRepositoryProvider).saveLastRead(pos);
  }
}

final lastReadProvider =
    NotifierProvider<LastReadNotifier, LastReadPosition?>(
  LastReadNotifier.new,
);

class BookmarksNotifier extends Notifier<List<QuranBookmark>> {
  @override
  List<QuranBookmark> build() {
    return ref.watch(quranStorageRepositoryProvider).loadBookmarks();
  }

  bool isBookmarked(int surahNumber, int ayahNumber) {
    final targetKey = '$surahNumber:$ayahNumber';
    return state.any((b) => b.key == targetKey);
  }

  Future<bool> toggleBookmark({
    required QuranSurah surah,
    required QuranAyah ayah,
  }) async {
    final existingIdx = state.indexWhere((b) => b.key == ayah.key);
    final List<QuranBookmark> next;
    final bool added;
    if (existingIdx != -1) {
      next = List<QuranBookmark>.from(state)..removeAt(existingIdx);
      added = false;
    } else {
      final snippet = ayah.uthmaniText.length > 70
          ? '${ayah.uthmaniText.substring(0, 70)}…'
          : ayah.uthmaniText;
      next = [
        QuranBookmark(
          surahNumber: surah.number,
          ayahNumber: ayah.ayahNumber,
          page: ayah.page,
          surahNameAr: surah.nameAr,
          snippet: snippet,
          createdAtIso: DateTime.now().toIso8601String(),
        ),
        ...state,
      ];
      added = true;
    }
    state = List.unmodifiable(next);
    await ref.read(quranStorageRepositoryProvider).saveBookmarks(state);
    return added;
  }

  Future<void> removeByKey(String key) async {
    final next = state.where((b) => b.key != key).toList(growable: false);
    state = List.unmodifiable(next);
    await ref.read(quranStorageRepositoryProvider).saveBookmarks(state);
  }
}

final bookmarksProvider =
    NotifierProvider<BookmarksNotifier, List<QuranBookmark>>(
  BookmarksNotifier.new,
);

class QuranReaderSettingsNotifier extends Notifier<QuranReaderSettings> {
  @override
  QuranReaderSettings build() {
    return ref.watch(quranStorageRepositoryProvider).loadReaderSettings();
  }

  Future<void> _update(QuranReaderSettings next) async {
    state = next;
    await ref.read(quranStorageRepositoryProvider).saveReaderSettings(next);
  }

  Future<void> setFontSize(double size) =>
      _update(state.copyWith(fontSize: size));

  Future<void> setReadingMode(MushafReadingMode mode) =>
      _update(state.copyWith(readingMode: mode));

  Future<void> setThemePreset(MushafThemePreset preset) =>
      _update(state.copyWith(themePreset: preset));

  Future<void> setAutoScrollSpeed(double speed) =>
      _update(state.copyWith(autoScrollSpeed: speed));

  Future<void> toggleHifzPeekMode() =>
      _update(state.copyWith(hifzPeekMode: !state.hifzPeekMode));

  Future<void> setKeepScreenAwake(bool value) =>
      _update(state.copyWith(keepScreenAwake: value));

  Future<void> setMushafEdition(MushafEdition edition) {
    return switch (edition) {
      MushafEdition.madinah1405 => _update(
          state.copyWith(
            mushafEdition: MushafEdition.madinah1405,
            readingMode: MushafReadingMode.paged604,
            tajweedLinedMode: false,
            usePaperMushafLayout: true,
          ),
        ),
      MushafEdition.tajweedColored => _update(
          state.copyWith(
            mushafEdition: MushafEdition.tajweedColored,
            readingMode: MushafReadingMode.paged604,
            tajweedColorsEnabled: true,
            tajweedLinedMode: true,
          ),
        ),
      MushafEdition.flexibleText => _update(
          state.copyWith(
            mushafEdition: MushafEdition.flexibleText,
            tajweedLinedMode: false,
            usePaperMushafLayout: false,
          ),
        ),
    };
  }

  Future<void> setUsePaperMushafLayout(bool value) =>
      _update(state.copyWith(usePaperMushafLayout: value));

  Future<void> setTajweedColorsEnabled(bool value) => _update(
        state.copyWith(
          tajweedColorsEnabled: value,
          mushafEdition: value && state.mushafEdition == MushafEdition.madinah1405
              ? MushafEdition.tajweedColored
              : state.mushafEdition,
        ),
      );

  Future<void> setTajweedLinedMode(bool value) => _update(
        state.copyWith(
          tajweedLinedMode: value,
          tajweedColorsEnabled: value ? true : state.tajweedColorsEnabled,
          mushafEdition: value
              ? MushafEdition.tajweedColored
              : (state.mushafEdition == MushafEdition.tajweedColored
                  ? MushafEdition.flexibleText
                  : state.mushafEdition),
        ),
      );

  Future<void> setShowGharibWords(bool value) =>
      _update(state.copyWith(showGharibWords: value));
}

final quranReaderSettingsProvider =
    NotifierProvider<QuranReaderSettingsNotifier, QuranReaderSettings>(
  QuranReaderSettingsNotifier.new,
);
