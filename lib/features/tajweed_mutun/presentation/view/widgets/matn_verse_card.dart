import 'package:alhuda/core/constants/app_colors.dart';
import 'package:alhuda/core/utils/app_snackbar.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// بطاقة عرض بيت شعري من متون التجويد بتصميم كلاسيكي متكيف مع دعم المزامنة الصوتية
class MatnVerseCard extends StatelessWidget {
  final MatnBook book;
  final MatnChapter chapter;
  final MatnVerse verse;
  final bool isBookmarked;
  final bool isMemorized;
  final bool isHighlighted;
  final bool isPlayingAudio;
  final bool showNote;
  final bool showBreadcrumb;
  final VoidCallback onToggleBookmark;
  final VoidCallback onToggleMemorized;
  final VoidCallback? onPlayAudio;
  final VoidCallback? onOpenChapter;

  const MatnVerseCard({
    super.key,
    required this.book,
    required this.chapter,
    required this.verse,
    required this.isBookmarked,
    required this.isMemorized,
    this.isHighlighted = false,
    this.isPlayingAudio = false,
    this.showNote = true,
    this.showBreadcrumb = false,
    required this.onToggleBookmark,
    required this.onToggleMemorized,
    this.onPlayAudio,
    this.onOpenChapter,
  });

  void _copyVerse(BuildContext context) {
    final text =
        '(${verse.number}) ${verse.sadr}\n${verse.ajuz}\n\n— ${book.title} • ${chapter.title}\nتطبيق الهُدى';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    AppSnackBar.show(
      context,
      backgroundColor: AppColors.primary,
      content: const Text(
        'تم نسخ البيت الشعري إلى الحافظة',
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Almarai'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeHighlight = isPlayingAudio || isHighlighted;
    final borderColor = activeHighlight
        ? AppColors.primary
        : isMemorized
            ? Colors.green.withAlpha(isDark ? 110 : 90)
            : AppColors.border;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: isPlayingAudio
            ? AppColors.primary.withAlpha(isDark ? 45 : 22)
            : isHighlighted
                ? AppColors.primary.withAlpha(isDark ? 35 : 14)
                : AppColors.card,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: borderColor,
          width: activeHighlight ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isPlayingAudio
                ? AppColors.primary.withAlpha(isDark ? 50 : 30)
                : AppColors.shadow,
            blurRadius: isPlayingAudio ? 10 : 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 10.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // الترويسة: رقم البيت + شارة القراءة + مسار الباب + أزرار الإجراءات
            Row(
              children: [
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: isPlayingAudio
                        ? AppColors.primary
                        : isMemorized
                            ? Colors.green.withAlpha(isDark ? 45 : 22)
                            : AppColors.primary.withAlpha(isDark ? 35 : 18),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(
                      color: isPlayingAudio
                          ? AppColors.primary
                          : isMemorized
                              ? Colors.green.withAlpha(80)
                              : AppColors.primary.withAlpha(45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isPlayingAudio) ...[
                        Icon(
                          Icons.graphic_eq_rounded,
                          size: 16.sp,
                          color: AppColors.onPrimary,
                        ),
                        SizedBox(width: 4.w),
                      ],
                      Text(
                        'البيت ${verse.number}',
                        style: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: isPlayingAudio
                              ? AppColors.onPrimary
                              : isMemorized
                                  ? (isDark
                                      ? Colors.green.shade300
                                      : Colors.green.shade800)
                                  : AppColors.primary,
                        ),
                      ),
                      if (isMemorized && !isPlayingAudio) ...[
                        SizedBox(width: 4.w),
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16.sp,
                          color: isDark
                              ? Colors.green.shade300
                              : Colors.green.shade700,
                        ),
                      ],
                    ],
                  ),
                ),
                if (showBreadcrumb) ...[
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '${book.title} • ${chapter.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Almarai',
                        fontSize: 11.sp,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (onPlayAudio != null)
                  IconButton(
                    tooltip: isPlayingAudio
                        ? 'إيقاف مؤقت'
                        : 'استماع من هذا البيت',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.all(4.r),
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    icon: Icon(
                      isPlayingAudio
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_outline_rounded,
                      size: 23.sp,
                      color: AppColors.primary,
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onPlayAudio!();
                    },
                  ),
                IconButton(
                  tooltip: isMemorized ? 'إلغاء علامة الحفظ' : 'تم حفظ البيت',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(4.r),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(
                    isMemorized
                        ? Icons.task_alt_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22.sp,
                    color: isMemorized
                        ? (isDark
                            ? Colors.green.shade300
                            : Colors.green.shade700)
                        : AppColors.textSecondary,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    onToggleMemorized();
                  },
                ),
                IconButton(
                  tooltip:
                      isBookmarked ? 'إزالة من المفضلة' : 'حفظ في المفضلة',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(4.r),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 22.sp,
                    color:
                        isBookmarked ? AppColors.primary : AppColors.textSecondary,
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    onToggleBookmark();
                  },
                ),
                IconButton(
                  tooltip: 'نسخ البيت',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(4.r),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 20.sp,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => _copyVerse(context),
                ),
              ],
            ),

            SizedBox(height: 10.h),

            // نص البيت الشعري (صدر وعجز)
            LayoutBuilder(
              builder: (context, constraints) {
                final useTwoColumns = constraints.maxWidth >= 520;
                final verseStyle = TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 19.sp,
                  fontWeight: FontWeight.bold,
                  height: 1.85,
                  color: isPlayingAudio
                      ? AppColors.primary
                      : AppColors.textPrimary,
                );

                final bg = isPlayingAudio
                    ? AppColors.primary.withAlpha(isDark ? 32 : 14)
                    : AppColors.background.withAlpha(isDark ? 120 : 180);

                if (useTwoColumns) {
                  return Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 10.h,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            verse.sadr,
                            textAlign: TextAlign.center,
                            style: verseStyle,
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10.w),
                          child: Text(
                            '۞',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 18.sp,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            verse.ajuz,
                            textAlign: TextAlign.center,
                            style: verseStyle,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        verse.sadr,
                        textAlign: TextAlign.right,
                        style: verseStyle,
                      ),
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          Padding(
                            padding: EdgeInsets.only(left: 8.w),
                            child: Text(
                              '۞',
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 14.sp,
                                color: AppColors.primary.withAlpha(180),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              verse.ajuz,
                              textAlign: TextAlign.left,
                              style: verseStyle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),

            // فائدة أو شرح موجز للبيت إن وجد
            if (showNote && verse.note != null && verse.note!.isNotEmpty) ...[
              SizedBox(height: 10.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(isDark ? 24 : 12),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: AppColors.primary.withAlpha(40),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 19.sp,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        verse.note!,
                        style: TextStyle(
                          fontFamily: 'Almarai',
                          fontSize: 12.sp,
                          height: 1.55,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (onOpenChapter != null) ...[
              SizedBox(height: 8.h),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 4.h,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onOpenChapter,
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
      ),
    );
  }
}
