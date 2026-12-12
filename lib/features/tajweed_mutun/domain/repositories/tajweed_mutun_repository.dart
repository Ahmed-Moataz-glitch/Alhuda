import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';

abstract class TajweedMutunRepository {
  List<MatnBook> getAllBooks();

  MatnBook? getBookById(String bookId);

  MatnChapter? getChapterById(String bookId, String chapterId);

  List<MatnSearchResult> searchVerses(String rawQuery, {String? bookId});

  String normalizeArabic(String input);

  Future<void> ensureUserDataLoaded();

  List<MatnBookmark> getBookmarks();

  bool isBookmarked(String verseId);

  Future<bool> toggleBookmark({
    required MatnBook book,
    required MatnChapter chapter,
    required MatnVerse verse,
  });

  Future<void> removeBookmark(String verseId);

  Set<String> getMemorizedVerseIds();

  bool isMemorized(String verseId);

  Future<bool> toggleMemorized(String verseId);

  int getMemorizedCountForBook(String bookId);

  int getMemorizedCountForChapter(String bookId, String chapterId);
}
