import 'package:alhuda/core/constants/app_colors.dart';
import 'package:alhuda/core/utils/adaptive_layout_helper.dart';
import 'package:alhuda/core/utils/app_snackbar.dart';
import 'package:alhuda/core/view/widgets/font_size_bottom_sheet.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_audio_player_bar.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_verse_card.dart';
import 'package:alhuda/services/font_size_service.dart';
import 'package:alhuda/services/tajweed_mutun_audio_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// صفحة قراءة باب محدد أو المتن كاملاً مع التلاوة الصوتية المتزامنة مع النص
class MatnChapterPage extends StatefulWidget {
  final MatnBook book;
  final MatnChapter? chapter;
  final bool showFullPoem;
  final int? highlightVerseNumber;
  final bool autoPlay;

  const MatnChapterPage({
    super.key,
    required this.book,
    this.chapter,
    this.showFullPoem = false,
    this.highlightVerseNumber,
    this.autoPlay = false,
  }) : assert(
          chapter != null || showFullPoem,
          'Either chapter must be provided or showFullPoem must be true.',
        );

  @override
  State<MatnChapterPage> createState() => _MatnChapterPageState();
}

class _MatnChapterPageState extends State<MatnChapterPage> {
  final TajweedMutunService _service = TajweedMutunService.instance;
  final TajweedMutunAudioService _audio = TajweedMutunAudioService.instance;
  late int _currentChapterIndex;
  bool _showNotes = true;
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _verseKeys = {};
  int? _lastSyncedVerseNumber;
  String? _lastSyncedChapterId;

