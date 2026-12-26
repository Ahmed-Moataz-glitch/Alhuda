import 'dart:io';
import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/features/app_guide/data/repositories/app_guide_data.dart';
import 'package:alhuda/features/app_guide/presentation/view/pages/app_guide_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppGuideData Tests', () {
    test('Video asset path, ID and URL match expected values', () {
      expect(AppGuideData.videoAssetPath, equals('assets/video/app_guide.mp4'));
      expect(AppGuideData.videoId, equals('5lrnmmRFXSI'));
      expect(
        AppGuideData.videoUrl,
        equals('https://www.youtube.com/watch?v=5lrnmmRFXSI'),
      );
      expect(AppGuideData.videoTitle, isNotEmpty);
      expect(AppGuideData.videoDescription, isNotEmpty);
    });

    test('Default video/app volume constant is 50%', () {
      expect(AppConstants.defaultVolume, equals(0.5));
    });

    testWidgets('AppGuidePage configures BetterPlayer with 50% default volume',
        (WidgetTester tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final tempDir = await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('app_guide_test_');
        final dummyVideo = File('${dir.path}/app_guide.mp4');
        await dummyVideo.writeAsBytes(const <int>[0, 1, 2, 3]);
        return dir;
      });

      final videoCalls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => tempDir!.path,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('better_player_channel'),
        (MethodCall methodCall) async {
          videoCalls.add(methodCall);
          if (methodCall.method == 'create') {
            return <String, dynamic>{'textureId': 1};
          }
          return null;
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('better_player_channel/videoEvents1'),
        (MethodCall methodCall) async => null,
      );

      addTearDown(() async {
        messenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('better_player_channel'),
          null,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('better_player_channel/videoEvents1'),
          null,
        );
        await tester.runAsync(() async {
          if (tempDir != null && await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      });

      tester.view.physicalSize = const Size(1600, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(411, 869),
          builder: (_, __) => const MaterialApp(
            home: AppGuidePage(),
          ),
        ),
      );

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(
        videoCalls.any(
          (call) =>
              call.method == 'setVolume' &&
              (call.arguments as Map)['volume'] == 0.5,
        ),
        isTrue,
        reason: 'Expected setVolume(0.5) call, got: '
            '${videoCalls.map((c) => '${c.method}:${c.arguments}').toList()}',
      );
    });

    test('Features list contains all key application sections with valid data', () {
      final features = AppGuideData.getFeatures();
      expect(features, isNotEmpty);
      expect(features.length, equals(10));

      for (final feature in features) {
        expect(feature.id, isNotEmpty);
        expect(feature.title, isNotEmpty);
        expect(feature.subtitle, isNotEmpty);
        expect(feature.description, isNotEmpty);
        expect(feature.badge, isNotEmpty);
        expect(feature.highlights, isNotEmpty);
        expect(feature.highlights.length, greaterThanOrEqualTo(3));
      }
    });

    test('Guide steps contain comprehensive instructions and categories', () {
      final steps = AppGuideData.getGuideSteps();
      expect(steps, isNotEmpty);

      for (final step in steps) {
        expect(step.title, isNotEmpty);
        expect(step.subtitle, isNotEmpty);
        expect(step.category, isNotEmpty);
        expect(step.steps, isNotEmpty);
        expect(step.steps.length, greaterThanOrEqualTo(3));
      }
    });
  });
}
