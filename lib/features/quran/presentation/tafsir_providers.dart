import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/quran/data/tafsir_manager_service.dart';
import 'package:islam/features/quran/domain/tafsir_book.dart';
import 'package:islam/features/quran/presentation/quran_providers.dart';

final tafsirManagerServiceProvider = Provider<TafsirManagerService>(
  (ref) => TafsirManagerService(),
);

/// حفظ التفسير المختار حالياً في إعدادات المستخدم
class SelectedTafsirNotifier extends Notifier<TafsirBook> {
  static const _kSelectedTafsir = 'selected_tafsir_book_id';

  @override
  TafsirBook build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return TafsirBook.fromId(prefs.getString(_kSelectedTafsir));
  }

  Future<void> select(TafsirBook book) async {
    state = book;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_kSelectedTafsir, book.id);
  }
}

final selectedTafsirBookProvider =
    NotifierProvider<SelectedTafsirNotifier, TafsirBook>(
  SelectedTafsirNotifier.new,
);

/// حالة تحميل التفاسير الموسوعية محلياً للعمل بدون إنترنت
class TafsirDownloadsState {
  const TafsirDownloadsState({
    required this.downloadedIds,
    required this.activeProgress,
    required this.errors,
  });

  final Set<String> downloadedIds;
  final Map<String, double> activeProgress;
  final Map<String, String> errors;

  bool isAvailableOffline(TafsirBook book) =>
      book.isBundledOffline || downloadedIds.contains(book.id);

  bool isDownloading(TafsirBook book) => activeProgress.containsKey(book.id);

  double? progressFor(TafsirBook book) => activeProgress[book.id];

  String? errorFor(TafsirBook book) => errors[book.id];

  TafsirDownloadsState copyWith({
    Set<String>? downloadedIds,
    Map<String, double>? activeProgress,
    Map<String, String>? errors,
  }) =>
      TafsirDownloadsState(
        downloadedIds: downloadedIds ?? this.downloadedIds,
        activeProgress: activeProgress ?? this.activeProgress,
        errors: errors ?? this.errors,
      );
}

class TafsirDownloadsNotifier extends Notifier<TafsirDownloadsState> {
  @override
  TafsirDownloadsState build() {
    final initial = TafsirDownloadsState(
      downloadedIds: {
        for (final b in TafsirBook.values)
          if (b.isBundledOffline) b.id,
      },
      activeProgress: const {},
      errors: const {},
    );
    _refreshDownloaded();
    return initial;
  }

  Future<void> _refreshDownloaded() async {
    final ids = await ref.read(tafsirManagerServiceProvider).getDownloadedIds();
    state = state.copyWith(downloadedIds: ids);
  }

  Future<bool> downloadBook(TafsirBook book) async {
    if (book.isBundledOffline || state.isDownloading(book)) return true;

    final nextErrors = Map<String, String>.from(state.errors)..remove(book.id);
    final nextProgress = Map<String, double>.from(state.activeProgress)
      ..[book.id] = 0.02;
    state = state.copyWith(activeProgress: nextProgress, errors: nextErrors);

    try {
      final dataset = await ref.read(quranDatasetProvider.future);
      final counts = dataset.surahs
          .map((s) => s.ayahs.length)
          .toList(growable: false);

      await ref.read(tafsirManagerServiceProvider).downloadFullTafsir(
            book: book,
            surahAyahCounts: counts,
            onProgress: (p) {
              final map = Map<String, double>.from(state.activeProgress)
                ..[book.id] = p;
              state = state.copyWith(activeProgress: map);
            },
          );

      final updatedIds = Set<String>.from(state.downloadedIds)..add(book.id);
      final doneProgress = Map<String, double>.from(state.activeProgress)
        ..remove(book.id);
      state = state.copyWith(
        downloadedIds: updatedIds,
        activeProgress: doneProgress,
      );
      return true;
    } catch (_) {
      final failedProgress = Map<String, double>.from(state.activeProgress)
        ..remove(book.id);
      final failedErrors = Map<String, String>.from(state.errors)
        ..[book.id] = 'تعذّر التحميل — تأكد من اتصال الإنترنت ثم أعد المحاولة';
      state = state.copyWith(
        activeProgress: failedProgress,
        errors: failedErrors,
      );
      return false;
    }
  }

  Future<void> deleteBook(TafsirBook book) async {
    if (book.isBundledOffline) return;
    await ref.read(tafsirManagerServiceProvider).deleteDownloaded(book);
    final updatedIds = Set<String>.from(state.downloadedIds)..remove(book.id);
    state = state.copyWith(downloadedIds: updatedIds);
  }
}

final tafsirDownloadsProvider =
    NotifierProvider<TafsirDownloadsNotifier, TafsirDownloadsState>(
  TafsirDownloadsNotifier.new,
);