  @override
  void initState() {
    super.initState();
    _currentChapterIndex = widget.chapter == null
        ? 0
        : widget.book.chapters
            .indexWhere((c) => c.id == widget.chapter!.id)
            .clamp(0, widget.book.chapters.length - 1);

    _audio.state.addListener(_onAudioStateChanged);

    _service.ensureUserDataLoaded().then((_) {
      if (mounted) setState(() {});
    });

    if (widget.autoPlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.highlightVerseNumber != null) {
          _audio.playFromVerse(
            widget.book,
            widget.highlightVerseNumber!,
            chapterId: widget.showFullPoem ? null : _activeChapter.id,
          );
        } else if (widget.showFullPoem) {
          _audio.playFullBook(widget.book);
        } else {
          _audio.playChapter(widget.book, _activeChapter);
        }
      });
    }
  }

  @override
  void dispose() {
    _audio.state.removeListener(_onAudioStateChanged);
    _scrollController.dispose();
    super.dispose();
  }

  MatnChapter get _activeChapter => widget.book.chapters[_currentChapterIndex];

  void _onAudioStateChanged() {
    if (!mounted) return;
    final s = _audio.state.value;
    if (!s.isActive || s.bookId != widget.book.id) return;

    // في وضع الباب المفرد: إذا انتقلت التلاوة تلقائياً للباب التالي أثناء التشغيل، نحدّث الباب المعروض
    if (!widget.showFullPoem &&
        s.isPlaying &&
        s.currentChapterId != null &&
        s.currentChapterId != _lastSyncedChapterId &&
        s.currentChapterId != _activeChapter.id) {
      final newIdx = widget.book.chapters
          .indexWhere((c) => c.id == s.currentChapterId);
      if (newIdx != -1) {
        _lastSyncedChapterId = s.currentChapterId;
        setState(() {
          _currentChapterIndex = newIdx;
        });
      }
    } else if (s.currentChapterId != null) {
      _lastSyncedChapterId = s.currentChapterId;
    }

    // تمرير تلقائي سلس نحو البيت المقروء حالياً
    final vNum = s.currentVerseNumber;
    if (s.autoScroll &&
        vNum != null &&
        vNum != _lastSyncedVerseNumber &&
        (s.isPlaying || s.isLoading)) {
      _lastSyncedVerseNumber = vNum;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToVerse(vNum);
      });
    }
  }

  void _scrollToVerse(int verseNumber) {
    if (!mounted || !_scrollController.hasClients) return;
    final ctx = _verseKeys[verseNumber]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        alignment: 0.25,
      );
      return;
    }

    // في حال كان البيت خارج نطاق العرض الحالي، نمرّر تقريبياً ثم نضبط الدقة في الإطار التالي
    final displayedVerses = widget.showFullPoem
        ? widget.book.allVerses
        : _activeChapter.verses;
    final idx = displayedVerses.indexWhere((v) => v.number == verseNumber);
    if (idx != -1 && displayedVerses.isNotEmpty) {
      final maxExtent = _scrollController.position.maxScrollExtent;
      final ratio = idx / displayedVerses.length;
      final approxOffset = (maxExtent * ratio).clamp(0.0, maxExtent);
      _scrollController.jumpTo(approxOffset);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final refinedCtx = _verseKeys[verseNumber]?.currentContext;
        if (refinedCtx != null && mounted) {
          Scrollable.ensureVisible(
            refinedCtx,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: 0.25,
          );
        }
      });
    }
  }

  GlobalKey _keyForVerse(int verseNumber) =>
      _verseKeys.putIfAbsent(verseNumber, GlobalKey.new);

  void _copyContent() {
    final buffer = StringBuffer();
    if (widget.showFullPoem) {
      buffer.writeln('【 ${widget.book.fullTitle} 】');
      buffer.writeln('نظم: ${widget.book.author}\n');
      for (final ch in widget.book.chapters) {
        buffer.writeln('— ${ch.title} —');
        for (final v in ch.verses) {
          buffer.writeln('(${v.number}) ${v.sadr} * ${v.ajuz}');
        }
        buffer.writeln();
      }
    } else {
      final ch = _activeChapter;
      buffer.writeln('【 ${widget.book.title} - ${ch.title} 】\n');
      for (final v in ch.verses) {
        buffer.writeln('(${v.number}) ${v.sadr} * ${v.ajuz}');
      }
    }
    buffer.writeln('المصدر: تطبيق الهُدى');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    HapticFeedback.selectionClick();
    AppSnackBar.show(
      context,
      backgroundColor: AppColors.primary,
      content: Text(
        widget.showFullPoem
            ? 'تم نسخ متن ${widget.book.title} كاملاً'
            : 'تم نسخ أبيات ${_activeChapter.title}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontFamily: 'Almarai'),
      ),
    );
  }

  Future<void> _toggleBookmark(MatnChapter chapter, MatnVerse verse) async {
    final added = await _service.toggleBookmark(
      book: widget.book,
      chapter: chapter,
      verse: verse,
    );
    if (!mounted) return;
    setState(() {});
    AppSnackBar.show(
      context,
      backgroundColor: added ? Colors.green.shade800 : AppColors.primary,
      content: Text(
        added ? 'تم حفظ البيت في المفضلة' : 'تمت إزالة البيت من المفضلة',
        textAlign: TextAlign.center,
        style: const TextStyle(fontFamily: 'Almarai'),
      ),
    );
  }

  Future<void> _toggleMemorized(MatnVerse verse) async {
    await _service.toggleMemorized(verse.id);
    if (mounted) setState(() {});
  }

  void _handleVersePlayTap(MatnChapter chapter, MatnVerse verse) {
    final s = _audio.state.value;
    final isCurrentlyPlayingThis = s.isActive &&
        s.bookId == widget.book.id &&
        s.currentVerseNumber == verse.number &&
        s.isPlaying;
    if (isCurrentlyPlayingThis) {
      _audio.togglePlayPause();
    } else {
      _audio.playFromVerse(
        widget.book,
        verse.number,
        chapterId: chapter.id,
      );
    }
  }

  void _goToChapter(int index) {
    if (index < 0 || index >= widget.book.chapters.length) return;
    HapticFeedback.lightImpact();
    setState(() {
      _currentChapterIndex = index;
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chaptersToRender =
        widget.showFullPoem ? widget.book.chapters : [_activeChapter];

    final pageTitle =
        widget.showFullPoem ? widget.book.title : _activeChapter.title;

    return FeatureFontScope(
      feature: AppFeature.tajweedMutun,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.primary,
                size: 20.sp,
              ),
              tooltip: 'رجوع',
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pageTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  widget.showFullPoem
                      ? '${widget.book.totalVersesCount} بيتاً • ${widget.book.chaptersCount} أبواب'
                      : '${widget.book.title} • الأبيات ${_activeChapter.startVerseNumber}–${_activeChapter.endVerseNumber}',
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 10.5.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'اختيار القارئ والتحميل',
                icon: Icon(
                  Icons.record_voice_over_rounded,
                  color: AppColors.primary,
                  size: 20.sp,
                ),
                onPressed: () =>
                    showMatnReciterSheet(context, book: widget.book),
              ),
              IconButton(
                tooltip: _showNotes ? 'إخفاء الفوائد' : 'إظهار الفوائد',
                icon: Icon(
                  _showNotes
                      ? Icons.lightbulb_rounded
                      : Icons.lightbulb_outline_rounded,
                  color: AppColors.primary,
                  size: 21.sp,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _showNotes = !_showNotes);
                },
              ),
              IconButton(
                tooltip: 'نسخ الكل',
                icon: Icon(
                  Icons.copy_all_rounded,
                  color: AppColors.primary,
                  size: 21.sp,
                ),
                onPressed: _copyContent,
              ),
              IconButton(
                tooltip: 'تعديل حجم الخط',
                icon: Icon(
                  Icons.format_size_rounded,
                  color: AppColors.primary,
                  size: 22.sp,
                ),
                onPressed: () => FontSizeBottomSheet.show(
                  context,
                  initialFeature: AppFeature.tajweedMutun,
                ),
              ),
            ],
          ),
          bottomNavigationBar: MatnAudioPlayerBar(
            book: widget.book,
            currentChapter: widget.showFullPoem ? null : _activeChapter,
          ),
          body: ValueListenableBuilder<TajweedMutunAudioState>(
            valueListenable: _audio.state,
            builder: (context, audioState, _) {
              final activeVerseNum =
                  (audioState.isActive && audioState.bookId == widget.book.id)
                      ? audioState.currentVerseNumber
                      : null;

              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final isWide = width >= AdaptiveBreakpoints.tabletMin;
                  final horizontalPadding = isWide ? 24.0 : 16.w;

                  return Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 960.0 : double.infinity,
                      ),
                      child: ListView(
                        controller: _scrollController,
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          12.h,
                          horizontalPadding,
                          24.h,
                        ),
                        children: [
                          // بطاقة ملخص الباب أو المتن + نسبة الحفظ + زر استماع سريع
                          _buildHeaderSummaryCard(isDark, audioState),

                          SizedBox(height: 14.h),

                          // قائمة الأبواب والأبيات
                          for (final ch in chaptersToRender) ...[
                            if (widget.showFullPoem)
                              _buildChapterDivider(ch, isDark),
                            ...ch.verses.map(
                              (verse) {
                                final isPlayingThisVerse =
                                    activeVerseNum == verse.number &&
                                        (audioState.isPlaying ||
                                            audioState.isLoading);
                                return KeyedSubtree(
                                  key: _keyForVerse(verse.number),
                                  child: MatnVerseCard(
                                    book: widget.book,
                                    chapter: ch,
                                    verse: verse,
                                    isBookmarked:
                                        _service.isBookmarked(verse.id),
                                    isMemorized: _service.isMemorized(verse.id),
                                    isHighlighted: widget.highlightVerseNumber ==
                                            verse.number ||
                                        activeVerseNum == verse.number,
                                    isPlayingAudio: isPlayingThisVerse,
                                    showNote: _showNotes,
                                    onToggleBookmark: () =>
                                        _toggleBookmark(ch, verse),
                                    onToggleMemorized: () =>
                                        _toggleMemorized(verse),
                                    onPlayAudio: () =>
                                        _handleVersePlayTap(ch, verse),
                                  ),
                                );
                              },
                            ),
                          ],

                          // أزرار التنقل بين الأبواب في وضع الباب المفرد
                          if (!widget.showFullPoem) ...[
                            SizedBox(height: 8.h),
                            _buildChapterNavigationRow(),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSummaryCard(
    bool isDark,
    TajweedMutunAudioState audioState,
  ) {
    final total = widget.showFullPoem
        ? widget.book.totalVersesCount
        : _activeChapter.versesCount;
    final memorized = widget.showFullPoem
        ? _service.getMemorizedCountForBook(widget.book.id)
        : _service.getMemorizedCountForChapter(
            widget.book.id,
            _activeChapter.id,
          );
    final progress = total == 0 ? 0.0 : (memorized / total).clamp(0.0, 1.0);
    final isPlayingBook = audioState.isActive &&
        audioState.bookId == widget.book.id &&
        audioState.isPlaying;

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withAlpha(isDark ? 55 : 22),
            AppColors.card,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: AppColors.primary.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.showFullPoem
                      ? widget.book.fullTitle
                      : _activeChapter.title,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 6.h,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  if (isPlayingBook) {
                    _audio.togglePlayPause();
                  } else if (widget.showFullPoem) {
                    _audio.playFullBook(widget.book);
                  } else {
                    _audio.playChapter(widget.book, _activeChapter);
                  }
                },
                icon: Icon(
                  isPlayingBook ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 19.sp,
                ),
                label: Text(
                  isPlayingBook
                      ? 'إيقاف'
                      : (widget.showFullPoem ? 'استماع للمتن' : 'استماع للباب'),
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            widget.showFullPoem
                ? '${widget.book.author} • ${widget.book.description}'
                : _activeChapter.summary,
            style: TextStyle(
              fontFamily: 'Almarai',
              fontSize: 12.5.sp,
              height: 1.55,
              color: AppColors.textSecondary,
            ),
          ),
          if (widget.showFullPoem && widget.book.editionNote != null) ...[
            SizedBox(height: 6.h),
            Text(
              widget.book.editionNote!,
              style: TextStyle(
                fontFamily: 'Almarai',
                fontSize: 11.sp,
                height: 1.45,
                color: AppColors.textSecondary.withAlpha(210),
              ),
            ),
          ],
          SizedBox(height: 10.h),
          Row(
            children: [
              Icon(
                Icons.verified_rounded,
                size: 19.sp,
                color: AppColors.primary,
              ),
              SizedBox(width: 6.w),
              Text(
                'تقدم الحفظ: $memorized من $total أبيات',
                style: TextStyle(
                  fontFamily: 'Almarai',
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  fontFamily: 'Almarai',
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6.h,
              backgroundColor: AppColors.primary.withAlpha(30),
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterDivider(MatnChapter chapter, bool isDark) {
    return Container(
      margin: EdgeInsets.only(top: 8.h, bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: AppColors.primary.withAlpha(isDark ? 40 : 20),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppColors.primary.withAlpha(60)),
      ),
      child: Row(
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${chapter.number}',
              style: TextStyle(
                fontFamily: 'Almarai',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.onPrimary,
              ),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              chapter.title,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 17.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'استماع من ${chapter.title}',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.all(4.r),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(
              Icons.play_circle_outline_rounded,
              color: AppColors.primary,
              size: 20.sp,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              _audio.playChapter(widget.book, chapter);
            },
          ),
          SizedBox(width: 4.w),
          Text(
            '${chapter.versesCount} أبيات',
            style: TextStyle(
              fontFamily: 'Almarai',
              fontSize: 11.sp,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterNavigationRow() {
    final hasPrev = _currentChapterIndex > 0;
    final hasNext = _currentChapterIndex < widget.book.chapters.length - 1;

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(
                color: hasPrev
                    ? AppColors.primary.withAlpha(120)
                    : AppColors.border,
              ),
              padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 10.w),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
            onPressed: hasPrev
                ? () => _goToChapter(_currentChapterIndex - 1)
                : null,
            icon: Icon(Icons.arrow_forward_ios_rounded, size: 18.sp),
            label: Text(
              hasPrev
                  ? widget.book.chapters[_currentChapterIndex - 1].title
                  : 'بداية المتن',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Almarai', fontSize: 12.sp),
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              elevation: 0,
              padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 10.w),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
            onPressed: hasNext
                ? () => _goToChapter(_currentChapterIndex + 1)
                : null,
            icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18.sp),
            label: Text(
              hasNext
                  ? widget.book.chapters[_currentChapterIndex + 1].title
                  : 'نهاية المتن',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Almarai',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
