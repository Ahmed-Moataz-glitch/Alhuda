import 'package:alhuda/core/constants/app_colors.dart';
import 'package:alhuda/core/utils/adaptive_layout_helper.dart';
import 'package:alhuda/core/utils/app_snackbar.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/pages/matn_book_page.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/pages/matn_chapter_page.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_audio_player_bar.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_verse_card.dart';
import 'package:alhuda/services/tajweed_mutun_audio_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// الواجهة الرئيسية لقسم متون التجويد (تحفة الأطفال والمقدمة الجزرية)
class TajweedMutunWidget extends StatefulWidget {
  const TajweedMutunWidget({super.key});

  @override
  State<TajweedMutunWidget> createState() => _TajweedMutunWidgetState();
}

class _TajweedMutunWidgetState extends State<TajweedMutunWidget> {
  final TajweedMutunService _service = TajweedMutunService.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _selectedTabIndex = 0; // 0: المتون, 1: المفضلة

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

  void _openBook(MatnBook book) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MatnBookPage(book: book)),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openFullPoem(MatnBook book, {bool autoPlay = false}) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatnChapterPage(
          book: book,
          showFullPoem: true,
          autoPlay: autoPlay,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openChapter(
    MatnBook book,
    MatnChapter chapter, {
    int? highlightVerseNumber,
  }) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatnChapterPage(
          book: book,
          chapter: chapter,
          highlightVerseNumber: highlightVerseNumber,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final books = _service.getAllBooks();
    final bookmarks = _service.getBookmarks();
    final isSearching = _searchQuery.trim().isNotEmpty;
    final searchResults =
        isSearching ? _service.search(_searchQuery) : const <MatnSearchResult>[];

    final totalVerses =
        books.fold(0, (sum, book) => sum + book.totalVersesCount);
    final totalMemorized = books.fold(
      0,
      (sum, book) => sum + _service.getMemorizedCountForBook(book.id),
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isWide = width >= AdaptiveBreakpoints.tabletMin;
          final int bookColumns = isWide ? 2 : 1;
          final horizontalPadding = isWide
              ? (width >= AdaptiveBreakpoints.desktopMin ? 28.0 : 20.0)
              : 16.w;

          return Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
              // 1. شريط البحث الشامل في المتون
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    14.h,
                    horizontalPadding,
                    8.h,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: AppColors.primary.withAlpha(40),
                      ),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: 13.5.sp,
                        color: AppColors.textPrimary,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: InputDecoration(
                        hintText:
                            'ابحث في أبيات تحفة الأطفال والمقدمة الجزرية...',
                        hintStyle: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 12.sp,
                          color: AppColors.textSecondary.withAlpha(180),
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: AppColors.primary,
                          size: 21.sp,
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

              // 2. تبويبات التصفية (المتون / المفضلة)
              if (!isSearching)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      4.h,
                      horizontalPadding,
                      12.h,
                    ),
                    child: Wrap(
                      spacing: 8.w,
                      runSpacing: 6.h,
                      children: [
                        _buildChip(
                          index: 0,
                          label: 'المتون العلمية (${books.length})',
                          icon: Icons.menu_book_rounded,
                        ),
                        _buildChip(
                          index: 1,
                          label: 'المفضلة (${bookmarks.length})',
                          icon: Icons.bookmark_rounded,
                        ),
                      ],
                    ),
                  ),
                ),

              // 3. نتائج البحث أو المفضلة أو قائمة المتون
              if (isSearching) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      4.h,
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
                          'لا توجد أبيات مطابقة لكلمة البحث.',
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
                            isBookmarked: _service.isBookmarked(r.verse.id),
                            isMemorized: _service.isMemorized(r.verse.id),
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
                              r.book,
                              r.chapter,
                              highlightVerseNumber: r.verse.number,
                            ),
                          );
                        },
                        childCount: searchResults.length,
                      ),
                    ),
                  ),
              ] else if (_selectedTabIndex == 1) ...[
                if (bookmarks.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(28.r),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bookmark_border_rounded,
                              size: 46.sp,
                              color: AppColors.primary.withAlpha(110),
                            ),
                            SizedBox(height: 10.h),
                            Text(
                              'لا توجد أبيات محفوظة في المفضلة بعد',
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 14.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              'اضغط على أيقونة الحفظ بجانب أي بيت للرجوع إليه ومراجعته بسهولة.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 12.sp,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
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
                          final bm = bookmarks[index];
                          return _buildBookmarkCard(bm);
                        },
                        childCount: bookmarks.length,
                      ),
                    ),
                  ),
              ] else ...[
                // بطاقة ملخص الحفظ العام
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      0,
                      horizontalPadding,
                      14.h,
                    ),
                    child: _buildOverallProgressBanner(
                      totalMemorized: totalMemorized,
                      totalVerses: totalVerses,
                    ),
                  ),
                ),

                // بطاقات المتون (تحفة الأطفال + المقدمة الجزرية)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    0,
                    horizontalPadding,
                    24.h,
                  ),
                  sliver: bookColumns > 1
                      ? SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: bookColumns,
                            crossAxisSpacing: 14.0,
                            mainAxisSpacing: 14.0,
                            childAspectRatio: 1.15,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildBookCard(books[index]),
                            childCount: books.length,
                          ),
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => Padding(
                              padding: EdgeInsets.only(bottom: 14.h),
                              child: _buildBookCard(books[index]),
                            ),
                            childCount: books.length,
                          ),
                        ),
                ),
              ],
            ],
          ),
              ),
              if (books.isNotEmpty)
                MatnAudioPlayerBar(
                  book: books.first,
                  isCompact: true,
                  onOpenReading: () {
                    final activeBookId =
                        TajweedMutunAudioService.instance.state.value.bookId;
                    final target = books.firstWhere(
                      (b) => b.id == activeBookId,
                      orElse: () => books.first,
                    );
                    _openFullPoem(target);
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChip({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedTabIndex == index;
    return ChoiceChip(
      selected: isSelected,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        setState(() => _selectedTabIndex = index);
      },
      avatar: Icon(
        icon,
        size: 19.sp,
        color: isSelected ? AppColors.onPrimary : AppColors.primary,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Almarai',
          fontSize: 12.sp,
          fontWeight: FontWeight.bold,
          color: isSelected ? AppColors.onPrimary : AppColors.textPrimary,
        ),
      ),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.card,
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.border,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
      ),
    );
  }

  Widget _buildOverallProgressBanner({
    required int totalMemorized,
    required int totalVerses,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress =
        totalVerses == 0 ? 0.0 : (totalMemorized / totalVerses).clamp(0.0, 1.0);

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withAlpha(isDark ? 45 : 22),
            AppColors.card,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.primary.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.workspace_premium_rounded,
                color: AppColors.primary,
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'مَتْنا التجويد المعتمدان • $totalVerses بيتاً',
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Text(
                'حُفظ $totalMemorized',
                style: TextStyle(
                  fontFamily: 'Almarai',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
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

  Widget _buildBookCard(MatnBook book) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final total = book.totalVersesCount;
    final memorized = _service.getMemorizedCountForBook(book.id);
    final progress = total == 0 ? 0.0 : (memorized / total).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: AppColors.primary.withAlpha(45), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20.r),
          onTap: () => _openBook(book),
          child: Padding(
            padding: EdgeInsets.all(16.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.r),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(isDark ? 40 : 20),
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: Icon(
                        book.icon,
                        color: AppColors.primary,
                        size: 24.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.title,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            book.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Almarai',
                              fontSize: 11.5.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(isDark ? 35 : 16),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Text(
                        '$total بيتاً',
                        style: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Text(
                  book.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 12.sp,
                    height: 1.5,
                    color: AppColors.textPrimary.withAlpha(220),
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${book.chaptersCount} أبواب • حُفظ $memorized من $total',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5.r),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5.h,
                    backgroundColor: AppColors.primary.withAlpha(25),
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: BorderSide(
                            color: AppColors.primary.withAlpha(110),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 9.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        onPressed: () => _openBook(book),
                        icon: Icon(Icons.list_alt_rounded, size: 19.sp),
                        label: Text(
                          'الأبواب',
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 9.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        onPressed: () => _openFullPoem(book, autoPlay: true),
                        icon: Icon(Icons.play_circle_filled_rounded, size: 19.sp),
                        label: Text(
                          'صوت ونص',
                          style: TextStyle(
                            fontFamily: 'Almarai',
                            fontSize: 12.sp,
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
    );
  }

  Widget _buildBookmarkCard(MatnBookmark bookmark) {
    final book = _service.getBookById(bookmark.bookId);
    final chapter =
        _service.getChapterById(bookmark.bookId, bookmark.chapterId);

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(20),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  '${bookmark.bookTitle} • البيت ${bookmark.verseNumber}',
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 11.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  bookmark.chapterTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 11.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'حذف من المفضلة',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19.sp,
                  color: AppColors.textSecondary,
                ),
                onPressed: () async {
                  await _service.removeBookmark(bookmark.verseId);
                  if (!mounted) return;
                  setState(() {});
                  AppSnackBar.show(
                    context,
                    backgroundColor: AppColors.primary,
                    content: const Text(
                      'تمت إزالة البيت من المفضلة',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Almarai'),
                    ),
                  );
                },
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            '${bookmark.sadr}\n${bookmark.ajuz}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 17.5.sp,
              fontWeight: FontWeight.bold,
              height: 1.75,
              color: AppColors.textPrimary,
            ),
          ),
          if (book != null && chapter != null) ...[
            SizedBox(height: 6.h),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _openChapter(
                  book,
                  chapter,
                  highlightVerseNumber: bookmark.verseNumber,
                ),
                icon: Icon(Icons.menu_book_rounded, size: 18.sp),
                label: Text(
                  'فتح في الباب',
                  style: TextStyle(
                    fontFamily: 'Almarai',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
