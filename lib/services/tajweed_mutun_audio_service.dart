import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:alhuda/features/tajweed_mutun/data/datasources/tajweed_mutun_audio_data.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_audio_entities.dart';
import 'package:alhuda/services/alhuda_quran_audio_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

export 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_audio_entities.dart';

/// خدمة التشغيل الصوتي المتزامن لمتون التجويد (تحفة الأطفال والمقدمة الجزرية)
/// تدعم المزامنة مع النص بيتاً ببيت، أوضاع التكرار للحفظ، سرعة القراءة، والتحميل للاستماع بدون نت.
class TajweedMutunAudioService {
  TajweedMutunAudioService._();
  static final TajweedMutunAudioService instance = TajweedMutunAudioService._();

  final ValueNotifier<TajweedMutunAudioState> state =
      ValueNotifier(const TajweedMutunAudioState());

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;

  final Map<String, String> _selectedReciterByBook = {};
  bool _prefsLoaded = false;
  String? _loadedSourceKey; // '${bookId}_${reciterId}_${isLocal}'
  int? _lockedVerseNumber;
  String? _lockedChapterId;
  bool _isSeekingLoop = false;
  DateTime? _lastSeekLoopAt;

  List<MatnReciter> getRecitersForBook(String bookId) =>
      TajweedMutunAudioData.getRecitersForBook(bookId);

  MatnReciter? getSelectedReciter(String bookId) {
    final reciters = getRecitersForBook(bookId);
    if (reciters.isEmpty) return null;
    final savedId = _selectedReciterByBook[bookId];
    if (savedId != null) {
      for (final r in reciters) {
        if (r.id == savedId) return r;
      }
    }
    return reciters.first;
  }

  MatnReciter? get activeReciter {
    final s = state.value;
    if (s.bookId == null) return null;
    final list = getRecitersForBook(s.bookId!);
    for (final r in list) {
      if (r.id == s.reciterId) return r;
    }
    return getSelectedReciter(s.bookId!);
  }

