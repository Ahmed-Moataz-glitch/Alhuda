import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';
import 'package:equatable/equatable.dart';

class TajweedMutunState extends Equatable {
  final bool isLoading;
  final String searchQuery;
  final List<MatnSearchResult> searchResults;
  final List<MatnBookmark> bookmarks;
  final Set<String> memorizedVerseIds;
  final bool showNotes;

  const TajweedMutunState({
    this.isLoading = false,
    this.searchQuery = '',
    this.searchResults = const [],
    this.bookmarks = const [],
    this.memorizedVerseIds = const {},
    this.showNotes = true,
  });

  TajweedMutunState copyWith({
    bool? isLoading,
    String? searchQuery,
    List<MatnSearchResult>? searchResults,
    List<MatnBookmark>? bookmarks,
    Set<String>? memorizedVerseIds,
    bool? showNotes,
  }) {
    return TajweedMutunState(
      isLoading: isLoading ?? this.isLoading,
      searchQuery: searchQuery ?? this.searchQuery,
      searchResults: searchResults ?? this.searchResults,
      bookmarks: bookmarks ?? this.bookmarks,
      memorizedVerseIds: memorizedVerseIds ?? this.memorizedVerseIds,
      showNotes: showNotes ?? this.showNotes,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        searchQuery,
        searchResults,
        bookmarks,
        memorizedVerseIds,
        showNotes,
      ];
}
