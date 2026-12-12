import 'dart:convert';
import 'dart:io';
import 'package:alhuda/core/utils/arabic_normalizer.dart';
import 'package:alhuda/features/tajweed_mutun/data/datasources/tajweed_mutun_data_source.dart';
import 'package:alhuda/features/tajweed_mutun/domain/entities/tajweed_mutun_entities.dart';
import 'package:alhuda/features/tajweed_mutun/domain/repositories/tajweed_mutun_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class TajweedMutunRepositoryImpl implements TajweedMutunRepository {
  final TajweedMutunDataSource _dataSource;

  List<MatnBook>? _cachedBooks;
  final List<MatnBookmark> _bookmarks = [];
  final Set<String> _memorizedVerseIds = {};
  File? _stateFile;
  bool _isUserDataLoaded = false;

  TajweedMutunRepositoryImpl({TajweedMutunDataSource? dataSource})
      : _dataSource = dataSource ?? TajweedMutunLocalDataSource();

  @override
  List<MatnBook> getAllBooks() {
    _cachedBooks ??= _dataSource.getBooks();
    return _cachedBooks!;
  }

  @override
  MatnBook? getBookById(String bookId) {
    for (final book in getAllBooks()) {
      if (book.id == bookId) return book;
    }
    return null;
  }

  @override
  MatnChapter? getChapterById(String bookId, String chapterId) {
    final book = getBookById(bookId);
    if (book == null) return null;
    for (final chapter in book.chapters) {
      if (chapter.id == chapterId) return chapter;
    }
    return null;
  }

  @override
  String normalizeArabic(String input) => ArabicNormalizer.normalize(input);

  @override
  List<MatnSearchResult> searchVerses(String rawQuery, {String? bookId}) {
    final query = normalizeArabic(rawQuery);
    if (query.isEmpty) return const [];

    final books = bookId == null
        ? getAllBooks()
        : [if (getBookById(bookId) != null) getBookById(bookId)!];

    final results = <MatnSearchResult>[];
    for (final book in books) {
      for (final chapter in book.chapters) {
        final chapterMatch = normalizeArabic(chapter.title).contains(query);
        for (final verse in chapter.verses) {
          final numberMatch = verse.number.toString() == query;
          final textMatch =
              normalizeArabic('${verse.sadr} ${verse.ajuz}').contains(query);
          final noteMatch = verse.note != null &&
              normalizeArabic(verse.note!).contains(query);

          if (numberMatch || textMatch || noteMatch || chapterMatch) {
            results.add(
              MatnSearchResult(
                book: book,
                chapter: chapter,
                verse: verse,
              ),
            );
          }
        }
      }
    }
    return results;
  }

  @override
  Future<void> ensureUserDataLoaded() async {
    if (_isUserDataLoaded) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      _stateFile = File('${dir.path}/alhuda_tajweed_mutun_state.json');

      if (await _stateFile!.exists()) {
        final raw = await _stateFile!.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _bookmarks.clear();
          final bList = decoded['bookmarks'];
          if (bList is List) {
            for (final item in bList) {
              if (item is Map<String, dynamic>) {
                _bookmarks.add(MatnBookmark.fromJson(item));
              }
            }
          }

          _memorizedVerseIds.clear();
          final mList = decoded['memorizedIds'];
          if (mList is List) {
            for (final id in mList) {
              if (id is String && id.isNotEmpty) {
                _memorizedVerseIds.add(id);
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading tajweed mutun user state: $e');
    } finally {
      _isUserDataLoaded = true;
    }
  }

  Future<void> _saveUserData() async {
    try {
      if (_stateFile == null) {
        final dir = await getApplicationDocumentsDirectory();
        _stateFile = File('${dir.path}/alhuda_tajweed_mutun_state.json');
      }
      final payload = {
        'bookmarks': _bookmarks.map((b) => b.toJson()).toList(),
        'memorizedIds': _memorizedVerseIds.toList(),
      };
      await _stateFile!.writeAsString(jsonEncode(payload), flush: true);
    } catch (e) {
      debugPrint('Error saving tajweed mutun user state: $e');
    }
  }

  @override
  List<MatnBookmark> getBookmarks() => List.unmodifiable(_bookmarks);

  @override
  bool isBookmarked(String verseId) =>
      _bookmarks.any((b) => b.verseId == verseId);

  @override
  Future<bool> toggleBookmark({
    required MatnBook book,
    required MatnChapter chapter,
    required MatnVerse verse,
  }) async {
    await ensureUserDataLoaded();
    final idx = _bookmarks.indexWhere((b) => b.verseId == verse.id);
    if (idx >= 0) {
      _bookmarks.removeAt(idx);
      await _saveUserData();
      return false;
    }
    _bookmarks.insert(
      0,
      MatnBookmark(
        verseId: verse.id,
        bookId: book.id,
        bookTitle: book.title,
        chapterId: chapter.id,
        chapterTitle: chapter.title,
        verseNumber: verse.number,
        sadr: verse.sadr,
        ajuz: verse.ajuz,
        savedAt: DateTime.now(),
      ),
    );
    await _saveUserData();
    return true;
  }

  @override
  Future<void> removeBookmark(String verseId) async {
    await ensureUserDataLoaded();
    _bookmarks.removeWhere((b) => b.verseId == verseId);
    await _saveUserData();
  }

  @override
  Set<String> getMemorizedVerseIds() => Set.unmodifiable(_memorizedVerseIds);

  @override
  bool isMemorized(String verseId) => _memorizedVerseIds.contains(verseId);

  @override
  Future<bool> toggleMemorized(String verseId) async {
    await ensureUserDataLoaded();
    final added = _memorizedVerseIds.add(verseId);
    if (!added) {
      _memorizedVerseIds.remove(verseId);
    }
    await _saveUserData();
    return added;
  }

  @override
  int getMemorizedCountForBook(String bookId) {
    final book = getBookById(bookId);
    if (book == null) return 0;
    var count = 0;
    for (final verse in book.allVerses) {
      if (_memorizedVerseIds.contains(verse.id)) {
        count++;
      }
    }
    return count;
  }

  @override
  int getMemorizedCountForChapter(String bookId, String chapterId) {
    final chapter = getChapterById(bookId, chapterId);
    if (chapter == null) return 0;
    var count = 0;
    for (final verse in chapter.verses) {
      if (_memorizedVerseIds.contains(verse.id)) {
        count++;
      }
    }
    return count;
  }
}
