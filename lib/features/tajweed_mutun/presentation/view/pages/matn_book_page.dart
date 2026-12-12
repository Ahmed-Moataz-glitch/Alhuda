import 'package:alhuda/core/constants/app_colors.dart';
import 'package:alhuda/core/utils/adaptive_layout_helper.dart';
import 'package:alhuda/core/view/widgets/font_size_bottom_sheet.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/pages/matn_chapter_page.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_audio_player_bar.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_verse_card.dart';
import 'package:alhuda/services/font_size_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// صفحة استعراض أبواب منظومة تجويدية محددة مع البحث ومتابعة الحفظ
class MatnBookPage extends StatefulWidget {
  final MatnBook book;

  const MatnBookPage({
    super.key,
    required this.book,
  });

  @override
  State<MatnBookPage> createState() => _MatnBookPageState();
}

class _MatnBookPageState extends State<MatnBookPage> {
  final TajweedMutunService _service = TajweedMutunService.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _service.ensureUserDataLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openChapter(
    MatnChapter chapter, {
    int? highlightVerseNumber,
    bool autoPlay = false,
  }) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatnChapterPage(
          book: widget.book,
          chapter: chapter,
          highlightVerseNumber: highlightVerseNumber,
          autoPlay: autoPlay,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openFullPoem({bool autoPlay = false}) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatnChapterPage(
          book: widget.book,
          showFullPoem: true,
          autoPlay: autoPlay,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = _searchQuery.trim().isNotEmpty;
    final searchResults = isSearching
        ? _service.search(_searchQuery, bookId: widget.book.id)
        : const <MatnSearchResult>[];

    final totalVerses = widget.book.totalVersesCount;
    final memorizedVerses = _service.getMemorizedCountForBook(widget.book.id);
    final progress =
        totalVerses == 0 ? 0.0 : (memorizedVerses / totalVerses).clamp(0.0, 1.0);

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
            title: Text(
              widget.book.title,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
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
            isCompact: true,
            onOpenReading: () => _openFullPoem(),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final isWide = width >= AdaptiveBreakpoints.tabletMin;
              final horizontalPadding = isWide ? 24.0 : 16.w;

              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isWide ? 1050.0 : double.infinity,
                  ),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // 1. بطاقة تعريفية بالمتن + زر قراءة المتن كاملاً
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            8.h,
                            horizontalPadding,
                            12.h,
                          ),
                          child: Container(
                            padding: EdgeInsets.all(16.r),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF6D4C41),
                                  AppColors.primary,
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(18.r),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(8.r),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withAlpha(40),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        widget.book.icon,
                                        color: Colors.white,
                                        size: 24.sp,
                                      ),
                                    ),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10.w,
                                        vertical: 4.h,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withAlpha(35),
                                        borderRadius:
                                            BorderRadius.circular(10.r),
                                      ),
                                      child: Text(
                                        widget.book.meter,
                                        style: TextStyle(
                                          fontFamily: 'Almarai',
                                          fontSize: 11.sp,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 12.h),
                                Text(
                                  widget.book.fullTitle,
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 19.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  '${widget.book.author} (${widget.book.authorEra})',
                                  style: TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 12.sp,
                                    color: Colors.amber.shade100,
                                  ),
                                ),
                                SizedBox(height: 8.h),
                                Text(
                                  widget.book.description,
                                  style: TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 12.sp,
                                    height: 1.5,
                                    color: Colors.white.withAlpha(230),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                Row(
                                  children: [
                                    Text(
                                      'الحفظ: $memorizedVerses / $totalVerses بيتاً',
                                      style: TextStyle(
                                        fontFamily: 'Almarai',
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '${(progress * 100).round()}%',
                                      style: TextStyle(
                                        fontFamily: 'Almarai',
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.amber.shade200,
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
                                    backgroundColor: Colors.white.withAlpha(45),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.amber.shade200,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor:
                                              const Color(0xFF5D4037),
                                          elevation: 0,
                                          padding: EdgeInsets.symmetric(
                                            vertical: 10.h,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12.r),
                                          ),
                                        ),
                                        onPressed: () => _openFullPoem(),
                                        icon: Icon(
                                          Icons.chrome_reader_mode_rounded,
                                          size: 19.sp,
                                        ),
                                        label: Text(
                                          'قراءة المتن',
                                          style: TextStyle(
                                            fontFamily: 'Almarai',
                                            fontSize: 12.5.sp,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 10.w),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.amber.shade200,
                                          foregroundColor:
                                              const Color(0xFF3E2723),
                                          elevation: 0,
                                          padding: EdgeInsets.symmetric(
                                            vertical: 10.h,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12.r),
                                          ),
                                        ),
                                        onPressed: () =>
                                            _openFullPoem(autoPlay: true),
                                        icon: Icon(
                                          Icons.play_circle_filled_rounded,
                                          size: 20.sp,
                                        ),
                                        label: Text(
                                          'صوت ونص معاً',
                                          style: TextStyle(
                                            fontFamily: 'Almarai',
                                            fontSize: 12.5.sp,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 2. شريط البحث داخل المتن
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            0,
                            horizontalPadding,
                            12.h,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: AppColors.primary.withAlpha(40),
                              ),
                            ),
                            child: TextField(
                              controller: _searchController,
                              onTapOutside: (_) =>
                                  FocusScope.of(context).unfocus(),
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 13.5.sp,
                                color: AppColors.textPrimary,
                              ),
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val),
                              decoration: InputDecoration(
                                hintText:
                                    'ابحث في أبيات ${widget.book.title} أو برقم البيت...',
                                hintStyle: TextStyle(
                                  fontFamily: 'Almarai',
                                  fontSize: 12.sp,
                                  color: AppColors.textSecondary.withAlpha(180),
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: AppColors.primary,
                                  size: 20.sp,
                                ),
                                suffixIcon: isSearching
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded),
                                        color: AppColors.textSecondary,
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 12.h,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 3. نتائج البحث أو فهرس الأبواب
                      if (isSearching) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              0,
                              horizontalPadding,
                              8.h,
                            ),
                            child: Text(
                              'نتائج البحث (${searchResults.length})',
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        if (searchResults.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(24.r),
                                child: Text(
                                  'لم يتم العثور على أبيات مطابقة لبحثك.',
                                  style: TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 13.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              0,
                              horizontalPadding,
                              24.h,
                            ),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final r = searchResults[index];
                                  return MatnVerseCard(
                                    book: r.book,
                                    chapter: r.chapter,
                                    verse: r.verse,
                                    isBookmarked:
                                        _service.isBookmarked(r.verse.id),
                                    isMemorized:
                                        _service.isMemorized(r.verse.id),
                                    showBreadcrumb: true,
                                    onToggleBookmark: () async {
                                      await _service.toggleBookmark(
                                        book: r.book,
                                        chapter: r.chapter,
                                        verse: r.verse,
                                      );
                                      if (mounted) setState(() {});
                                    },
                                    onToggleMemorized: () async {
                                      await _service.toggleMemorized(r.verse.id);
                                      if (mounted) setState(() {});
                                    },
                                    onOpenChapter: () => _openChapter(
                                      r.chapter,
                                      highlightVerseNumber: r.verse.number,
                                    ),
                                  );
                                },
                                childCount: searchResults.length,
                              ),
                            ),
                          ),
                      ] else ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              0,
                              horizontalPadding,
                              10.h,
                            ),
                            child: Text(
                              'أبواب المنظومة (${widget.book.chaptersCount})',
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 14.5.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            0,
                            horizontalPadding,
                            24.h,
                          ),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final ch = widget.book.chapters[index];
                                return _buildChapterTile(ch);
                              },
                              childCount: widget.book.chapters.length,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildChapterTile(MatnChapter chapter) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final memCount =
        _service.getMemorizedCountForChapter(widget.book.id, chapter.id);
    final allMemorized =
        chapter.versesCount > 0 && memCount == chapter.versesCount;

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: allMemorized
              ? Colors.green.withAlpha(isDark ? 110 : 90)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: () => _openChapter(chapter),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            child: Row(
              children: [
                Container(
                  width: 36.w,
                  height: 36.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: allMemorized
                        ? Colors.green.withAlpha(isDark ? 45 : 22)
                        : AppColors.primary.withAlpha(isDark ? 35 : 18),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: allMemorized
                      ? Icon(
                          Icons.check_rounded,
                          color: isDark
                              ? Colors.green.shade300
                              : Colors.green.shade700,
                          size: 20.sp,
                        )
                      : Text(
                          '${chapter.number}',
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chapter.title,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 16.5.sp,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        chapter.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 11.5.sp,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 4.h,
                        children: [
                          _buildMiniTag(
                            'الأبيات ${chapter.startVerseNumber}–${chapter.endVerseNumber}',
                            AppColors.primary,
                          ),
                          _buildMiniTag(
                            'حفظ $memCount/${chapter.versesCount}',
                            allMemorized
                                ? (isDark
                                    ? Colors.green.shade300
                                    : Colors.green.shade700)
                                : AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 4.w),
                IconButton(
                  tooltip: 'استماع وقراءة الباب',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(4.r),
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  icon: Icon(
                    Icons.play_circle_outline_rounded,
                    size: 22.sp,
                    color: AppColors.primary,
                  ),
                  onPressed: () => _openChapter(chapter, autoPlay: true),
                ),
                Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18.sp,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniTag(String text, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Almarai',
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
