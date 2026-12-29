import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:path_provider/path_provider.dart';

/// خدمة تحميل وحفظ ملفات التلاوة الصوتية لكل قارئ على الجهاز للعمل 100% بدون إنترنت
class QuranAudioStorageService {
  QuranAudioStorageService();

  Future<Directory?> _reciterDir(QuranReciter reciter) async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/quran_audio/${reciter.id}');
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> localFileFor(
    QuranReciter reciter,
    int surahNumber,
    int ayahNumber,
  ) async {
    final dir = await _reciterDir(reciter);
    if (dir == null) return null;
    return File('${dir.path}/${reciter.localFileNameFor(surahNumber, ayahNumber)}');
  }

  /// إرجاع مسار محلي إن كان الملف محمّلاً، وإلا رابط البث المباشر
  Future<({Uri uri, bool isLocal})> resolvePlaybackSource(
    QuranReciter reciter,
    int surahNumber,
    int ayahNumber,
  ) async {
    final local = await localFileFor(reciter, surahNumber, ayahNumber);
    if (local != null && local.existsSync() && local.lengthSync() > 512) {
      return (uri: Uri.file(local.path), isLocal: true);
    }
    return (
      uri: Uri.parse(reciter.remoteUrlFor(surahNumber, ayahNumber)),
      isLocal: false,
    );
  }

  /// التحقق هل السورة محمّلة بالكامل محلياً لهذا القارئ
  Future<bool> isSurahDownloaded(
    QuranReciter reciter,
    int surahNumber,
    int ayahCount,
  ) async {
    final dir = await _reciterDir(reciter);
    if (dir == null) return false;
    if (reciter.mode == ReciterAudioMode.fullSurah) {
      final f = File('${dir.path}/${reciter.localFileNameFor(surahNumber, 1)}');
      return f.existsSync() && f.lengthSync() > 2048;
    }
    // في وضع آية بآية: فحص أول وآخر آية + العدد الكلي لسرعة عالية
    final prefix = surahNumber.toString().padLeft(3, '0');
    final first = File('${dir.path}/${prefix}001.mp3');
    final last = File(
      '${dir.path}/$prefix${ayahCount.toString().padLeft(3, '0')}.mp3',
    );
    if (!first.existsSync() || !last.existsSync()) return false;
    int count = 0;
    for (int a = 1; a <= ayahCount; a++) {
      final f = File('${dir.path}/$prefix${a.toString().padLeft(3, '0')}.mp3');
      if (f.existsSync() && f.lengthSync() > 512) count++;
    }
    return count == ayahCount;
  }

  /// قائمة أرقام السور المحمّلة محلياً لقارئ محدد
  Future<Set<int>> getDownloadedSurahs(
    QuranReciter reciter,
    List<int> surahAyahCounts,
  ) async {
    final dir = await _reciterDir(reciter);
    if (dir == null || !dir.existsSync()) return const {};

    final existing = <String>{};
    try {
      await for (final entity in dir.list()) {
        if (entity is File && entity.lengthSync() > 512) {
          existing.add(entity.uri.pathSegments.last);
        }
      }
    } catch (_) {
      return const {};
    }

    final result = <int>{};
    for (int s = 1; s <= surahAyahCounts.length; s++) {
      if (!reciter.supportsSurah(s)) continue;
      if (reciter.mode == ReciterAudioMode.fullSurah) {
        if (existing.contains(reciter.localFileNameFor(s, 1))) {
          result.add(s);
        }
      } else {
        final count = surahAyahCounts[s - 1];
        bool allPresent = true;
        for (int a = 1; a <= count; a++) {
          if (!existing.contains(reciter.localFileNameFor(s, a))) {
            allPresent = false;
            break;
          }
        }
        if (allPresent) result.add(s);
      }
    }
    return result;
  }

  /// إجمالي المساحة المستخدمة بالبايت لتلاوات قارئ محدد
  Future<int> getReciterDiskBytes(QuranReciter reciter) async {
    final dir = await _reciterDir(reciter);
    if (dir == null || !dir.existsSync()) return 0;
    int total = 0;
    await for (final entity in dir.list()) {
      if (entity is File) {
        total += entity.lengthSync();
      }
    }
    return total;
  }

