import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/reader/transcript_reader_screen.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/service_providers.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<(ProviderContainer, FakeAudioPlayerService)> buildReaderContainer(
    TranscriptSession session,
  ) async {
    SharedPreferences.setMockInitialValues({
      'transaudio_profile_name': 'Maya Lin',
      'transaudio_onboarding_complete': true,
      'transaudio_demo_mode': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final fakePlayer = FakeAudioPlayerService();
    final base = TransAudioScreenRegistry.placeholders();
    final registry = TransAudioScreenRegistry(
      splash: base.splash,
      onboardingProfile: base.onboardingProfile,
      onboardingKey: base.onboardingKey,
      onboardingPermissions: base.onboardingPermissions,
      onboardingComplete: base.onboardingComplete,
      canvas: base.canvas,
      staging: base.staging,
      transcribing: base.transcribing,
      reader: (_) => const TranscriptReaderScreen(),
      preferences: base.preferences,
      preferencesSaved: base.preferencesSaved,
      keyRemoved: base.keyRemoved,
      addKey: base.addKey,
      keyRestored: base.keyRestored,
      editProfile: base.editProfile,
      profileSaved: base.profileSaved,
      error: base.error,
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
        audioPlayerProvider.overrideWithValue(fakePlayer),
        screenRegistryProvider.overrideWithValue(registry),
      ],
    );
    await container.read(appConfigProvider.notifier).hydrate();
    container.read(activeSessionProvider.notifier).setSession(session);
    return (container, fakePlayer);
  }

  group('Group 5 - Editorial Transcript Reader', () {
    testWidgets('inline title rename, clipboard copy, timestamp tap-to-scrub, and play/pause',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? clipboardText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final session = TranscriptSession(
        id: 's1',
        title: 'Product Sync Q3',
        createdAt: DateTime(2026, 12, 18),
        duration: const Duration(minutes: 4, seconds: 15),
        mode: TranscriptionMode.verbatim,
        audioFilePath: '/tmp/product-sync-q3.wav',
        segments: const [
          TranscriptSegment(
            startTime: Duration.zero,
            text: 'Good morning everyone.',
          ),
          TranscriptSegment(
            startTime: Duration(minutes: 1, seconds: 42),
            text: 'Every spoken paragraph anchors to its minute mark.',
          ),
        ],
      );

      final (container, fakePlayer) = await buildReaderContainer(session);
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: TransAudioTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      router.go(AppRoutes.reader);
      await tester.pumpAndSettle();

      // Inline title rename
      expect(find.text('Product Sync Q3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reader_title_tap')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('reader_title_input')),
        'Q3 Launch Review',
      );
      await tester.tap(find.byKey(const Key('reader_title_save_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Q3 Launch Review'), findsOneWidget);

      // Copy full transcript
      await tester.tap(find.byKey(const Key('reader_copy_btn')));
      await tester.pump();
      expect(clipboardText, contains('[00:00] Good morning everyone.'));
      expect(clipboardText, contains('[01:42] Every spoken paragraph'));
      await tester.pump(const Duration(seconds: 2));

      // Tap timestamp 01:42 scrubs playback
      await tester.tap(find.byKey(const Key('segment_row_1')));
      await tester.pump();
      expect(
        fakePlayer.seekHistory,
        contains(const Duration(minutes: 1, seconds: 42)),
      );
      expect(find.text('01:42'), findsWidgets);

      // Play / Pause toggle
      await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
      await tester.pump();
      expect(fakePlayer.currentState.isPlaying, isTrue);

      await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
      await tester.pump();
      expect(fakePlayer.currentState.isPlaying, isFalse);
    });

    testWidgets('Smart Clean mode renders clean prose without timestamp badges',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = TranscriptSession(
        id: 's2',
        title: 'Clean Notes',
        createdAt: DateTime(2026, 12, 18),
        duration: const Duration(minutes: 2),
        mode: TranscriptionMode.smart,
        audioFilePath: '/tmp/notes.wav',
        segments: const [
          TranscriptSegment(
            startTime: Duration.zero,
            text: 'Clean formatted prose paragraph with no filler words.',
          ),
        ],
      );

      final (container, _) = await buildReaderContainer(session);
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: TransAudioTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      router.go(AppRoutes.reader);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smart_paragraph_0')), findsOneWidget);
      expect(find.byKey(const Key('segment_timestamp_0')), findsNothing);
      expect(find.byKey(const Key('reader_play_pause_btn')), findsOneWidget);
    });
  });
}
