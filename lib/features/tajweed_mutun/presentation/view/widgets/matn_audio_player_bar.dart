import 'package:alhuda/core/constants/app_colors.dart';
import 'package:alhuda/core/utils/adaptive_layout_helper.dart';
import 'package:alhuda/core/utils/app_snackbar.dart';
import 'package:alhuda/services/tajweed_mutun_audio_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

String _formatDuration(Duration d) {
  final totalSeconds = d.inSeconds.clamp(0, 35999);
  final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final secs = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$mins:$secs';
}

/// نافذة اختيار القارئ وتحميل التلاوة للاستماع بدون إنترنت
Future<void> showMatnReciterSheet(
  BuildContext context, {
  required MatnBook book,
}) async {
  HapticFeedback.lightImpact();
  final audio = TajweedMutunAudioService.instance;
  await audio.ensurePrefsLoaded();
  if (!context.mounted) return;

  final reciters = audio.getRecitersForBook(book.id);
  final downloadedMap = <String, bool>{};
  for (final r in reciters) {
    downloadedMap[r.id] = await audio.isReciterDownloaded(r);
  }
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return ValueListenableBuilder<TajweedMutunAudioState>(
            valueListenable: audio.state,
            builder: (ctx, audioState, _) {
              final selected = audio.getSelectedReciter(book.id);
              final isDark = Theme.of(ctx).brightness == Brightness.dark;

              return Directionality(
                textDirection: TextDirection.rtl,
                child: AdaptiveSheetWrapper(
                  maxSheetWidth: 600,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(24.r)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(isDark ? 90 : 30),
                          blurRadius: 16,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 22.h),
                    child: SafeArea(
                      top: false,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 40.w,
                                height: 4.h,
                                decoration: BoxDecoration(
                                  color: AppColors.textSecondary.withAlpha(60),
                                  borderRadius: BorderRadius.circular(2.r),
                                ),
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Row(
                              children: [
                                Icon(
                                  Icons.record_voice_over_rounded,
                                  color: AppColors.primary,
                                  size: 22.sp,
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    'اختر القارئ — ${book.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Almarai',
                                      fontSize: 15.5.sp,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textSecondary,
                                    size: 20.sp,
                                  ),
                                  onPressed: () => Navigator.pop(sheetCtx),
                                ),
                              ],
                            ),
                            SizedBox(height: 8.h),
                            for (final reciter in reciters)
                              _buildReciterTile(
                                ctx: ctx,
                                book: book,
                                reciter: reciter,
                                isSelected: selected?.id == reciter.id,
                                isDownloaded: downloadedMap[reciter.id] ?? false,
                                isDownloading: audioState.isDownloading,
                                downloadProgress: audioState.downloadProgress,
                                onSelect: () async {
                                  Navigator.pop(sheetCtx);
                                  await audio.selectReciter(book, reciter);
                                },
                                onDownloadOrDelete: () async {
                                  final isDl =
                                      downloadedMap[reciter.id] ?? false;
                                  if (isDl) {
                                    await audio.deleteReciterAudio(reciter);
                                    downloadedMap[reciter.id] = false;
                                    setSheetState(() {});
                                  } else {
                                    final ok =
                                        await audio.downloadReciterAudio(reciter);
                                    downloadedMap[reciter.id] = ok;
                                    setSheetState(() {});
                                    if (ctx.mounted && ok) {
                                      AppSnackBar.show(
                                        ctx,
                                        backgroundColor: Colors.green.shade800,
                                        content: Text(
                                          'تم تحميل صوت ${reciter.nameAr} للاستماع بدون نت',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'Almarai',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
}

Widget _buildReciterTile({
  required BuildContext ctx,
  required MatnBook book,
  required MatnReciter reciter,
  required bool isSelected,
  required bool isDownloaded,
  required bool isDownloading,
  required double? downloadProgress,
  required VoidCallback onSelect,
  required VoidCallback onDownloadOrDelete,
}) {
  final isDark = Theme.of(ctx).brightness == Brightness.dark;
  return Container(
    margin: EdgeInsets.only(bottom: 10.h),
    decoration: BoxDecoration(
      color: isSelected
          ? AppColors.primary.withAlpha(isDark ? 35 : 18)
          : AppColors.background,
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(
        color: isSelected ? AppColors.primary : AppColors.border,
        width: isSelected ? 1.4 : 1.0,
      ),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: onSelect,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
                size: 20.sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            reciter.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Almarai',
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          _formatDuration(
                            Duration(seconds: reciter.durationSeconds),
                          ),
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 10.5.sp,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      reciter.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: 11.sp,
                        color: reciter.isExactVerseSynced
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 6.w),
              if (isDownloading && downloadProgress != null)
                SizedBox(
                  width: 24.w,
                  height: 24.w,
                  child: CircularProgressIndicator(
                    value: downloadProgress,
                    strokeWidth: 2.5,
                    color: AppColors.primary,
                  ),
                )
              else
                IconButton(
                  tooltip: isDownloaded
                      ? 'حذف الصوت المحمّل'
                      : 'تحميل للاستماع بدون نت',
                  icon: Icon(
                    isDownloaded
                        ? Icons.offline_pin_rounded
                        : Icons.download_for_offline_outlined,
                    color: isDownloaded
                        ? (isDark
                            ? Colors.green.shade300
                            : Colors.green.shade700)
                        : AppColors.primary,
                    size: 22.sp,
                  ),
                  onPressed: onDownloadOrDelete,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// شريط المشغل الصوتي المتزامن داخل صفحة القراءة أو كشريط مصغر في الفهارس
class MatnAudioPlayerBar extends StatelessWidget {
  final MatnBook book;
  final MatnChapter? currentChapter;
  final bool isCompact;
  final VoidCallback? onOpenReading;

  const MatnAudioPlayerBar({
    super.key,
    required this.book,
    this.currentChapter,
    this.isCompact = false,
    this.onOpenReading,
  });

  static const List<double> _speeds = [0.75, 1.0, 1.25, 1.5];

  void _cycleSpeed(TajweedMutunAudioService audio, double current) {
    HapticFeedback.selectionClick();
    final idx = _speeds.indexWhere((s) => (s - current).abs() < 0.05);
    final next = _speeds[(idx + 1) % _speeds.length];
    audio.setSpeed(next);
  }

  @override
  Widget build(BuildContext context) {
    final audio = TajweedMutunAudioService.instance;

    return ValueListenableBuilder<TajweedMutunAudioState>(
      valueListenable: audio.state,
      builder: (context, audioState, _) {
        final isSameBook = audioState.isActive && audioState.bookId == book.id;
        final reciter =
            audio.activeReciter ?? audio.getSelectedReciter(book.id);

        if (isCompact && !audioState.isActive) {
          return const SizedBox.shrink();
        }

        final displayBook = audioState.bookId != null
            ? (TajweedMutunService.instance.getBookById(audioState.bookId!) ??
                book)
            : book;
        final displayReciter = audioState.bookId != null
            ? (audio.activeReciter ??
                audio.getSelectedReciter(displayBook.id))
            : reciter;

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final totalMs =
            audioState.duration.inMilliseconds > 0
                ? audioState.duration.inMilliseconds
                : (displayReciter?.durationSeconds ?? 1) * 1000;
        final posMs = audioState.position.inMilliseconds.clamp(0, totalMs);

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(20.r),
              ),
              border: Border(
                top: BorderSide(color: AppColors.primary.withAlpha(55)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 90 : 25),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 8.h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // رسالة خطأ واضحة عند تعذر الاتصال
                    if (audioState.errorMessage != null) ...[
                      Container(
                        margin: EdgeInsets.only(bottom: 6.h),
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 6.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.withAlpha(isDark ? 45 : 22),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.wifi_off_rounded,
                              size: 19.sp,
                              color: isDark
                                  ? Colors.red.shade300
                                  : Colors.red.shade700,
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                audioState.errorMessage!,
                                style: TextStyle(
                                  fontFamily: 'Almarai',
                                  fontSize: 11.sp,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 19.sp,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: audio.clearError,
                            ),
                          ],
                        ),
                      ),
                    ],

                    // شريط معلومات القارئ والبيت الحالي
                    Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(10.r),
                          onTap: () =>
                              showMatnReciterSheet(context, book: displayBook),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 4.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary
                                  .withAlpha(isDark ? 35 : 16),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.record_voice_over_rounded,
                                  size: 17.sp,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 5.w),
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: 135.w),
                                  child: Text(
                                    displayReciter?.nameAr ?? 'اختر القارئ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Almarai',
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18.sp,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: InkWell(
                            onTap: isCompact ? onOpenReading : null,
                            child: Text(
                              isSameBook && audioState.currentVerseNumber != null
                                  ? '${isCompact ? "${displayBook.title} • " : ""}البيت ${audioState.currentVerseNumber}'
                                  : (isCompact && audioState.currentVerseNumber != null
                                      ? '${displayBook.title} • البيت ${audioState.currentVerseNumber}'
                                      : (currentChapter != null
                                          ? 'استماع: ${currentChapter!.title}'
                                          : 'استماع متزامن للمتن')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        if (isSameBook || isCompact) ...[
                          Text(
                            '${_formatDuration(Duration(milliseconds: posMs))} / ${_formatDuration(Duration(milliseconds: totalMs))}',
                            style: TextStyle(
                              fontFamily: 'Almarai',
                              fontSize: 10.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),

                    // شريط التمرير الصوتي
                    if (isSameBook || (isCompact && audioState.isActive))
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6.0,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12.0,
                          ),
                          activeTrackColor: AppColors.primary,
                          inactiveTrackColor: AppColors.primary.withAlpha(40),
                          thumbColor: AppColors.primary,
                        ),
                        child: Slider(
                          value: posMs.toDouble(),
                          min: 0.0,
                          max: totalMs.toDouble().clamp(1.0, double.infinity),
                          onChanged: (v) {
                            audio.seekTo(Duration(milliseconds: v.round()));
                          },
                        ),
                      )
                    else
                      SizedBox(height: 6.h),

                    // أزرار التحكم (التشغيل، التنقل، التكرار، السرعة، التتبع، التحميل)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4.w,
                      runSpacing: 4.h,
                      children: [
                        // السابق (في العربية اليمين هو السابق)
                        IconButton(
                          tooltip: 'البيت السابق',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.all(4.r),
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          icon: Icon(
                            Icons.skip_next_rounded,
                            size: 24.sp,
                            color: AppColors.primary,
                          ),
                          onPressed:
                              isSameBook ? audio.skipPreviousVerse : null,
                        ),

                        // تشغيل / إيقاف مؤقت
                        Material(
                          color: AppColors.primary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              if (isSameBook || isCompact) {
                                audio.togglePlayPause();
                              } else if (currentChapter != null) {
                                audio.playChapter(book, currentChapter!);
                              } else {
                                audio.playFullBook(book);
                              }
                            },
                            child: SizedBox(
                              width: 40.w,
                              height: 40.w,
                              child: Center(
                                child: audioState.isLoading
                                    ? SizedBox(
                                        width: 18.w,
                                        height: 18.w,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: AppColors.onPrimary,
                                        ),
                                      )
                                    : Icon(
                                        (isSameBook || isCompact) &&
                                                audioState.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: AppColors.onPrimary,
                                        size: 26.sp,
                                      ),
                              ),
                            ),
                          ),
                        ),

                        // التالي
                        IconButton(
                          tooltip: 'البيت التالي',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.all(4.r),
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          icon: Icon(
                            Icons.skip_previous_rounded,
                            size: 24.sp,
                            color: AppColors.primary,
                          ),
                          onPressed: isSameBook ? audio.skipNextVerse : null,
                        ),

                        // وضع التكرار (متصل / تكرار البيت / تكرار الباب)
                        InkWell(
                          borderRadius: BorderRadius.circular(10.r),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            audio.cycleRepeatMode();
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: audioState.repeatMode != MatnRepeatMode.none
                                  ? AppColors.primary
                                  : AppColors.primary.withAlpha(18),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  audioState.repeatMode ==
                                          MatnRepeatMode.repeatVerse
                                      ? Icons.repeat_one_rounded
                                      : Icons.repeat_rounded,
                                  size: 18.sp,
                                  color: audioState.repeatMode !=
                                          MatnRepeatMode.none
                                      ? AppColors.onPrimary
                                      : AppColors.primary,
                                ),
                                SizedBox(width: 4.w),
                                Text(
                                  audioState.repeatMode.label,
                                  style: TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.bold,
                                    color: audioState.repeatMode !=
                                            MatnRepeatMode.none
                                        ? AppColors.onPrimary
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // سرعة القراءة
                        InkWell(
                          borderRadius: BorderRadius.circular(10.r),
                          onTap: () => _cycleSpeed(audio, audioState.speed),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(18),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              '${audioState.speed}x',
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),

                        if (!isCompact)
                          IconButton(
                            tooltip: audioState.autoScroll
                                ? 'إيقاف التمرير التلقائي'
                                : 'تفعيل التمرير التلقائي',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.all(4.r),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            icon: Icon(
                              audioState.autoScroll
                                  ? Icons.sync_rounded
                                  : Icons.sync_disabled_rounded,
                              size: 21.sp,
                              color: audioState.autoScroll
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                            onPressed: audio.toggleAutoScroll,
                          ),

                        // تحميل بدون نت
                        if (displayReciter != null)
                          audioState.isDownloading &&
                                  audioState.downloadProgress != null
                              ? Padding(
                                  padding: EdgeInsets.all(6.r),
                                  child: SizedBox(
                                    width: 18.w,
                                    height: 18.w,
                                    child: CircularProgressIndicator(
                                      value: audioState.downloadProgress,
                                      strokeWidth: 2.2,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                )
                              : IconButton(
                                  tooltip: audioState.isDownloadedOffline
                                      ? 'محمّل للاستماع بدون نت'
                                      : 'تحميل للاستماع بدون نت',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.all(4.r),
                                  constraints: const BoxConstraints(
                                    minWidth: 34,
                                    minHeight: 34,
                                  ),
                                  icon: Icon(
                                    audioState.isDownloadedOffline
                                        ? Icons.offline_pin_rounded
                                        : Icons.download_for_offline_outlined,
                                    size: 22.sp,
                                    color: audioState.isDownloadedOffline
                                        ? (isDark
                                            ? Colors.green.shade300
                                            : Colors.green.shade700)
                                        : AppColors.primary,
                                  ),
                                  onPressed: () async {
                                    final ok = await audio
                                        .downloadReciterAudio(displayReciter);
                                    if (context.mounted && ok) {
                                      AppSnackBar.show(
                                        context,
                                        backgroundColor: Colors.green.shade800,
                                        content: Text(
                                          'تم حفظ صوت ${displayReciter.nameAr} بدون نت',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'Almarai',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),

                        // إغلاق المشغل
                        if (audioState.isActive)
                          IconButton(
                            tooltip: 'إيقاف وإغلاق المشغل',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.all(4.r),
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 21.sp,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: audio.stop,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
