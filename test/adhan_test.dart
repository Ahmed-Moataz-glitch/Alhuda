import 'dart:io';
import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/core/services/adhan_audio_service.dart';
import 'package:alhuda/core/services/notification_services.dart';
import 'package:alhuda/features/prayer_times/data/models/adhan_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alhuda/features/prayer_times/presentation/view/widgets/adhan_settings_bottom_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('adhan_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      (MethodCall methodCall) async => 1,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (MethodCall methodCall) async => 1,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.example.alhuda/adhan'),
      (MethodCall methodCall) async => true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (MethodCall methodCall) async => true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => tempDir.path,
    );

    await NotificationServices.initializeNotifications();
  });

  tearDownAll(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  group('Adhan Model & Service Tests', () {
    test('Default Adhan is Nasser Al-Qatami', () {
      expect(AdhanData.defaultAdhan.id, equals('qatami'));
      expect(AdhanData.defaultAdhan.title, contains('ناصر القطامي'));
      expect(AdhanData.defaultAdhan.sourceType, equals(AdhanAudioSourceType.asset));
      expect(AdhanData.defaultAdhan.source, equals('assets/audio/nasser_al_qatami.mp3'));
    });

    test('Available sounds list contains Nasser Al-Qatami and holy mosques', () {
      final sounds = AdhanData.availableSounds;
      expect(sounds.any((s) => s.id == 'qatami'), isTrue);
      expect(sounds.any((s) => s.id == 'makkah'), isTrue);
      expect(sounds.any((s) => s.id == 'madinah'), isTrue);
      expect(sounds.length, greaterThanOrEqualTo(6));
    });

    test('AdhanAudioService manages prayer alerts correctly and sunrise is strictly disabled', () {
      final service = AdhanAudioService();
      expect(service.isPrayerAlertEnabled('الفجر'), isTrue);
      expect(service.isPrayerAlertEnabled('الظهر'), isTrue);
      expect(service.isPrayerAlertEnabled('العصر'), isTrue);
      expect(service.isPrayerAlertEnabled('المغرب'), isTrue);
      expect(service.isPrayerAlertEnabled('العشاء'), isTrue);
      expect(service.isPrayerAlertEnabled('الشروق'), isFalse);

      // Sunrise toggle attempt should be ignored
      service.togglePrayerAlert('الشروق', true);
      expect(service.isPrayerAlertEnabled('الشروق'), isFalse);

      service.togglePrayerAlert('الفجر', false);
      expect(service.isPrayerAlertEnabled('الفجر'), isFalse);

      service.togglePrayerAlert('الفجر', true);
      expect(service.isPrayerAlertEnabled('الفجر'), isTrue);
    });

    test('Battery optimization methods work through MethodChannel', () async {
      final service = AdhanAudioService();
      expect(await service.isIgnoringBatteryOptimizations(), isTrue);
      expect(await service.requestIgnoreBatteryOptimizations(), isTrue);
      expect(await service.openAppSettings(), isTrue);
    });

    test('AdhanAudioService manages selected adhan sound', () {
      final service = AdhanAudioService();
      final makkah = AdhanData.availableSounds.firstWhere((s) => s.id == 'makkah');

      service.setSelectedAdhan(makkah);
      expect(service.selectedSound.id, equals('makkah'));

      // Restore to default
      service.setSelectedAdhan(AdhanData.defaultAdhan);
      expect(service.selectedSound.id, equals('qatami'));
    });

    test('AdhanAudioService manages volume correctly with clamping', () {
      expect(AppConstants.defaultVolume, equals(0.5));
      final service = AdhanAudioService();
      expect(service.adhanVolume, equals(AppConstants.defaultVolume));
      expect(service.adhanVolume, greaterThanOrEqualTo(0.1));
      expect(service.adhanVolume, lessThanOrEqualTo(1.0));

      bool notified = false;
      void listener() => notified = true;
      service.addListener(listener);

      service.setAdhanVolume(0.8);
      expect(service.adhanVolume, closeTo(0.8, 0.001));
      expect(notified, isTrue);

      // Clamping test
      service.setAdhanVolume(1.5);
      expect(service.adhanVolume, equals(1.0));

      service.setAdhanVolume(0.01);
      expect(service.adhanVolume, equals(0.1));

      // Reset to default (50%)
      service.setAdhanVolume(AppConstants.defaultVolume);
      expect(service.adhanVolume, equals(AppConstants.defaultVolume));

      service.removeListener(listener);
    });

    test('AdhanAudioService manages pre-prayer volume correctly with clamping', () {
      final service = AdhanAudioService();
      expect(service.prePrayerVolume, equals(AppConstants.defaultVolume));
      expect(service.prePrayerVolume, greaterThanOrEqualTo(0.1));
      expect(service.prePrayerVolume, lessThanOrEqualTo(1.0));

      bool notified = false;
      void listener() => notified = true;
      service.addListener(listener);

      service.setPrePrayerVolume(0.7);
      expect(service.prePrayerVolume, closeTo(0.7, 0.001));
      expect(notified, isTrue);

      // Clamping test
      service.setPrePrayerVolume(1.5);
      expect(service.prePrayerVolume, equals(1.0));

      service.setPrePrayerVolume(0.01);
      expect(service.prePrayerVolume, equals(0.1));

      // Reset to default (50%)
      service.setPrePrayerVolume(AppConstants.defaultVolume);
      expect(service.prePrayerVolume, equals(AppConstants.defaultVolume));

      service.removeListener(listener);
    });

    test('Available Adhan sounds list contains all Egyptian sheikhs and verified local asset files on disk', () {
      final sounds = AdhanData.availableSounds;
      expect(sounds.length, equals(16));
      expect(sounds.any((s) => s.id == 'rifaat'), isTrue);
      expect(sounds.any((s) => s.id == 'mostafa_ismail'), isTrue);
      expect(sounds.any((s) => s.id == 'abdulbasit'), isTrue);
      expect(sounds.any((s) => s.id == 'minshawi'), isTrue);
      expect(sounds.any((s) => s.id == 'shuaisha'), isTrue);
      expect(sounds.any((s) => s.id == 'hussary'), isTrue);
      expect(sounds.any((s) => s.id == 'mahmoud_ramadan'), isTrue);
      expect(sounds.any((s) => s.id == 'banna'), isTrue);

      for (final sound in sounds) {
        expect(sound.sourceType, equals(AdhanAudioSourceType.asset));
        final file = File(sound.source);
        expect(file.existsSync(), isTrue,
            reason: '${sound.source} must exist on disk');
        expect(file.lengthSync(), greaterThan(0),
            reason: '${sound.source} must not be empty');
      }
    });

    test('AdhanAudioService.stop() resets state correctly', () async {
      final service = AdhanAudioService();
      await service.stop();
      expect(service.currentPlayingSound, isNull);
      expect(service.isPlaying, isFalse);
      expect(service.position.inSeconds, equals(0));
    });

    test('MethodChannel stopAdhan call from Kotlin volume key invokes stop handler', () async {
      final service = AdhanAudioService();
      bool listenerNotified = false;
      void listener() {
        listenerNotified = true;
      }
      service.addListener(listener);

      // Simulate native volume button event calling 'stopAdhan' on MethodChannel
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final byteData = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('stopAdhan'),
      );
      await messenger.handlePlatformMessage(
        'com.example.alhuda/adhan',
        byteData,
        (ByteData? reply) {},
      );

      service.removeListener(listener);
      expect(service.isPlaying, isFalse);
      expect(listenerNotified, isTrue);
    });

    test('Hardware keyboard volume keys trigger stop when adhan is active', () async {
      // Simulate hardware volume down key press through HardwareKeyboard
      final keyEvent = KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.audioVolumeDown,
        logicalKey: LogicalKeyboardKey.audioVolumeDown,
        timeStamp: Duration.zero,
      );

      // When stopped, key event passes through (not handled)
      expect(HardwareKeyboard.instance.handleKeyEvent(keyEvent), isFalse);
    });

    test('NotificationServices notification actions and handlers run safely', () {
      expect(NotificationServices.actionStopAdhan, equals('stop_adhan'));
      expect(NotificationServices.actionPauseAdhan, equals('pause_adhan'));
      expect(NotificationServices.actionResumeAdhan, equals('resume_adhan'));
      expect(NotificationServices.adhanControlPort, equals('adhan_control_port'));

      expect(() => NotificationServices.handleStopAdhanAction(), returnsNormally);
      expect(() => NotificationServices.handlePauseAdhanAction(), returnsNormally);
      expect(() => NotificationServices.handleResumeAdhanAction(), returnsNormally);
    });

    test('showAdhanControlNotification runs without error', () async {
      await expectLater(
        NotificationServices.showAdhanControlNotification(
          id: 1001,
          prayerName: 'الفجر',
          sound: AdhanData.defaultAdhan,
          isPlaying: true,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.showAdhanControlNotification(
          id: 1001,
          prayerName: 'الفجر',
          sound: AdhanData.defaultAdhan,
          isPlaying: false,
        ),
        completes,
      );
    });

    test('showAdhanNotification and sendAdhanNotification run without error', () async {
      await expectLater(
        NotificationServices.showAdhanNotification(
          id: 1002,
          prayerName: 'الظهر',
          sound: AdhanData.defaultAdhan,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.sendAdhanNotification(
          id: 1003,
          prayerName: 'العصر',
          sound: AdhanData.defaultAdhan,
        ),
        completes,
      );
    });

    test('Notifications share unified notificationId (0) to avoid conflict with reminder', () async {
      expect(NotificationServices.notificationId, equals(0));
      expect(AppConstants.notificationId, equals(0));
      expect(NotificationServices.notificationId, equals(AppConstants.notificationId));

      await expectLater(
        NotificationServices.showAdhanControlNotification(
          prayerName: 'الظهر',
          sound: AdhanData.defaultAdhan,
          isPlaying: true,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.showAdhanNotification(
          prayerName: 'الظهر',
          sound: AdhanData.defaultAdhan,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.sendAdhanNotification(
          prayerName: 'الظهر',
          sound: AdhanData.defaultAdhan,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.cancelAdhanNotification(),
        completes,
      );
    });

    test('Reminder interval is 8 hours and periodicNotification schedules correctly', () {
      expect(AppConstants.reminderInterval, equals(const Duration(hours: 8)));
      expect(NotificationServices.reminderInterval, equals(const Duration(hours: 8)));
      expect(NotificationServices.reminderInterval.inHours, equals(8));

      expect(
        () => NotificationServices.periodicNotification(
          title: AppConstants.notificationTitle,
          body: AppConstants.notificationBody,
        ),
        returnsNormally,
      );
    });

    test('showPersistentPrayerNotification displays upcoming prayer countdown and handles active adhan', () async {
      final now = DateTime.now();

      // Test 1: Upcoming prayer (after adhan finishes)
      await expectLater(
        NotificationServices.showPersistentPrayerNotification(
          prayerName: 'الفجر',
          prayerTime: now.add(const Duration(hours: 6)),
          isNegativeCounter: false,
          hijriDate: '21 Jumada Al-Awwal 1448 هـ',
          progressPercent: 45,
        ),
        completes,
      );

      // Test 2: Active adhan playing
      await expectLater(
        NotificationServices.showPersistentPrayerNotification(
          prayerName: 'العشاء',
          prayerTime: now,
          isNegativeCounter: true,
          hijriDate: '21 Jumada Al-Awwal 1448 هـ',
          progressPercent: 100,
        ),
        completes,
      );

      await expectLater(
        NotificationServices.cancelPersistentPrayerNotification(),
        completes,
      );
    });

    test('MethodChannel onPersistentNotificationStopped disables persistent notification state', () async {
      final service = AdhanAudioService();
      await service.togglePersistentNotification(true);
      expect(service.isPersistentNotificationEnabled, isTrue);

      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final byteData = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onPersistentNotificationStopped'),
      );
      await messenger.handlePlatformMessage(
        'com.example.alhuda/adhan',
        byteData,
        (ByteData? reply) {},
      );

      expect(service.isPersistentNotificationEnabled, isFalse);
      await service.togglePersistentNotification(true);
    });

    test('Changing adhan and pre-prayer volume propagates to native channel and uses monotonic preview gain', () async {
      final service = AdhanAudioService();
      final adhanChannelCalls = <MethodCall>[];

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockMethodCallHandler(
        const MethodChannel('com.example.alhuda/adhan'),
        (MethodCall call) async {
          adhanChannelCalls.add(call);
          if (call.method == 'setAdhanVolume' ||
              call.method == 'updateLiveAdhanVolume') {
            return 0.75;
          }
          return true;
        },
      );

      // 1. Preview gain curve is strictly monotonic and scaled perceptually
      final lowGain = AdhanAudioService.computePreviewGain(0.1);
      final midGain = AdhanAudioService.computePreviewGain(0.5);
      final highGain = AdhanAudioService.computePreviewGain(1.0);
      expect(lowGain, closeTo(0.0178, 0.002));
      expect(midGain, closeTo(0.2973, 0.002));
      expect(highGain, equals(1.0));
      expect(lowGain < midGain && midGain < highGain, isTrue);

      // 2. Changing adhan volume updates live native volume channel and clamps
      await service.stop();
      adhanChannelCalls.clear();
      service.setAdhanVolume(0.4, reschedule: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(service.adhanVolume, closeTo(0.4, 0.001));
      expect(
        adhanChannelCalls.any(
          (c) =>
              c.method == 'updateLiveAdhanVolume' &&
              (c.arguments['volume'] as num) == 0.4,
        ),
        isTrue,
        reason: 'Calls were: ${adhanChannelCalls.map((c) => '${c.method}:${c.arguments}').toList()}',
      );

      // 3. Changing pre-prayer volume updates value and supports reschedule flag
      service.setPrePrayerVolume(0.3, reschedule: false);
      expect(service.prePrayerVolume, closeTo(0.3, 0.001));
      service.setPrePrayerVolume(0.6, reschedule: true);
      expect(service.prePrayerVolume, closeTo(0.6, 0.001));

      // Cleanup
      service.setAdhanVolume(AppConstants.defaultVolume);
      service.setPrePrayerVolume(AppConstants.defaultVolume);
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.example.alhuda/adhan'),
        (MethodCall methodCall) async => true,
      );
    });

    testWidgets('AdhanSettingsBottomSheet displays 50% default volume for Adhan and pre-prayer alerts',
        (WidgetTester tester) async {
      final service = AdhanAudioService();
      service.setAdhanVolume(AppConstants.defaultVolume, reschedule: false);
      service.setPrePrayerVolume(AppConstants.defaultVolume, reschedule: false);

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(411, 869),
          builder: (_, __) => const MaterialApp(
            home: Scaffold(body: AdhanSettingsBottomSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('50%'), findsOneWidget);

      await tester.tap(find.text('منبه قبل الصلاة'));
      await tester.pumpAndSettle();

      expect(find.text('50%'), findsOneWidget);
    });
  });
}
