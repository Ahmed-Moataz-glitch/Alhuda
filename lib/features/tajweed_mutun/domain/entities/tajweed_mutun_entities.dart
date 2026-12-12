import 'package:flutter/material.dart';

/// نموذج يمثل منظومة/متن من متون علم التجويد (مثل تحفة الأطفال أو المقدمة الجزرية)
class MatnBook {
  final String id;
  final String title;
  final String fullTitle;
  final String author;
  final String authorEra;
  final String meter;
  final String description;
  final IconData icon;
  final List<MatnChapter> chapters;
  final String? editionNote;

  const MatnBook({
    required this.id,
    required this.title,
    required this.fullTitle,
    required this.author,
    required this.authorEra,
    required this.meter,
    required this.description,
    required this.icon,
    required this.chapters,
    this.editionNote,
  });

  int get chaptersCount => chapters.length;

  int get totalVersesCount =>
      chapters.fold(0, (sum, chapter) => sum + chapter.verses.length);

  List<MatnVerse> get allVerses =>
      chapters.expand((chapter) => chapter.verses).toList(growable: false);
}

/// نموذج يمثل باباً أو فصلاً داخل المنظومة
class MatnChapter {
  final String id;
  final String bookId;
  final int number;
  final String title;
  final String summary;
  final List<MatnVerse> verses;

  const MatnChapter({
    required this.id,
    required this.bookId,
    required this.number,
    required this.title,
    required this.summary,
    required this.verses,
  });

  int get versesCount => verses.length;

  int get startVerseNumber => verses.isEmpty ? 0 : verses.first.number;

  int get endVerseNumber => verses.isEmpty ? 0 : verses.last.number;
}

/// نموذج يمثل بيتاً شعرياً واحداً في المنظومة
class MatnVerse {
  final String id;
  final String bookId;
  final String chapterId;
  final int number;
  final String sadr;
  final String ajuz;
  final String? note;

  const MatnVerse({
    required this.id,
    required this.bookId,
    required this.chapterId,
    required this.number,
    required this.sadr,
    required this.ajuz,
    this.note,
  });

  String get fullText => '$sadr\n$ajuz';

  String get singleLineText => '$sadr  *  $ajuz';
}

/// نموذج يمثل بيتاً محفوظاً في المفضلة للمراجعة السريعة
class MatnBookmark {
  final String verseId;
  final String bookId;
  final String bookTitle;
  final String chapterId;
  final String chapterTitle;
  final int verseNumber;
  final String sadr;
  final String ajuz;
  final DateTime savedAt;

  const MatnBookmark({
    required this.verseId,
    required this.bookId,
    required this.bookTitle,
    required this.chapterId,
    required this.chapterTitle,
    required this.verseNumber,
    required this.sadr,
    required this.ajuz,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() => {
        'verseId': verseId,
        'bookId': bookId,
        'bookTitle': bookTitle,
        'chapterId': chapterId,
        'chapterTitle': chapterTitle,
        'verseNumber': verseNumber,
        'sadr': sadr,
        'ajuz': ajuz,
        'savedAt': savedAt.toIso8601String(),
      };

  factory MatnBookmark.fromJson(Map<String, dynamic> json) => MatnBookmark(
        verseId: json['verseId'] as String? ?? '',
        bookId: json['bookId'] as String? ?? '',
        bookTitle: json['bookTitle'] as String? ?? '',
        chapterId: json['chapterId'] as String? ?? '',
        chapterTitle: json['chapterTitle'] as String? ?? '',
        verseNumber: (json['verseNumber'] as num?)?.toInt() ?? 0,
        sadr: json['sadr'] as String? ?? '',
        ajuz: json['ajuz'] as String? ?? '',
        savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

/// نتيجة بحث داخل متون التجويد
class MatnSearchResult {
  final MatnBook book;
  final MatnChapter chapter;
  final MatnVerse verse;

  const MatnSearchResult({
    required this.book,
    required this.chapter,
    required this.verse,
  });
}
