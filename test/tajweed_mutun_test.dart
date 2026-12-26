import 'dart:io';
import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/core/services/font_size_service.dart';
import 'package:alhuda/features/tajweed_mutun/data/datasources/tajweed_mutun_audio_data.dart';
import 'package:alhuda/features/tajweed_mutun/data/repositories/tajweed_mutun_repository_impl.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/pages/matn_book_page.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/pages/matn_chapter_page.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/matn_audio_player_bar.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/tajweed_mutun_widget.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view_models/cubit/tajweed_mutun_cubit.dart';
import 'package:alhuda/services/tajweed_mutun_audio_service.dart';
import 'package:alhuda/services/tajweed_mutun_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tajweed_mutun_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );
  });

  tearDownAll(() async {
    await TajweedMutunAudioService.instance.disposePlayerForTest();
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  group('Tajweed Mutun Data Integrity Tests', () {
    final repo = TajweedMutunRepositoryImpl();

    test('Loads both Tuhfat al-Atfal and Al-Muqaddimah al-Jazariyyah', () {
      final books = repo.getAllBooks();
      expect(books.length, equals(2));

      final tuhfa = repo.getBookById('tuhfat_al_atfal');
      final jazariyyah = repo.getBookById('al_jazariyyah');

      expect(tuhfa, isNotNull);
      expect(jazariyyah, isNotNull);

      expect(tuhfa!.chaptersCount, equals(10));
      expect(tuhfa.totalVersesCount, equals(61));

      expect(jazariyyah!.chaptersCount, equals(16));
      expect(jazariyyah.totalVersesCount, equals(109));
    });

    test('All verses are sequentially numbered, unique, and non-empty', () {
      final seenIds = <String>{};

      for (final book in repo.getAllBooks()) {
        var expectedNumber = 1;
        for (final chapter in book.chapters) {
          expect(chapter.verses, isNotEmpty);
          for (final verse in chapter.verses) {
            expect(verse.number, equals(expectedNumber));
            expect(verse.sadr.trim(), isNotEmpty);
            expect(verse.ajuz.trim(), isNotEmpty);
            expect(seenIds.add(verse.id), isTrue,
                reason: 'Duplicate verse id: ${verse.id}');
            expectedNumber++;
          }
        }
      }
      expect(seenIds.length, equals(170));
    });

    test('Diacritic-insensitive search works across both books and by number',
        () {
      final jumzuriResults = repo.searchVerses('الجمزوري');
      expect(jumzuriResults, isNotEmpty);
      expect(jumzuriResults.first.book.id, equals('tuhfat_al_atfal'));
      expect(jumzuriResults.first.verse.number, equals(1));

      final ibghResults = repo.searchVerses('ابغ حجك');
      expect(ibghResults, isNotEmpty);
      expect(ibghResults.first.verse.number, equals(25));

      final makharijResults = repo.searchVerses('سبعة عشر');
      expect(makharijResults, isNotEmpty);
      expect(makharijResults.first.book.id, equals('al_jazariyyah'));
      expect(makharijResults.first.verse.number, equals(9));

      final byNumberInJazariyyah =
          repo.searchVerses('107', bookId: 'al_jazariyyah');
      expect(byNumberInJazariyyah.length, equals(1));
      expect(byNumberInJazariyyah.first.verse.sadr, contains('قَافٌ'));
    });
  });

  group('Tajweed Mutun Audio Timing & Service Tests', () {
    final repo = TajweedMutunRepositoryImpl();

    test('All reciters have valid, complete, monotonic verse timings', () {
      for (final book in repo.getAllBooks()) {
        final reciters = TajweedMutunAudioData.getRecitersForBook(book.id);
        expect(reciters, isNotEmpty, reason: 'No reciters for ${book.id}');

        for (final reciter in reciters) {
          expect(reciter.audioUrl, startsWith('https://'));
          expect(reciter.fileName, endsWith('.mp3'));
          expect(reciter.verseTimings.length, equals(book.totalVersesCount));

          for (var i = 0; i < reciter.verseTimings.length; i++) {
            final t = reciter.verseTimings[i];
            expect(t.verseNumber, equals(i + 1));
            expect(t.startMs, lessThan(t.endMs));
            if (i > 0) {
              expect(
                t.startMs,
                greaterThanOrEqualTo(reciter.verseTimings[i - 1].endMs),
              );
            }
          }

          // Binary search lookup checks
          final first = reciter.verseTimings.first;
          expect(reciter.timingForPositionMs(first.startMs - 10), isNull);
          expect(
            reciter.timingForPositionMs(first.startMs + 100)?.verseNumber,
            equals(1),
          );
          final last = reciter.verseTimings.last;
          expect(
            reciter.timingForPositionMs(last.startMs + 50)?.verseNumber,
            equals(book.totalVersesCount),
          );
          expect(
            reciter.timingForPositionMs(last.endMs + 2000),
            isNull,
          );

          // Chapter range check
          for (final ch in book.chapters) {
            final range = reciter.chapterRange(ch);
            expect(range, isNotNull);
            expect(range!.startMs, lessThan(range.endMs));
          }
        }
      }
    });

    test('TajweedMutunAudioService manages repeat modes, speed, and reciters',
        () async {
      final audio = TajweedMutunAudioService.instance;
      await audio.disposePlayerForTest();

      expect(audio.state.value.repeatMode, MatnRepeatMode.none);
      audio.cycleRepeatMode();
      expect(audio.state.value.repeatMode, MatnRepeatMode.repeatVerse);
      audio.cycleRepeatMode();
      expect(audio.state.value.repeatMode, MatnRepeatMode.repeatChapter);
      audio.cycleRepeatMode();
      expect(audio.state.value.repeatMode, MatnRepeatMode.none);

      expect(audio.state.value.autoScroll, isTrue);
      audio.toggleAutoScroll();
      expect(audio.state.value.autoScroll, isFalse);

      expect(audio.state.value.volume, closeTo(AppConstants.defaultVolume, 0.001));
      await audio.setVolume(0.85);
      expect(audio.state.value.volume, closeTo(0.85, 0.001));
      await audio.setVolume(1.5);
      expect(audio.state.value.volume, closeTo(1.0, 0.001));
      await audio.setVolume(-0.2);
      expect(audio.state.value.volume, closeTo(0.0, 0.001));
      await audio.setVolume(AppConstants.defaultVolume);
      expect(audio.state.value.volume, closeTo(0.5, 0.001));

      await audio.setSpeed(1.25);
      expect(audio.state.value.speed, closeTo(1.25, 0.001));
      await audio.setSpeed(2.5);
      expect(audio.state.value.speed, closeTo(1.5, 0.001));

      final tuhfa = repo.getBookById('tuhfat_al_atfal')!;
      final reciters = audio.getRecitersForBook(tuhfa.id);
      expect(reciters.length, greaterThanOrEqualTo(2));
      await audio.selectReciter(tuhfa, reciters[1]);
      expect(audio.getSelectedReciter(tuhfa.id)?.id, equals(reciters[1].id));

      // Reset to default
      await audio.selectReciter(tuhfa, reciters[0]);
      await audio.setSpeed(1.0);
    });
  });

  group('Tajweed Mutun Repository Persistence & Cubit Tests', () {
    test('Bookmarks and memorized verses persist to disk', () async {
      final repo1 = TajweedMutunRepositoryImpl();
      await repo1.ensureUserDataLoaded();

      final tuhfa = repo1.getBookById('tuhfat_al_atfal')!;
      final ch1 = tuhfa.chapters.first;
      final v1 = ch1.verses.first;

      final addedBm =
          await repo1.toggleBookmark(book: tuhfa, chapter: ch1, verse: v1);
      expect(addedBm, isTrue);
      expect(repo1.isBookmarked(v1.id), isTrue);

      final addedMem = await repo1.toggleMemorized(v1.id);
      expect(addedMem, isTrue);
      expect(repo1.isMemorized(v1.id), isTrue);
      expect(repo1.getMemorizedCountForBook(tuhfa.id), equals(1));
      expect(repo1.getMemorizedCountForChapter(tuhfa.id, ch1.id), equals(1));

      final repo2 = TajweedMutunRepositoryImpl();
      await repo2.ensureUserDataLoaded();
      expect(repo2.isBookmarked(v1.id), isTrue);
      expect(repo2.isMemorized(v1.id), isTrue);
      expect(repo2.getBookmarks().length, equals(1));

      await repo2.removeBookmark(v1.id);
      await repo2.toggleMemorized(v1.id);
      expect(repo2.isBookmarked(v1.id), isFalse);
      expect(repo2.isMemorized(v1.id), isFalse);
    });

    test('TajweedMutunCubit handles search, notes toggle, and state updates',
        () async {
      final cubit = TajweedMutunCubit();
      await cubit.loadUserData();

      expect(cubit.allBooks.length, equals(2));
      expect(cubit.state.showNotes, isTrue);

      cubit.toggleShowNotes();
      expect(cubit.state.showNotes, isFalse);

      cubit.setSearchQuery('الجزري');
      expect(cubit.state.searchQuery, equals('الجزري'));
      expect(cubit.state.searchResults, isNotEmpty);

      cubit.clearSearch();
      expect(cubit.state.searchQuery, isEmpty);
      expect(cubit.state.searchResults, isEmpty);

      await cubit.close();
    });
  });

  group('Tajweed Mutun Widget & Integration Tests', () {
    testWidgets('TajweedMutunWidget renders both books and supports search',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(411, 869),
          builder: (_, __) => const MaterialApp(
            home: Scaffold(body: TajweedMutunWidget()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تحفة الأطفال'), findsOneWidget);
      expect(find.text('المقدمة الجزرية'), findsOneWidget);
      expect(find.text('صوت ونص'), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'الجمزوري');
      await tester.pumpAndSettle();

      expect(find.textContaining('البيت 1'), findsWidgets);
    });

    testWidgets(
        'MatnBookPage and MatnChapterPage render synced audio player bar cleanly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final book = TajweedMutunService.instance.getBookById('tuhfat_al_atfal')!;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(411, 869),
          builder: (_, __) => MaterialApp(
            home: MatnBookPage(book: book),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تحفة الأطفال'), findsOneWidget);
      expect(find.text('قراءة المتن'), findsOneWidget);
      expect(find.text('صوت ونص معاً'), findsOneWidget);

      await tester.tap(find.text('قراءة المتن'));
      await tester.pumpAndSettle();

      expect(find.byType(MatnChapterPage), findsOneWidget);
      expect(find.byType(MatnAudioPlayerBar), findsOneWidget);
      expect(find.textContaining('يَقُولُ رَاجِي'), findsOneWidget);
      expect(find.text('الشيخ سعد الغامدي'), findsOneWidget);

      // Open reciter bottom sheet
      await tester.tap(find.text('الشيخ سعد الغامدي'));
      await tester.pumpAndSettle();
      expect(find.text('الشيخ طه الفهد'), findsOneWidget);
      expect(find.text('د. أيمن رشدي سويد'), findsOneWidget);
    });

    test('AppFeature maps Tajweed Mutun titles and keys correctly', () {
      expect(AppFeature.fromTitle('متون التجويد'), AppFeature.tajweedMutun);
      expect(AppFeature.fromTitle('تحفة الأطفال'), AppFeature.tajweedMutun);
      expect(AppFeature.fromTitle('المقدمة الجزرية'), AppFeature.tajweedMutun);
      expect(AppFeature.fromKey('tajweed_mutun'), AppFeature.tajweedMutun);
    });
  });
}
