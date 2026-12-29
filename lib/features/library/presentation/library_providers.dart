import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/library/data/library_download_service.dart';
import 'package:islam/features/library/data/library_repository.dart';
import 'package:islam/features/library/domain/library_models.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(),
);

final libraryDownloadServiceProvider = Provider<LibraryDownloadService>(
  (ref) => LibraryDownloadService(),
);

final libraryBooksProvider = FutureProvider<List<LibraryBook>>((ref) async {
  return ref.watch(libraryRepositoryProvider).loadBooks();
});

/// حالة تحميل الكتب الدينية الإضافية المحفوظة محلياً
class LibraryDownloadsState {
  const LibraryDownloadsState({
    this.downloadedIds = const {},
    this.activeProgress = const {},
    this.lastError,
  });

  final Set<String> downloadedIds;
  final Map<String, double> activeProgress;
  final String? lastError;

  bool isDownloaded(String id) => downloadedIds.contains(id);
  bool isDownloading(String id) => activeProgress.containsKey(id);
  double progressFor(String id) => activeProgress[id] ?? 0.0;

  LibraryDownloadsState copyWith({
    Set<String>? downloadedIds,
    Map<String, double>? activeProgress,
    String? lastError,
    bool clearError = false,
  }) {
    return LibraryDownloadsState(
      downloadedIds: downloadedIds ?? this.downloadedIds,
      activeProgress: activeProgress ?? this.activeProgress,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class LibraryDownloadsNotifier extends Notifier<LibraryDownloadsState> {
  @override
  LibraryDownloadsState build() {
    Future.microtask(_refresh);
    return const LibraryDownloadsState();
  }

  Future<void> _refresh() async {
    final ids =
        await ref.read(libraryDownloadServiceProvider).getDownloadedBookIds();
    state = state.copyWith(downloadedIds: Set.unmodifiable(ids));
  }

  Future<bool> download(DownloadableLibraryBook meta) async {
    if (state.isDownloading(meta.id)) return false;
    final nextProg = Map<String, double>.from(state.activeProgress)
      ..[meta.id] = 0.02;
    state = state.copyWith(
      activeProgress: Map.unmodifiable(nextProg),
      clearError: true,
    );

    try {
      await ref.read(libraryDownloadServiceProvider).downloadBook(
            meta: meta,
            onProgress: (p) {
              final map = Map<String, double>.from(state.activeProgress)
                ..[meta.id] = p;
              state = state.copyWith(activeProgress: Map.unmodifiable(map));
            },
          );
      final done = Set<String>.from(state.downloadedIds)..add(meta.id);
      final rem = Map<String, double>.from(state.activeProgress)
        ..remove(meta.id);
      state = state.copyWith(
        downloadedIds: Set.unmodifiable(done),
        activeProgress: Map.unmodifiable(rem),
        clearError: true,
      );
      ref.invalidate(libraryBookByIdProvider(meta.id));
      return true;
    } catch (_) {
      final rem = Map<String, double>.from(state.activeProgress)
        ..remove(meta.id);
      state = state.copyWith(
        activeProgress: Map.unmodifiable(rem),
        lastError: 'تعذّر تحميل «${meta.title}». تحقّق من الاتصال بالإنترنت وحاول مرة أخرى.',
      );
      return false;
    }
  }

  Future<void> delete(String bookId) async {
    await ref.read(libraryDownloadServiceProvider).deleteDownloadedBook(bookId);
    final next = Set<String>.from(state.downloadedIds)..remove(bookId);
    state = state.copyWith(downloadedIds: Set.unmodifiable(next));
    ref.invalidate(libraryBookByIdProvider(bookId));
  }
}

final libraryDownloadsProvider =
    NotifierProvider<LibraryDownloadsNotifier, LibraryDownloadsState>(
  LibraryDownloadsNotifier.new,
);

/// تحميل كتاب واحد (سواءً من المتون المدمجة أو الكتب الإضافية المحمّلة محلياً)
final libraryBookByIdProvider =
    FutureProvider.family<LibraryBook?, String>((ref, bookId) async {
  final bundled = await ref.watch(libraryRepositoryProvider).getBookById(bookId);
  if (bundled != null) return bundled;
  return ref.watch(libraryDownloadServiceProvider).loadDownloadedBook(bookId);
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
