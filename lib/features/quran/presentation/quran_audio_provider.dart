import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/quran/data/quran_audio_service.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:just_audio/just_audio.dart';

final quranAudioStorageProvider = Provider<QuranAudioStorageService>(
  (ref) => QuranAudioStorageService(),
);

/// نطاق التلاوة الصوتية: آية واحدة فقط أم تلاوة مستمرة للآيات التالية
enum QuranPlaybackScope {
  continuous,
  singleAyah,
}

class QuranAudioState {
  const QuranAudioState({
    required this.selectedReciter,
    this.isPlaying = false,
    this.isLoading = false,
    this.currentSurah,
    this.currentAyah,
    this.playbackScope = QuranPlaybackScope.continuous,
    this.repeatPerAyah = 1,
    this.playbackSpeed = 1.0,
    this.isOfflineSource = false,
    this.errorMessage,
    this.needsAyahByAyahReciter = false,
    this.pendingSingleSurah,
    this.pendingSingleAyah,
    this.downloadingReciterId,
    this.downloadProgress = 0.0,
    this.downloadLabel,
    this.downloadedSurahsByReciter = const {},
  });

  final QuranReciter selectedReciter;
  final bool isPlaying;
  final bool isLoading;
  final int? currentSurah;
  final int? currentAyah;
  final QuranPlaybackScope playbackScope;

  /// عدد مرات تكرار الآية (1 = عادي، 3، 5، 0 = تكرار مستمر للآية)
  final int repeatPerAyah;
  final double playbackSpeed;
  final bool isOfflineSource;
  final String? errorMessage;

  /// يظهر عند طلب «تلاوة الآية فقط» بينما القارئ الحالي بنظام السورة الكاملة
  final bool needsAyahByAyahReciter;
  final int? pendingSingleSurah;
  final int? pendingSingleAyah;

  final String? downloadingReciterId;
  final double downloadProgress;
  final String? downloadLabel;
  final Map<String, Set<int>> downloadedSurahsByReciter;

  String? get activeAyahKey =>
      currentSurah != null && currentAyah != null
          ? '$currentSurah:$currentAyah'
          : null;

  bool isSurahDownloaded(String reciterId, int surahNum) =>
      downloadedSurahsByReciter[reciterId]?.contains(surahNum) ?? false;

  int downloadedCountFor(String reciterId) =>
      downloadedSurahsByReciter[reciterId]?.length ?? 0;

  QuranAudioState copyWith({
    QuranReciter? selectedReciter,
    bool? isPlaying,
    bool? isLoading,
    int? currentSurah,
    int? currentAyah,
    bool clearCurrent = false,
    QuranPlaybackScope? playbackScope,
    int? repeatPerAyah,
    double? playbackSpeed,
    bool? isOfflineSource,
    String? errorMessage,
    bool clearError = false,
    bool? needsAyahByAyahReciter,
    int? pendingSingleSurah,
    int? pendingSingleAyah,
    String? downloadingReciterId,
    bool clearDownload = false,
    double? downloadProgress,
    String? downloadLabel,
    Map<String, Set<int>>? downloadedSurahsByReciter,
  }) {
    return QuranAudioState(
      selectedReciter: selectedReciter ?? this.selectedReciter,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      currentSurah: clearCurrent ? null : (currentSurah ?? this.currentSurah),
      currentAyah: clearCurrent ? null : (currentAyah ?? this.currentAyah),
      playbackScope: playbackScope ?? this.playbackScope,
      repeatPerAyah: repeatPerAyah ?? this.repeatPerAyah,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      isOfflineSource: isOfflineSource ?? this.isOfflineSource,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      needsAyahByAyahReciter: clearError
          ? false
          : (needsAyahByAyahReciter ?? this.needsAyahByAyahReciter),
      pendingSingleSurah: clearError
          ? null
          : (pendingSingleSurah ?? this.pendingSingleSurah),
      pendingSingleAyah: clearError
          ? null
          : (pendingSingleAyah ?? this.pendingSingleAyah),
      downloadingReciterId: clearDownload
          ? null
          : (downloadingReciterId ?? this.downloadingReciterId),
      downloadProgress:
          clearDownload ? 0.0 : (downloadProgress ?? this.downloadProgress),
      downloadLabel:
          clearDownload ? null : (downloadLabel ?? this.downloadLabel),
      downloadedSurahsByReciter:
          downloadedSurahsByReciter ?? this.downloadedSurahsByReciter,
    );
  }
}

class QuranAudioNotifier extends Notifier<QuranAudioState> {
  static const _kReciterId = 'quran_selected_reciter_id';

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerSub;
  QuranDataset? _dataset;
  int _repeatCounter = 0;
  bool _cancelDownloadFlag = false;

