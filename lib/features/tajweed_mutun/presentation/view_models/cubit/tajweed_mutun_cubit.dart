import 'package:alhuda/features/tajweed_mutun/data/repositories/tajweed_mutun_repository_impl.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';
import 'package:alhuda/features/tajweed_mutun/domain/repositories/tajweed_mutun_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'tajweed_mutun_state.dart';
export 'tajweed_mutun_state.dart';

class TajweedMutunCubit extends Cubit<TajweedMutunState> {
  final TajweedMutunRepository _repository;

  TajweedMutunCubit({TajweedMutunRepository? repository})
      : _repository = repository ?? TajweedMutunRepositoryImpl(),
        super(const TajweedMutunState());

  List<MatnBook> get allBooks => _repository.getAllBooks();

  MatnBook? getBookById(String bookId) => _repository.getBookById(bookId);

  MatnChapter? getChapterById(String bookId, String chapterId) =>
      _repository.getChapterById(bookId, chapterId);

  Future<void> loadUserData() async {
    if (isClosed) return;
    emit(state.copyWith(isLoading: true));
    await _repository.ensureUserDataLoaded();
    if (isClosed) return;
    emit(
      state.copyWith(
        isLoading: false,
        bookmarks: _repository.getBookmarks(),
        memorizedVerseIds: _repository.getMemorizedVerseIds(),
      ),
    );
  }

  void setSearchQuery(String query, {String? bookId}) {
    if (query.trim().isEmpty) {
      emit(state.copyWith(searchQuery: query, searchResults: const []));
    } else {
      final results = _repository.searchVerses(query, bookId: bookId);
      emit(state.copyWith(searchQuery: query, searchResults: results));
    }
  }

  void clearSearch() {
    emit(state.copyWith(searchQuery: '', searchResults: const []));
  }

  void toggleShowNotes() {
    emit(state.copyWith(showNotes: !state.showNotes));
  }

  bool isBookmarked(String verseId) => _repository.isBookmarked(verseId);

  bool isMemorized(String verseId) => _repository.isMemorized(verseId);

  int getMemorizedCountForBook(String bookId) =>
      _repository.getMemorizedCountForBook(bookId);

  int getMemorizedCountForChapter(String bookId, String chapterId) =>
      _repository.getMemorizedCountForChapter(bookId, chapterId);

  Future<bool> toggleBookmark({
    required MatnBook book,
    required MatnChapter chapter,
    required MatnVerse verse,
  }) async {
    final added = await _repository.toggleBookmark(
      book: book,
      chapter: chapter,
      verse: verse,
    );
    if (!isClosed) {
      emit(state.copyWith(bookmarks: _repository.getBookmarks()));
    }
    return added;
  }

  Future<void> removeBookmark(String verseId) async {
    await _repository.removeBookmark(verseId);
    if (!isClosed) {
      emit(state.copyWith(bookmarks: _repository.getBookmarks()));
    }
  }

  Future<bool> toggleMemorized(String verseId) async {
    final added = await _repository.toggleMemorized(verseId);
    if (!isClosed) {
      emit(
        state.copyWith(
          memorizedVerseIds: _repository.getMemorizedVerseIds(),
        ),
      );
    }
    return added;
  }
}
