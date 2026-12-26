import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';

/// أوضاع التكرار أثناء الاستماع لمتون التجويد
enum MatnRepeatMode {
  none('متصل'),
  repeatVerse('تكرار البيت'),
  repeatChapter('تكرار الباب');

  final String label;
  const MatnRepeatMode(this.label);

  MatnRepeatMode get next {
    switch (this) {
      case MatnRepeatMode.none:
        return MatnRepeatMode.repeatVerse;
      case MatnRepeatMode.repeatVerse:
        return MatnRepeatMode.repeatChapter;
      case MatnRepeatMode.repeatChapter:
        return MatnRepeatMode.none;
    }
  }
}

/// توقيت بيت شعري واحد بالميلي ثانية داخل التسجيل الصوتي
class MatnVerseTiming {
  final int verseNumber;
  final int startMs;
  final int endMs;

  const MatnVerseTiming({
    required this.verseNumber,
    required this.startMs,
    required this.endMs,
  });

  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);
}

/// نموذج قارئ لمتون التجويد مع رابط التلاوة وجدول توقيت الأبيات
class MatnReciter {
  final String id;
  final String bookId;
  final String nameAr;
  final String subtitle;
  final String audioUrl;
  final String fileName;
  final int durationSeconds;
  final bool isExactVerseSynced;
  final List<MatnVerseTiming> verseTimings;

  const MatnReciter({
    required this.id,
    required this.bookId,
    required this.nameAr,
    required this.subtitle,
    required this.audioUrl,
    required this.fileName,
    required this.durationSeconds,
    required this.isExactVerseSynced,
    required this.verseTimings,
  });

  /// إيجاد توقيت بيت محدد
  MatnVerseTiming? timingForVerse(int verseNumber) {
    final idx = verseNumber - 1;
    if (idx >= 0 &&
        idx < verseTimings.length &&
        verseTimings[idx].verseNumber == verseNumber) {
      return verseTimings[idx];
    }
    for (final t in verseTimings) {
      if (t.verseNumber == verseNumber) return t;
    }
    return null;
  }

  /// إيجاد البيت النشط عند موضع زمني محدد بالميلي ثانية باستخدام البحث الثنائي
  MatnVerseTiming? timingForPositionMs(int posMs) {
    if (verseTimings.isEmpty) return null;
    if (posMs < verseTimings.first.startMs) return null;

    var low = 0;
    var high = verseTimings.length - 1;
    MatnVerseTiming? candidate;

    while (low <= high) {
      final mid = (low + high) >> 1;
      final item = verseTimings[mid];
      if (posMs >= item.startMs) {
        candidate = item;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    if (candidate == null) return null;
    // إذا كنا في فجوة الصمت بين بيتين نحتفظ بالبيت المنقضي توّاً حتى يبدأ البيت التالي،
    // وبعد انتهاء آخر بيت بهامش بسيط نُنهي التظليل.
    if (candidate == verseTimings.last && posMs > candidate.endMs + 1500) {
      return null;
    }
    return candidate;
  }

  /// نطاق الوقت الخاص بباب كامل (بداية أول بيت ونهاية آخر بيت فيه)
  ({int startMs, int endMs})? chapterRange(MatnChapter chapter) {
    if (chapter.verses.isEmpty) return null;
    final first = timingForVerse(chapter.startVerseNumber);
    final last = timingForVerse(chapter.endVerseNumber);
    if (first == null || last == null) return null;
    return (startMs: first.startMs, endMs: last.endMs);
  }
}

/// حالة مشغل الصوت المتزامن لمتون التجويد
class TajweedMutunAudioState {
  final bool isActive;
  final bool isLoading;
  final bool isPlaying;
  final bool isDownloading;
  final double? downloadProgress;
  final bool isDownloadedOffline;
  final String? bookId;
  final String? reciterId;
  final int? currentVerseNumber;
  final String? currentChapterId;
  final Duration position;
  final Duration duration;
  final double speed;
  final double volume;
  final MatnRepeatMode repeatMode;
  final bool autoScroll;
  final String? errorMessage;

  const TajweedMutunAudioState({
    this.isActive = false,
    this.isLoading = false,
    this.isPlaying = false,
    this.isDownloading = false,
    this.downloadProgress,
    this.isDownloadedOffline = false,
    this.bookId,
    this.reciterId,
    this.currentVerseNumber,
    this.currentChapterId,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.volume = AppConstants.defaultVolume,
    this.repeatMode = MatnRepeatMode.none,
    this.autoScroll = true,
    this.errorMessage,
  });

  TajweedMutunAudioState copyWith({
    bool? isActive,
    bool? isLoading,
    bool? isPlaying,
    bool? isDownloading,
    double? downloadProgress,
    bool clearDownloadProgress = false,
    bool? isDownloadedOffline,
    String? bookId,
    String? reciterId,
    int? currentVerseNumber,
    bool clearVerse = false,
    String? currentChapterId,
    bool clearChapter = false,
    Duration? position,
    Duration? duration,
    double? speed,
    double? volume,
    MatnRepeatMode? repeatMode,
    bool? autoScroll,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TajweedMutunAudioState(
      isActive: isActive ?? this.isActive,
      isLoading: isLoading ?? this.isLoading,
      isPlaying: isPlaying ?? this.isPlaying,
      isDownloading: isDownloading ?? this.isDownloading,
      downloadProgress: clearDownloadProgress
          ? null
          : (downloadProgress ?? this.downloadProgress),
      isDownloadedOffline: isDownloadedOffline ?? this.isDownloadedOffline,
      bookId: bookId ?? this.bookId,
      reciterId: reciterId ?? this.reciterId,
      currentVerseNumber: clearVerse
          ? null
          : (currentVerseNumber ?? this.currentVerseNumber),
      currentChapterId: clearChapter
          ? null
          : (currentChapterId ?? this.currentChapterId),
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      repeatMode: repeatMode ?? this.repeatMode,
      autoScroll: autoScroll ?? this.autoScroll,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