  Future<void> ensurePrefsLoaded() async {
    if (_prefsLoaded) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/alhuda_tajweed_mutun_audio_prefs.json');
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          final recMap = decoded['reciters'];
          if (recMap is Map) {
            recMap.forEach((k, v) {
              if (k is String && v is String) {
                _selectedReciterByBook[k] = v;
              }
            });
          }
          final savedSpeed = decoded['speed'];
          if (savedSpeed is num) {
            state.value = state.value.copyWith(
              speed: savedSpeed.toDouble().clamp(0.75, 1.5),
            );
          }
          final savedVolume = decoded['volume'];
          if (savedVolume is num) {
            state.value = state.value.copyWith(
              volume: savedVolume.toDouble().clamp(0.0, 1.0),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading tajweed mutun audio prefs: $e');
    } finally {
      _prefsLoaded = true;
    }
  }

  Future<void> _savePrefs() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/alhuda_tajweed_mutun_audio_prefs.json');
      await file.writeAsString(
        jsonEncode({
          'reciters': _selectedReciterByBook,
          'speed': state.value.speed,
          'volume': state.value.volume,
        }),
        flush: true,
      );
    } catch (e) {
      debugPrint('Error saving tajweed mutun audio prefs: $e');
    }
  }

  Future<Directory> _getAudioDir() async {
    final appSupport = await getApplicationSupportDirectory();
    final dir = Directory('${appSupport.path}/tajweed_mutun_audio');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _localFileFor(MatnReciter reciter) async {
    final dir = await _getAudioDir();
    return File('${dir.path}/${reciter.fileName}');
  }

  Future<bool> isReciterDownloaded(MatnReciter reciter) async {
    try {
      final file = await _localFileFor(reciter);
      return file.existsSync() && file.lengthSync() > 1024;
    } catch (_) {
      return false;
    }
  }

  Future<void> _applyPlayerVolume(double vol) async {
    try {
      await _player?.setVolume(vol);
    } catch (e) {
      debugPrint('Error applying tajweed mutun audio volume: $e');
    }
  }

  void _ensurePlayer() {
    if (_player != null) return;
    _player = AudioPlayer();
    unawaited(_applyPlayerVolume(state.value.volume));

    _playerStateSub = _player!.playerStateStream.listen((ps) {
      final isLoading = ps.processingState == ProcessingState.loading ||
          ps.processingState == ProcessingState.buffering;

      if (ps.processingState == ProcessingState.completed) {
        _handlePlaybackCompleted();
        return;
      }

      state.value = state.value.copyWith(
        isPlaying: ps.playing,
        isLoading: isLoading,
      );
    });

    _positionSub = _player!.positionStream.listen((pos) {
      _handlePositionTick(pos);
    });

    _durationSub = _player!.durationStream.listen((dur) {
      if (dur != null && dur > Duration.zero) {
        state.value = state.value.copyWith(duration: dur);
      }
    });
  }

  void _handlePositionTick(Duration pos) {
    final s = state.value;
    if (!s.isActive || s.bookId == null) return;
    final reciter = activeReciter;
    final book = TajweedMutunService.instance.getBookById(s.bookId!);
    if (reciter == null || book == null) return;

    // 1. معالجة التكرار (بيت أو باب) إذا كان الصوت قيد التشغيل
    if (s.isPlaying && !_isSeekingLoop) {
      final now = DateTime.now();
      final canLoopSeek = _lastSeekLoopAt == null ||
          now.difference(_lastSeekLoopAt!).inMilliseconds > 600;

      if (canLoopSeek && s.repeatMode == MatnRepeatMode.repeatVerse) {
        final targetVerse = _lockedVerseNumber ?? s.currentVerseNumber;
        if (targetVerse != null) {
          final timing = reciter.timingForVerse(targetVerse);
          if (timing != null && pos.inMilliseconds >= timing.endMs + 120) {
            _loopSeekTo(timing.start);
            return;
          }
        }
      } else if (canLoopSeek && s.repeatMode == MatnRepeatMode.repeatChapter) {
        final chapterId = _lockedChapterId ?? s.currentChapterId;
        if (chapterId != null) {
          final chapter =
              TajweedMutunService.instance.getChapterById(book.id, chapterId);
          if (chapter != null) {
            final range = reciter.chapterRange(chapter);
            if (range != null && pos.inMilliseconds >= range.endMs + 150) {
              _loopSeekTo(Duration(milliseconds: range.startMs));
              return;
            }
          }
        }
      }
    }

    // 2. تحديث البيت والباب النشطين وفق الموضع الزمني
    final timing = reciter.timingForPositionMs(pos.inMilliseconds);
    final verseNumber = timing?.verseNumber;
    String? chapterId = s.currentChapterId;

    if (verseNumber != null) {
      for (final ch in book.chapters) {
        if (verseNumber >= ch.startVerseNumber &&
            verseNumber <= ch.endVerseNumber) {
          chapterId = ch.id;
          break;
        }
      }
    }

    state.value = s.copyWith(
      position: pos,
      currentVerseNumber: verseNumber,
      clearVerse: verseNumber == null && s.currentVerseNumber == null,
      currentChapterId: chapterId,
    );
  }

  Future<void> _loopSeekTo(Duration target) async {
    _isSeekingLoop = true;
    _lastSeekLoopAt = DateTime.now();
    try {
      await _player?.seek(target);
      state.value = state.value.copyWith(position: target);
    } finally {
      _isSeekingLoop = false;
    }
  }

  Future<void> _handlePlaybackCompleted() async {
    final s = state.value;
    final reciter = activeReciter;
    final book = s.bookId != null
        ? TajweedMutunService.instance.getBookById(s.bookId!)
        : null;

    if (reciter != null && book != null) {
      if (s.repeatMode == MatnRepeatMode.repeatVerse) {
        final targetVerse = _lockedVerseNumber ?? s.currentVerseNumber;
        final timing =
            targetVerse != null ? reciter.timingForVerse(targetVerse) : null;
        if (timing != null) {
          await _player?.seek(timing.start);
          await _player?.play();
          return;
        }
      } else if (s.repeatMode == MatnRepeatMode.repeatChapter) {
        final chapterId = _lockedChapterId ?? s.currentChapterId;
        final chapter = chapterId != null
            ? TajweedMutunService.instance.getChapterById(book.id, chapterId)
            : null;
        final range = chapter != null ? reciter.chapterRange(chapter) : null;
        if (range != null) {
          await _player?.seek(Duration(milliseconds: range.startMs));
          await _player?.play();
          return;
        }
      }
    }

    state.value = state.value.copyWith(
      isPlaying: false,
      isLoading: false,
      position: Duration.zero,
    );
  }

  /// بدء التشغيل من بيت محدد داخل منظومة
  Future<void> playFromVerse(
    MatnBook book,
    int verseNumber, {
    String? chapterId,
    MatnReciter? reciterOverride,
  }) async {
    await ensurePrefsLoaded();

    // إيقاف تلاوة المصحف إن كانت تعمل لتفادي تداخل الأصوات
    if (AlhudaQuranAudioService.instance.state.value.isPlaying) {
      AlhudaQuranAudioService.instance.stop();
    }

    final reciter = reciterOverride ?? getSelectedReciter(book.id);
    if (reciter == null) return;

    final resolvedChapterId = chapterId ?? _findChapterId(book, verseNumber);
    _lockedVerseNumber = verseNumber;
    _lockedChapterId = resolvedChapterId;

    final timing = reciter.timingForVerse(verseNumber);
    final targetPos = timing?.start ?? Duration.zero;
    final isLocal = await isReciterDownloaded(reciter);

    state.value = state.value.copyWith(
      isActive: true,
      isLoading: true,
      isDownloadedOffline: isLocal,
      bookId: book.id,
      reciterId: reciter.id,
      currentVerseNumber: verseNumber,
      currentChapterId: resolvedChapterId,
      position: targetPos,
      duration: Duration(seconds: reciter.durationSeconds),
      clearError: true,
    );

    _ensurePlayer();

    try {
      final sourceKey = '${book.id}_${reciter.id}_$isLocal';
      if (_loadedSourceKey != sourceKey) {
        if (isLocal) {
          final file = await _localFileFor(reciter);
          await _player!.setFilePath(file.path);
        } else {
          await _player!.setUrl(reciter.audioUrl);
        }
        _loadedSourceKey = sourceKey;
        await _player!.setSpeed(state.value.speed);
      }

      await _player!.seek(targetPos);
      await _applyPlayerVolume(state.value.volume);
      unawaited(_player!.play());
    } catch (e) {
      debugPrint('Error playing tajweed matn audio: $e');
      _loadedSourceKey = null;
      state.value = state.value.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage:
            'تعذّر تشغيل الصوت؛ تحقق من الاتصال بالإنترنت أو حمّل المتن للاستماع بدون نت.',
      );
    }
  }

  Future<void> playChapter(MatnBook book, MatnChapter chapter) =>
      playFromVerse(
        book,
        chapter.startVerseNumber,
        chapterId: chapter.id,
      );

  Future<void> playFullBook(MatnBook book) => playFromVerse(book, 1);

  String? _findChapterId(MatnBook book, int verseNumber) {
    for (final ch in book.chapters) {
      if (verseNumber >= ch.startVerseNumber &&
          verseNumber <= ch.endVerseNumber) {
        return ch.id;
      }
    }
    return book.chapters.isNotEmpty ? book.chapters.first.id : null;
  }

  Future<void> togglePlayPause() async {
    if (_player == null) {
      final s = state.value;
      if (s.bookId != null) {
        final book = TajweedMutunService.instance.getBookById(s.bookId!);
        if (book != null) {
          await playFromVerse(book, s.currentVerseNumber ?? 1);
        }
      }
      return;
    }

    if (_player!.playing) {
      await _player!.pause();
    } else {
      if (_player!.processingState == ProcessingState.completed) {
        await _player!.seek(Duration.zero);
      }
      await _player!.play();
    }
  }

  Future<void> seekTo(Duration position) async {
    if (_player == null) return;
    await _player!.seek(position);
    _handlePositionTick(position);
  }

  Future<void> skipNextVerse() async {
    final s = state.value;
    if (s.bookId == null) return;
    final book = TajweedMutunService.instance.getBookById(s.bookId!);
    if (book == null) return;
    final current = s.currentVerseNumber ?? 1;
    final next = (current + 1).clamp(1, book.totalVersesCount);
    await playFromVerse(book, next);
  }

  Future<void> skipPreviousVerse() async {
    final s = state.value;
    if (s.bookId == null) return;
    final book = TajweedMutunService.instance.getBookById(s.bookId!);
    if (book == null) return;
    final current = s.currentVerseNumber ?? 1;
    final prev = (current - 1).clamp(1, book.totalVersesCount);
    await playFromVerse(book, prev);
  }

  Future<void> selectReciter(MatnBook book, MatnReciter reciter) async {
    await ensurePrefsLoaded();
    _selectedReciterByBook[book.id] = reciter.id;
    await _savePrefs();

    final isLocal = await isReciterDownloaded(reciter);
    final s = state.value;
    if (s.isActive && s.bookId == book.id) {
      final resumeVerse = s.currentVerseNumber ?? 1;
      _loadedSourceKey = null;
      await playFromVerse(
        book,
        resumeVerse,
        chapterId: s.currentChapterId,
        reciterOverride: reciter,
      );
    } else {
      state.value = s.copyWith(
        reciterId: reciter.id,
        isDownloadedOffline: isLocal,
      );
    }
  }

  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(0.75, 1.5);
    state.value = state.value.copyWith(speed: clamped);
    await _player?.setSpeed(clamped);
    await _savePrefs();
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    state.value = state.value.copyWith(volume: clamped);
    await _applyPlayerVolume(clamped);
    await _savePrefs();
  }

  void cycleRepeatMode() {
    final s = state.value;
    final nextMode = s.repeatMode.next;
    if (nextMode == MatnRepeatMode.repeatVerse) {
      _lockedVerseNumber = s.currentVerseNumber ?? 1;
    } else if (nextMode == MatnRepeatMode.repeatChapter) {
      _lockedChapterId = s.currentChapterId;
    }
    state.value = s.copyWith(repeatMode: nextMode);
  }

  void toggleAutoScroll() {
    state.value = state.value.copyWith(autoScroll: !state.value.autoScroll);
  }

  void clearError() {
    if (state.value.errorMessage != null) {
      state.value = state.value.copyWith(clearError: true);
    }
  }

  /// تحميل الملف الصوتي للقارئ للاستماع بدون اتصال بالإنترنت
  Future<bool> downloadReciterAudio(MatnReciter reciter) async {
    if (state.value.isDownloading) return false;
    if (await isReciterDownloaded(reciter)) {
      if (state.value.reciterId == reciter.id) {
        state.value = state.value.copyWith(isDownloadedOffline: true);
      }
      return true;
    }

    state.value = state.value.copyWith(
      isDownloading: true,
      downloadProgress: 0.0,
      clearError: true,
    );

    final client = HttpClient();
    File? tempFile;
    try {
      final finalFile = await _localFileFor(reciter);
      tempFile = File('${finalFile.path}.part');
      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final request = await client.getUrl(Uri.parse(reciter.audioUrl));
      final response = await request.close();
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException('HTTP ${response.statusCode}');
      }

      final total = response.contentLength;
      var received = 0;
      final sink = tempFile.openWrite();

      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            state.value = state.value.copyWith(
              downloadProgress: (received / total).clamp(0.0, 1.0),
            );
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tempFile.rename(finalFile.path);

      final isSameActive = state.value.reciterId == reciter.id;
      if (isSameActive) {
        _loadedSourceKey = null;
      }

      state.value = state.value.copyWith(
        isDownloading: false,
        clearDownloadProgress: true,
        isDownloadedOffline: isSameActive ? true : state.value.isDownloadedOffline,
      );
      return true;
    } catch (e) {
      debugPrint('Error downloading tajweed matn audio: $e');
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
      state.value = state.value.copyWith(
        isDownloading: false,
        clearDownloadProgress: true,
        errorMessage: 'تعذّر تنزيل الصوت؛ يرجى التحقق من الاتصال بالإنترنت.',
      );
      return false;
    } finally {
      client.close();
    }
  }

  Future<void> deleteReciterAudio(MatnReciter reciter) async {
    try {
      final file = await _localFileFor(reciter);
      if (await file.exists()) {
        await file.delete();
      }
      if (state.value.reciterId == reciter.id) {
        _loadedSourceKey = null;
        state.value = state.value.copyWith(isDownloadedOffline: false);
      }
    } catch (e) {
      debugPrint('Error deleting cached audio: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
    _lockedVerseNumber = null;
    _lockedChapterId = null;
    state.value = TajweedMutunAudioState(
      speed: state.value.speed,
      volume: state.value.volume,
      autoScroll: state.value.autoScroll,
    );
  }

  /// تنظيف للاختبارات
  @visibleForTesting
  Future<void> disposePlayerForTest() async {
    await _playerStateSub?.cancel();
    await _positionSub?.cancel();
    await _durationSub?.cancel();
    await _player?.dispose();
    _player = null;
    _loadedSourceKey = null;
    _lockedVerseNumber = null;
    _lockedChapterId = null;
    state.value = const TajweedMutunAudioState();
  }
}