  @override
  QuranAudioState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedId = prefs.getString(_kReciterId);
    final reciter = QuranReciter.byId(savedId);
    ref.onDispose(() {
      _cancelDownloadFlag = true;
      _playerSub?.cancel();
      _player?.dispose();
    });
    return QuranAudioState(selectedReciter: reciter);
  }

  Future<AudioPlayer> _ensurePlayer() async {
    if (_player != null) return _player!;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {}

    final player = AudioPlayer();
    _player = player;
    _playerSub = player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        unawaited(_onTrackCompleted());
      } else {
        final playingNow = ps.playing &&
            ps.processingState != ProcessingState.idle &&
            ps.processingState != ProcessingState.completed;
        final loadingNow = ps.processingState == ProcessingState.loading ||
            ps.processingState == ProcessingState.buffering;
        if (state.isPlaying != playingNow || state.isLoading != loadingNow) {
          state = state.copyWith(isPlaying: playingNow, isLoading: loadingNow);
        }
      }
    });
    return player;
  }

  Future<void> selectReciter(QuranReciter reciter, {QuranDataset? dataset}) async {
    final wasPlaying = state.isPlaying;
    final prevSurah = state.currentSurah;
    final prevAyah = state.currentAyah;

    await stop();
    state = state.copyWith(selectedReciter: reciter, clearError: true);
    await ref.read(sharedPreferencesProvider).setString(_kReciterId, reciter.id);

    if (dataset != null) {
      await refreshDownloadedSurahs(reciter, dataset);
      if (wasPlaying && prevSurah != null) {
        await playFrom(
          dataset: dataset,
          surahNumber: prevSurah,
          ayahNumber: prevAyah ?? 1,
        );
      }
    }
  }

  Future<void> refreshDownloadedSurahs(
    QuranReciter reciter,
    QuranDataset dataset,
  ) async {
    _dataset = dataset;
    final counts = dataset.surahs.map((s) => s.ayahCount).toList(growable: false);
    final set = await ref
        .read(quranAudioStorageProvider)
        .getDownloadedSurahs(reciter, counts);
    final nextMap = Map<String, Set<int>>.from(state.downloadedSurahsByReciter)
      ..[reciter.id] = Set.unmodifiable(set);
    state = state.copyWith(
      downloadedSurahsByReciter: Map.unmodifiable(nextMap),
    );
  }

  /// تشغيل آية واحدة محددة فقط (مع احترام عدّاد التكرار ثم التوقف دون الانتقال للتالية)
  Future<void> playSingleAyah({
    required QuranDataset dataset,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    _dataset = dataset;
    final reciter = state.selectedReciter;
    if (reciter.mode == ReciterAudioMode.fullSurah) {
      state = state.copyWith(
        isPlaying: false,
        isLoading: false,
        playbackScope: QuranPlaybackScope.singleAyah,
        errorMessage:
            'القارئ ${reciter.nameAr} يعمل بنظام السورة الكاملة. بدّل لقارئ آية بآية لتلاوة آية محددة فقط.',
        needsAyahByAyahReciter: true,
        pendingSingleSurah: surahNumber,
        pendingSingleAyah: ayahNumber,
      );
      return;
    }
    await playFrom(
      dataset: dataset,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      scope: QuranPlaybackScope.singleAyah,
    );
  }

  /// تبديل سريع لقارئ آية بآية (العفاسي افتراضياً) وتشغيل الآية المعلّقة
  Future<void> switchToAyahByAyahAndPlayPending({
    QuranReciter? targetReciter,
  }) async {
    final dataset = _dataset;
    final surah = state.pendingSingleSurah ?? state.currentSurah;
    final ayah = state.pendingSingleAyah ?? state.currentAyah ?? 1;
    final nextReciter = targetReciter ?? QuranReciter.catalog.first;
    await selectReciter(nextReciter, dataset: dataset);
    if (dataset != null && surah != null) {
      await playSingleAyah(
        dataset: dataset,
        surahNumber: surah,
        ayahNumber: ayah,
      );
    }
  }

  void setPlaybackScope(QuranPlaybackScope scope) {
    state = state.copyWith(playbackScope: scope, clearError: true);
  }

  void togglePlaybackScope() {
    final next = state.playbackScope == QuranPlaybackScope.singleAyah
        ? QuranPlaybackScope.continuous
        : QuranPlaybackScope.singleAyah;
    state = state.copyWith(playbackScope: next, clearError: true);
  }

  Future<void> playFrom({
    required QuranDataset dataset,
    required int surahNumber,
    int ayahNumber = 1,
    QuranPlaybackScope? scope,
  }) async {
    _dataset = dataset;
    final effectiveScope = scope ?? state.playbackScope;
    final reciter = state.selectedReciter;
    if (!reciter.supportsSurah(surahNumber)) {
      state = state.copyWith(
        isPlaying: false,
        isLoading: false,
        errorMessage:
            'هذه السورة غير مسجّلة بصوت ${reciter.nameAr}؛ اختر قارئاً آخر بضغطة واحدة.',
      );
      return;
    }

    if (effectiveScope == QuranPlaybackScope.singleAyah &&
        reciter.mode == ReciterAudioMode.fullSurah) {
      state = state.copyWith(
        isPlaying: false,
        isLoading: false,
        playbackScope: QuranPlaybackScope.singleAyah,
        errorMessage:
            'القارئ ${reciter.nameAr} يعمل بنظام السورة الكاملة. بدّل لقارئ آية بآية لتلاوة آية محددة فقط.',
        needsAyahByAyahReciter: true,
        pendingSingleSurah: surahNumber,
        pendingSingleAyah: ayahNumber,
      );
      return;
    }

    _repeatCounter = 0;
    state = state.copyWith(
      isLoading: true,
      currentSurah: surahNumber,
      currentAyah:
          reciter.mode == ReciterAudioMode.ayahByAyah ? ayahNumber : null,
      playbackScope: effectiveScope,
      clearError: true,
    );

    try {
      final player = await _ensurePlayer();
      final source = await ref
          .read(quranAudioStorageProvider)
          .resolvePlaybackSource(reciter, surahNumber, ayahNumber);

      state = state.copyWith(isOfflineSource: source.isLocal);
      await player.setAudioSource(AudioSource.uri(source.uri));
      await player.setSpeed(state.playbackSpeed);
      await player.play();
    } catch (_) {
      state = state.copyWith(
        isPlaying: false,
        isLoading: false,
        errorMessage:
            'تعذّر تشغيل التلاوة. تأكد من الاتصال بالإنترنت أو حمّل السورة للاستماع بدون إنترنت.',
      );
    }
  }

  Future<void> togglePlayPause({
    required QuranDataset dataset,
    required int fallbackSurah,
    required int fallbackAyah,
  }) async {
    final player = _player;
    if (state.isPlaying && player != null) {
      await player.pause();
      state = state.copyWith(isPlaying: false);
      return;
    }
    if (player != null &&
        state.currentSurah != null &&
        player.processingState != ProcessingState.idle &&
        player.processingState != ProcessingState.completed) {
      await player.play();
      state = state.copyWith(isPlaying: true);
      return;
    }
    await playFrom(
      dataset: dataset,
      surahNumber: state.currentSurah ?? fallbackSurah,
      ayahNumber: state.currentAyah ?? fallbackAyah,
      scope: state.playbackScope,
    );
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
    state = state.copyWith(
      isPlaying: false,
      isLoading: false,
      clearCurrent: true,
    );
  }

  Future<void> cycleRepeatMode() async {
    final next = switch (state.repeatPerAyah) {
      1 => 3,
      3 => 5,
      5 => 0, // تكرار مستمر للآية الواحدة
      _ => 1,
    };
    state = state.copyWith(repeatPerAyah: next);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.75, 1.5);
    state = state.copyWith(playbackSpeed: clamped);
    try {
      await _player?.setSpeed(clamped);
    } catch (_) {}
  }

  Future<void> _onTrackCompleted() async {
    final dataset = _dataset;
    final reciter = state.selectedReciter;
    final surahNum = state.currentSurah;
    if (dataset == null || surahNum == null) {
      await stop();
      return;
    }

    if (reciter.mode == ReciterAudioMode.fullSurah) {
      // الانتقال للسورة التالية إن وُجدت
      int nextSurah = surahNum + 1;
      while (nextSurah <= 114 && !reciter.supportsSurah(nextSurah)) {
        nextSurah++;
      }
      if (nextSurah <= 114) {
        await playFrom(dataset: dataset, surahNumber: nextSurah, ayahNumber: 1);
      } else {
        await stop();
      }
      return;
    }

    final ayahNum = state.currentAyah ?? 1;
    // التحقق من تكرار الآية للحفظ (يعمل في كلا الوضعين)
    if (state.repeatPerAyah == 0) {
      await playFrom(
        dataset: dataset,
        surahNumber: surahNum,
        ayahNumber: ayahNum,
        scope: state.playbackScope,
      );
      return;
    }
    _repeatCounter++;
    if (_repeatCounter < state.repeatPerAyah) {
      await _replayCurrentAyahWithoutReset(dataset, surahNum, ayahNum);
      return;
    }
    _repeatCounter = 0;

    // في وضع «تلاوة الآية فقط»: نتوقف بلطف بعد إتمام الآية (أو عدد تكراراتها) دون الانتقال للتالية
    if (state.playbackScope == QuranPlaybackScope.singleAyah) {
      await stop();
      return;
    }

    final surah = dataset.surahByNumber(surahNum);
    if (ayahNum < surah.ayahCount) {
      await playFrom(
        dataset: dataset,
        surahNumber: surahNum,
        ayahNumber: ayahNum + 1,
        scope: QuranPlaybackScope.continuous,
      );
    } else if (surahNum < 114) {
      await playFrom(
        dataset: dataset,
        surahNumber: surahNum + 1,
        ayahNumber: 1,
        scope: QuranPlaybackScope.continuous,
      );
    } else {
      await stop();
    }
  }

  Future<void> _replayCurrentAyahWithoutReset(
    QuranDataset dataset,
    int surahNum,
    int ayahNum,
  ) async {
    final player = _player;
    if (player == null) return;
    try {
      await player.seek(Duration.zero);
      await player.play();
    } catch (_) {
      await playFrom(
        dataset: dataset,
        surahNumber: surahNum,
        ayahNumber: ayahNum,
      );
    }
  }

  /// تحميل سورة واحدة للعمل بدون إنترنت
  Future<bool> downloadSurah({
    required QuranReciter reciter,
    required QuranDataset dataset,
    required int surahNumber,
  }) async {
    if (state.downloadingReciterId != null) return false;
    _cancelDownloadFlag = false;
    final surah = dataset.surahByNumber(surahNumber);

    state = state.copyWith(
      downloadingReciterId: reciter.id,
      downloadProgress: 0.01,
      downloadLabel: 'جاري تحميل ${surah.uiNameAr} (${reciter.nameAr})...',
      clearError: true,
    );

    try {
      await ref.read(quranAudioStorageProvider).downloadSurah(
            reciter: reciter,
            surahNumber: surahNumber,
            ayahCount: surah.ayahCount,
            onProgress: (p) {
              state = state.copyWith(downloadProgress: p);
            },
            isCancelled: () => _cancelDownloadFlag,
          );
      await refreshDownloadedSurahs(reciter, dataset);
      state = state.copyWith(clearDownload: true);
      return !_cancelDownloadFlag;
    } catch (_) {
      state = state.copyWith(
        clearDownload: true,
        errorMessage: 'تعذّر إكمال التحميل. تأكد من الاتصال بالإنترنت.',
      );
      return false;
    }
  }

  /// تحميل المصحف كاملاً (أو السور المتاحة) لقارئ محدد للعمل بدون إنترنت
  Future<void> downloadFullMushaf({
    required QuranReciter reciter,
    required QuranDataset dataset,
  }) async {
    if (state.downloadingReciterId != null) return;
    _cancelDownloadFlag = false;
    final totalAvailable = reciter.availableSurahCount;
    int finishedSurahs = 0;

    state = state.copyWith(
      downloadingReciterId: reciter.id,
      downloadProgress: 0.01,
      downloadLabel: 'جاري تحميل مصحف ${reciter.nameAr} (0 / $totalAvailable)...',
      clearError: true,
    );

    try {
      for (final surah in dataset.surahs) {
        if (_cancelDownloadFlag) break;
        if (!reciter.supportsSurah(surah.number)) continue;
        await ref.read(quranAudioStorageProvider).downloadSurah(
              reciter: reciter,
              surahNumber: surah.number,
              ayahCount: surah.ayahCount,
              onProgress: (surahProg) {
                final overall =
                    ((finishedSurahs + surahProg) / totalAvailable).clamp(0.0, 1.0);
                state = state.copyWith(
                  downloadProgress: overall,
                  downloadLabel:
                      'تحميل ${surah.shortNameAr} ($finishedSurahs / $totalAvailable)...',
                );
              },
              isCancelled: () => _cancelDownloadFlag,
            );
        finishedSurahs++;
      }
      await refreshDownloadedSurahs(reciter, dataset);
      state = state.copyWith(clearDownload: true);
    } catch (_) {
      await refreshDownloadedSurahs(reciter, dataset);
      state = state.copyWith(
        clearDownload: true,
        errorMessage: 'توقف التحميل مؤقتاً — تم حفظ السور المكتملة ويمكنك استئناف البقية لاحقاً.',
      );
    }
  }

  void cancelDownload() {
    _cancelDownloadFlag = true;
  }

  Future<void> deleteReciterDownloads(
    QuranReciter reciter,
    QuranDataset dataset,
  ) async {
    if (state.selectedReciter.id == reciter.id && state.isPlaying) {
      await stop();
    }
    await ref.read(quranAudioStorageProvider).deleteReciterAll(reciter);
    await refreshDownloadedSurahs(reciter, dataset);
  }
}

final quranAudioProvider =
    NotifierProvider<QuranAudioNotifier, QuranAudioState>(
  QuranAudioNotifier.new,
);
