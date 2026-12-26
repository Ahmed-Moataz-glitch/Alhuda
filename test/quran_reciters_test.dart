import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/services/quran_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_kit/core.dart';

class _InMemoryQuranStorage implements QuranStorage {
  final Map<String, dynamic> _store = {};

  @override
  Future<bool?> getBool(String key) async => _store[key] as bool?;

  @override
  Future<int?> getInt(String key) async => _store[key] as int?;

  @override
  Future<String?> getString(String key) async => _store[key] as String?;

  @override
  Future<List<String>> getStringList(String key) async =>
      (_store[key] as List<String>?) ?? [];

  @override
  Future<void> setBool(String key, bool value) async => _store[key] = value;

  @override
  Future<void> setInt(String key, int value) async => _store[key] = value;

  @override
  Future<void> setString(String key, String value) async => _store[key] = value;

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      _store[key] = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Quran Reciters Tests', () {
    test('QuranService reciters includes Tablawi, Mustafa Ismail, and Mohamed Rifaat', () {
      final reciters = QuranService.instance.reciters;
      expect(reciters.length, equals(25));

      final tablawi = reciters.firstWhere((r) => r.nameAr.contains('الطبلاوي'));
      expect(tablawi.nameAr, contains('محمد محمود الطبلاوي'));
      expect(tablawi.nameEn, equals('Mohammad Al-Tablaway'));
      expect(tablawi.path, equals('Mohammad_al_Tablaway_128kbps'));
      expect(tablawi.index, equals(22));

      final mustafaIsmail = reciters.firstWhere((r) => r.nameAr.contains('مصطفى إسماعيل'));
      expect(mustafaIsmail.nameAr, contains('مصطفى إسماعيل'));
      expect(mustafaIsmail.nameEn, equals('Mustafa Ismail'));
      expect(mustafaIsmail.path, equals('Mustafa_Ismail_48kbps'));
      expect(mustafaIsmail.index, equals(23));

      final rifaat = reciters.firstWhere((r) => r.nameAr.contains('محمد رفعت'));
      expect(rifaat.nameAr, contains('محمد رفعت'));
      expect(rifaat.nameEn, equals('Mohamed Rifaat'));
      expect(rifaat.index, equals(24));
    });

    test('AlhudaQuranAudioService initializes and manages reciters and 50% default volume', () async {
      final audioService = AlhudaQuranAudioService.instance;
      final previousStorage = audioService.storage;
      final memoryStorage = _InMemoryQuranStorage();
      audioService.storage = memoryStorage;
      addTearDown(() async {
        await audioService.setVolume(AppConstants.defaultVolume);
        audioService.storage = previousStorage;
      });

      expect(AlhudaQuranAudioService.reciters.length, equals(25));
      expect(audioService.state.value.isPlaying, isFalse);
      expect(audioService.volume, equals(AppConstants.defaultVolume));
      expect(audioService.volume, equals(0.5));

      await audioService.setVolume(0.8);
      expect(audioService.volume, closeTo(0.8, 0.001));
      expect(await memoryStorage.getInt('quran_audio_volume_percent'), equals(80));

      await audioService.setVolume(1.5);
      expect(audioService.volume, equals(1.0));

      await audioService.setVolume(-0.3);
      expect(audioService.volume, equals(0.0));

      await audioService.setVolume(AppConstants.defaultVolume);
      expect(audioService.volume, equals(0.5));

      // Verify init() restores persisted volume, and defaults to 0.5 when unset
      await memoryStorage.setInt('quran_audio_volume_percent', 65);
      await audioService.init();
      expect(audioService.volume, closeTo(0.65, 0.001));
    });
  });
}