  /// تحميل سورة كاملة (آية بآية أو ملف السورة) مع دعم الإلغاء والتقدّم الحي
  Future<void> downloadSurah({
    required QuranReciter reciter,
    required int surahNumber,
    required int ayahCount,
    required void Function(double progress) onProgress,
    required bool Function() isCancelled,
  }) async {
    if (!reciter.supportsSurah(surahNumber)) {
      throw StateError('هذه السورة غير متوفرة لهذا القارئ.');
    }
    final dir = await _reciterDir(reciter);
    if (dir == null) {
      throw StateError('التخزين المحلي غير متاح.');
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      if (reciter.mode == ReciterAudioMode.fullSurah) {
        final outFile = File(
          '${dir.path}/${reciter.localFileNameFor(surahNumber, 1)}',
        );
        if (outFile.existsSync() && outFile.lengthSync() > 2048) {
          onProgress(1.0);
          return;
        }
        await _downloadSingleFile(
          client: client,
          url: reciter.remoteUrlFor(surahNumber, 1),
          outFile: outFile,
          onProgress: onProgress,
          isCancelled: isCancelled,
        );
        return;
      }

      // آية بآية على دفعات متوازية (4 آيات معاً لسرعة فائقة)
      int done = 0;
      const batch = 4;
      for (int start = 1; start <= ayahCount; start += batch) {
        if (isCancelled()) return;
        final end = (start + batch - 1).clamp(1, ayahCount);
        final futures = <Future<void>>[];
        for (int a = start; a <= end; a++) {
          final ayahNum = a;
          futures.add(() async {
            if (isCancelled()) return;
            final outFile = File(
              '${dir.path}/${reciter.localFileNameFor(surahNumber, ayahNum)}',
            );
            if (!outFile.existsSync() || outFile.lengthSync() <= 512) {
              await _downloadSingleFile(
                client: client,
                url: reciter.remoteUrlFor(surahNumber, ayahNum),
                outFile: outFile,
                onProgress: (_) {},
                isCancelled: isCancelled,
              );
            }
            done++;
            onProgress((done / ayahCount).clamp(0.0, 1.0));
          }());
        }
        await Future.wait(futures);
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _downloadSingleFile({
    required HttpClient client,
    required String url,
    required File outFile,
    required void Function(double progress) onProgress,
    required bool Function() isCancelled,
  }) async {
    final tmp = File('${outFile.path}.part');
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set('User-Agent', 'IslamApp/1.3');
    final res = await req.close();
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode} for $url');
    }
    final total = res.contentLength;
    final sink = tmp.openWrite();
    int received = 0;
    try {
      await for (final chunk in res) {
        if (isCancelled()) {
          await sink.close();
          if (tmp.existsSync()) await tmp.delete();
          return;
        }
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress((received / total).clamp(0.0, 0.99));
        }
      }
      await sink.flush();
      await sink.close();
      if (outFile.existsSync()) await outFile.delete();
      await tmp.rename(outFile.path);
      onProgress(1.0);
    } catch (e) {
      await sink.close();
      if (tmp.existsSync()) await tmp.delete();
      rethrow;
    }
  }

  Future<void> deleteSurah(
    QuranReciter reciter,
    int surahNumber,
    int ayahCount,
  ) async {
    final dir = await _reciterDir(reciter);
    if (dir == null || !dir.existsSync()) return;
    if (reciter.mode == ReciterAudioMode.fullSurah) {
      final f = File('${dir.path}/${reciter.localFileNameFor(surahNumber, 1)}');
      if (f.existsSync()) await f.delete();
      return;
    }
    for (int a = 1; a <= ayahCount; a++) {
      final f = File('${dir.path}/${reciter.localFileNameFor(surahNumber, a)}');
      if (f.existsSync()) await f.delete();
    }
  }

  Future<void> deleteReciterAll(QuranReciter reciter) async {
    final dir = await _reciterDir(reciter);
    if (dir != null && dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}
