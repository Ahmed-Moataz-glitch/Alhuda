import 'package:alhuda/features/tajweed_mutun/data/repositories/tajweed_mutun_repository_impl.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';
import 'package:alhuda/features/tajweed_mutun/domain/repositories/tajweed_mutun_repository.dart';

export 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';

/// واجهة مركزية موحدة لخدمة متون التجويد (تحفة الأطفال والمقدمة الجزرية)
class TajweedMutunService {
  TajweedMutunService._();
  static final TajweedMutunService instance = TajweedMutunService._();

  final TajweedMutunRepository _repository = TajweedMutunRepositoryImpl();

  List<MatnBook> getAllBooks() => _repository.getAllBooks();

  MatnBook? getBookById(String bookId) => _repository.getBookById(bookId);

  MatnChapter? getChapterById(String bookId, String chapterId) =>
      _repository.getChapterById(bookId, chapterId);

  List<MatnSearchResult> search(String rawQuery, {String? bookId}) =>
      _repository.searchVerses(rawQuery, bookId: bookId);

  Future<void> ensureUserDataLoaded() => _repository.ensureUserDataLoaded();

  List<MatnBookmark> getBookmarks() => _repository.getBookmarks();

  bool isBookmarked(String verseId) => _repository.isBookmarked(verseId);

  Future<bool> toggleBookmark({
    required MatnBook book,
    required MatnChapter chapter,
    required MatnVerse verse,
  }) =>
      _repository.toggleBookmark(book: book, chapter: chapter, verse: verse);

  Future<void> removeBookmark(String verseId) =>
      _repository.removeBookmark(verseId);

  Set<String> getMemorizedVerseIds() => _repository.getMemorizedVerseIds();

  bool isMemorized(String verseId) => _repository.isMemorized(verseId);

  Future<bool> toggleMemorized(String verseId) =>
      _repository.toggleMemorized(verseId);

  int getMemorizedCountForBook(String bookId) =>
      _repository.getMemorizedCountForBook(bookId);

  int getMemorizedCountForChapter(String bookId, String chapterId) =>
      _repository.getMemorizedCountForChapter(bookId, chapterId);
}
