import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/video_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/widgets/video/app_video_player.dart';
import 'package:myfitnesstale/src/ui/core/widgets/video/youtube_video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

Widget _buildHarness({required String videoUrl, bool autoPlay = false}) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) {
          final sizes = DataDisplaySizes.getDataDisplaySizes(
            BreakPoint.fromContext(context).screenSize,
          );
          return SingleChildScrollView(
            padding: EdgeInsets.all(sizes.padding),
            child: AppVideoPlayer(
              video: VideoDto(platform: VideoPlatform.youtube, uri: videoUrl),
              sizes: sizes,
              autoPlay: autoPlay,
            ),
          );
        },
      ),
    ),
  );
}

Future<void> _pumpFor(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 150);
  var elapsed = Duration.zero;
  while (elapsed < total) {
    await tester.pump(step);
    elapsed += step;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'native YouTube player mounts, switches URLs, recovers from invalid URL, and disposes cleanly',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      // 1. Mount real native Android/iOS YouTube player with a valid URL.
      await tester.pumpWidget(
        _buildHarness(videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      );
      await _pumpFor(tester, const Duration(seconds: 3));

      expect(find.byType(YoutubeVideoPlayer), findsOneWidget);
      expect(find.text('Invalid YouTube video URL'), findsNothing);
      final hasPlayerOrLoadFallback =
          find.byType(YoutubePlayer).evaluate().isNotEmpty ||
          find.text('Unable to load YouTube video').evaluate().isNotEmpty;
      expect(hasPlayerOrLoadFallback, isTrue);
      expect(tester.takeException(), isNull);

      // If offline/network-restricted on the device, verify the Retry button
      // recreates the native controller cleanly without throwing.
      final retryButton = find.text('Retry');
      if (retryButton.evaluate().isNotEmpty) {
        await tester.tap(retryButton);
        await _pumpFor(tester, const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      }

      // 2. Switch to a different valid YouTube URL (didUpdateWidget reuse/reinit).
      await tester.pumpWidget(
        _buildHarness(videoUrl: 'https://youtu.be/jNQXAC9IVRw'),
      );
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(find.text('Invalid YouTube video URL'), findsNothing);
      expect(tester.takeException(), isNull);

      // 3. Switch to an invalid URL -> tears down native controller and renders fallback.
      await tester.pumpWidget(
        _buildHarness(videoUrl: 'https://example.com/not-a-youtube-video'),
      );
      await _pumpFor(tester, const Duration(milliseconds: 500));
      expect(find.text('Invalid YouTube video URL'), findsOneWidget);
      expect(find.byType(YoutubePlayer), findsNothing);
      expect(tester.takeException(), isNull);

      // 4. Switch back to a valid YouTube URL -> creates a fresh native controller.
      await tester.pumpWidget(
        _buildHarness(
          videoUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          autoPlay: false,
        ),
      );
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(find.text('Invalid YouTube video URL'), findsNothing);
      expect(tester.takeException(), isNull);

      // 5. Unmount cleanly to verify native controller dispose().
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpFor(tester, const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'native YouTube player handles unplayable video error and Retry lifecycle cleanly',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      // Valid 11-char ID format that fails playback on YouTube or triggers load error offline.
      await tester.pumpWidget(
        _buildHarness(
          videoUrl: 'https://www.youtube.com/watch?v=00000000000',
          autoPlay: true,
        ),
      );

      // Wait up to 15 seconds for the native player to report an error and
      // display the fallback UI with Retry.
      final retryFinder = find.text('Retry');
      for (var i = 0; i < 75; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        if (retryFinder.evaluate().isNotEmpty) {
          break;
        }
      }
      expect(tester.takeException(), isNull);
      expect(
        find.text('Unable to load YouTube video'),
        findsOneWidget,
        reason: 'Expected native player error fallback for unplayable video ID',
      );
      expect(retryFinder, findsOneWidget);

      // Tap Retry unconditionally and verify the fallback clears and a fresh
      // native YoutubePlayer mounts cleanly.
      await tester.tap(retryFinder);
      await tester.pump();
      expect(find.text('Unable to load YouTube video'), findsNothing);
      expect(find.byType(YoutubePlayer), findsOneWidget);
      await _pumpFor(tester, const Duration(seconds: 2));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpFor(tester, const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    },
  );
}
