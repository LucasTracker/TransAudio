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

      // Inline title rename propagates to active background playback metadata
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
      expect(fakePlayer.currentState.sessionTitle, 'Q3 Launch Review');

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

      // Forward 10s and Rewind 10s controls
      await tester.tap(find.byKey(const Key('reader_forward_btn')));
      await tester.pump();
      expect(
        fakePlayer.currentState.position,
        const Duration(minutes: 1, seconds: 52),
      );
      await tester.tap(find.byKey(const Key('reader_rewind_btn')));
      await tester.pump();
      expect(
        fakePlayer.currentState.position,
        const Duration(minutes: 1, seconds: 42),
      );

      // Play / Pause toggle
      await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
      await tester.pump();
      expect(fakePlayer.currentState.isPlaying, isTrue);

      await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
      await tester.pump();
      expect(fakePlayer.currentState.isPlaying, isFalse);
    });

    testWidgets(
      'navigating Back preserves playback and returning to reader keeps position',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = TranscriptSession(
          id: 's-bg',
          title: 'Midnight Echoes',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 3, seconds: 42),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/midnight.mp3',
          segments: const [
            TranscriptSegment(
              startTime: Duration.zero,
              text: 'Opening verse.',
            ),
            TranscriptSegment(
              startTime: Duration(minutes: 1, seconds: 14),
              text: 'Cobalt light spills across the floor.',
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

        expect(fakePlayer.loadSessionCalls, 1);

        // Seek to 01:14 and start playback
        await tester.tap(find.byKey(const Key('segment_row_1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
        await tester.pump();
        expect(fakePlayer.currentState.isPlaying, isTrue);

        // Tap Back -> leaves reader to Canvas WITHOUT pausing playback
        await tester.tap(find.byKey(const Key('reader_back_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Voice Canvas'), findsOneWidget);
        expect(fakePlayer.currentState.isPlaying, isTrue);
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 1, seconds: 14),
        );

        // Re-enter reader for the same session -> does NOT reload or reset to 00:00
        router.go(AppRoutes.reader);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(fakePlayer.loadSessionCalls, 1);
        expect(fakePlayer.currentState.isPlaying, isTrue);
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 1, seconds: 14),
        );
        expect(find.text('01:14'), findsWidgets);
      },
    );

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

    testWidgets(
      'auto-scrolls down on playback progression and up on rewind, backward seek, and completion reset',
      (tester) async {
        tester.view.physicalSize = const Size(390, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final segments = List<TranscriptSegment>.generate(
          20,
          (i) => TranscriptSegment(
            startTime: Duration(seconds: i * 15),
            text:
                'Paragraph ${i + 1}: Every spoken sentence anchors cleanly to its minute mark so listeners can follow long songs and meetings effortlessly.',
          ),
        );
        final session = TranscriptSession(
          id: 's-long',
          title: 'Long Editorial Recording',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 5),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/long.mp3',
          segments: segments,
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

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
        final controller = scrollView.controller!;
        final viewportRect = tester.getRect(scrollFinder);

        expect(controller.position.maxScrollExtent, greaterThan(400));
        expect(controller.offset, closeTo(0.0, 1.0));

        // Advance playback to 03:00 (segment 12, off-screen below)
        fakePlayer.simulatePosition(const Duration(minutes: 3));
        await tester.pumpAndSettle();

        expect(controller.offset, greaterThan(300));
        final seg12Rect = tester.getRect(find.byKey(const Key('segment_row_12')));
        expect(seg12Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg12Rect.top, lessThan(viewportRect.bottom));

        final offsetAtSeg12 = controller.offset;

        // Rewind 10s crosses back into segment 11 (02:50 -> segment 11 at 02:45)
        await tester.tap(find.byKey(const Key('reader_rewind_btn')));
        await tester.pumpAndSettle();
        expect(controller.offset, lessThan(offsetAtSeg12));

        // Backward seek to 00:30 (segment 2) scrolls further upward
        await fakePlayer.seek(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        final seg2Rect = tester.getRect(find.byKey(const Key('segment_row_2')));
        expect(seg2Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg2Rect.top, lessThan(viewportRect.bottom));
        expect(controller.offset, lessThan(offsetAtSeg12));

        // Advance back deep into track, then track completion resets to 00:00 -> scrolls up to top
        fakePlayer.simulatePosition(const Duration(minutes: 4, seconds: 15));
        await tester.pumpAndSettle();
        expect(controller.offset, greaterThan(400));

        fakePlayer.simulateCompletion();
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(0.0, 1.0));
      },
    );

    testWidgets(
      're-entering Transcript Reader mid-playback immediately positions active paragraph in view',
      (tester) async {
        tester.view.physicalSize = const Size(390, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final segments = List<TranscriptSegment>.generate(
          20,
          (i) => TranscriptSegment(
            startTime: Duration(seconds: i * 15),
            text:
                'Verse ${i + 1}: Cobalt echoes travel across the midnight studio while the lyrics stay synchronized.',
          ),
        );
        final session = TranscriptSession(
          id: 's-mid',
          title: 'Midnight Echoes Full',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 5),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/midnight_full.mp3',
          segments: segments,
        );

        final (container, fakePlayer) = await buildReaderContainer(session);
        addTearDown(container.dispose);

        // Pre-load and advance playback in background before opening Reader
        await fakePlayer.loadSession(session);
        await fakePlayer.play();
        fakePlayer.simulatePosition(const Duration(minutes: 3, seconds: 5));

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
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
        final controller = scrollView.controller!;
        final viewportRect = tester.getRect(scrollFinder);

        // Playback position is preserved and segment 12 (03:00) is immediately in view
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 3, seconds: 5),
        );
        expect(controller.offset, greaterThan(300));
        final seg12Rect = tester.getRect(find.byKey(const Key('segment_row_12')));
        expect(seg12Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg12Rect.top, lessThan(viewportRect.bottom));
      },
    );

    testWidgets(
      'manual scroll pauses auto-scroll, updates directional re-sync pill above/below, and pill tap resumes sync',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final segments = List<TranscriptSegment>.generate(
          20,
          (i) => TranscriptSegment(
            startTime: Duration(seconds: i * 15),
            text:
                'Paragraph ${i + 1}: Manual reading stays calm and steady while background audio keeps moving through each minute.',
          ),
        );
        final session = TranscriptSession(
          id: 's-manual',
          title: 'Manual Scroll Detach Test',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 5),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/manual.mp3',
          segments: segments,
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

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
        final controller = scrollView.controller!;
        final viewportRect = tester.getRect(scrollFinder);

        // Initially synced -> pill hidden
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);

        // User manually drags down into the transcript while audio is at 00:00
        await tester.drag(scrollFinder, const Offset(0, -320));
        await tester.pumpAndSettle();
        await tester.drag(scrollFinder, const Offset(0, -320));
        await tester.pumpAndSettle();

        final detachedOffset = controller.offset;
        expect(detachedOffset, greaterThan(450));

        // Re-sync pill appears with UPWARD arrow because active segment 0 is above
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);
        expect(
          tester
              .widget<Icon>(find.byKey(const Key('reader_sync_pill_icon')))
              .icon,
          Icons.arrow_upward_rounded,
        );
        expect(find.textContaining('Sync to 00:00'), findsOneWidget);

        // Subsequent playback transition does NOT yank viewport while detached
        fakePlayer.simulatePosition(const Duration(seconds: 15));
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(detachedOffset, 1.0));
        expect(find.textContaining('Sync to 00:15'), findsOneWidget);

        // Play/Pause toggle while detached preserves manual reading spot
        await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(detachedOffset, 1.0));

        // Playback advances past the user's reading viewport (04:30 -> segment 18 below)
        fakePlayer.simulatePosition(const Duration(minutes: 4, seconds: 30));
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(detachedOffset, 1.0));
        expect(
          tester
              .widget<Icon>(find.byKey(const Key('reader_sync_pill_icon')))
              .icon,
          Icons.arrow_downward_rounded,
        );
        expect(find.textContaining('Sync to 04:30'), findsOneWidget);

        // Tapping the re-sync pill scrolls down to segment 18, hides pill, and resumes auto-scroll
        await tester.tap(find.byKey(const Key('reader_sync_pill')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);
        final seg18Rect = tester.getRect(find.byKey(const Key('segment_row_18')));
        expect(seg18Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg18Rect.top, lessThan(viewportRect.bottom));
        expect(controller.offset, greaterThan(detachedOffset));

        // Future playback transitions now auto-scroll again (e.g., jumping back up to 00:30)
        fakePlayer.simulatePosition(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        final seg2Rect = tester.getRect(find.byKey(const Key('segment_row_2')));
        expect(seg2Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg2Rect.top, lessThan(viewportRect.bottom));
      },
    );

    testWidgets(
      'explicit seek actions and session switch re-engage auto-scroll after manual detachment',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final segmentsA = List<TranscriptSegment>.generate(
          18,
          (i) => TranscriptSegment(
            startTime: Duration(seconds: i * 15),
            text:
                'Track A paragraph ${i + 1}: Explicit seeks always pull the reader right back into sync.',
          ),
        );
        final sessionA = TranscriptSession(
          id: 's-seek-a',
          title: 'Track A',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 4, seconds: 30),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/a.mp3',
          segments: segmentsA,
        );
        final sessionB = TranscriptSession(
          id: 's-seek-b',
          title: 'Track B',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 3),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/b.mp3',
          segments: List<TranscriptSegment>.generate(
            12,
            (i) => TranscriptSegment(
              startTime: Duration(seconds: i * 15),
              text: 'Track B paragraph ${i + 1}: Fresh session starts synced at the top.',
            ),
          ),
        );

        final (container, fakePlayer) = await buildReaderContainer(sessionA);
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

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final controller = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!;

        // Advance to 00:30 (segment 2), then manually scroll far away
        fakePlayer.simulatePosition(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        await tester.drag(scrollFinder, const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);
        final offsetBeforeSeek = controller.offset;

        // Rewind 10s re-engages sync, hides pill, and scrolls back upward toward 00:20
        await tester.tap(find.byKey(const Key('reader_rewind_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);
        expect(controller.offset, lessThan(offsetBeforeSeek));

        // Manually detach again, then switch to session B -> hides pill & resets to top
        await tester.drag(scrollFinder, const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);

        container.read(activeSessionProvider.notifier).setSession(sessionB);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);
        expect(controller.offset, closeTo(0.0, 1.0));
      },
    );

    testWidgets(
      'Smart Clean mode stays free-scrolling without forced sync or re-sync pill',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = TranscriptSession(
          id: 's-smart-long',
          title: 'Long Clean Prose',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 4),
          mode: TranscriptionMode.smart,
          audioFilePath: '/tmp/smart_long.wav',
          segments: List<TranscriptSegment>.generate(
            14,
            (i) => TranscriptSegment(
              startTime: Duration.zero,
              text:
                  'Cleaned editorial paragraph ${i + 1} without per-paragraph timestamps, letting the reader scroll freely at their own pace while listening.',
            ),
          ),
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

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final controller = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!;

        // User scrolls down freely
        await tester.drag(scrollFinder, const Offset(0, -300));
        await tester.pumpAndSettle();
        final userOffset = controller.offset;
        expect(userOffset, greaterThan(150));
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);

        // Playback advances & seeks do not move scroll position or show sync pill
        fakePlayer.simulatePosition(const Duration(minutes: 2));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reader_forward_btn')));
        await tester.pumpAndSettle();

        expect(controller.offset, closeTo(userOffset, 1.0));
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);
      },
    );

    testWidgets(
      'auto-resumes scroll sync automatically after 3 seconds of idle time during playback and resets countdown on continued scrolling',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final segments = List<TranscriptSegment>.generate(
          20,
          (i) => TranscriptSegment(
            startTime: Duration(seconds: i * 15),
            text:
                'Verse ${i + 1}: After glancing around the lyrics, TransAudio glides smoothly back to the playing moment automatically.',
          ),
        );
        final session = TranscriptSession(
          id: 's-auto-resume',
          title: 'Auto Resume Test',
          createdAt: DateTime(2026, 12, 19),
          duration: const Duration(minutes: 5),
          mode: TranscriptionMode.verbatim,
          audioFilePath: '/tmp/auto_resume.mp3',
          segments: segments,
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

        final scrollFinder = find.byKey(const Key('reader_transcript_scroll'));
        final controller = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!;
        final viewportRect = tester.getRect(scrollFinder);

        // Start playback at 00:15 (segment 1)
        fakePlayer.simulatePosition(const Duration(seconds: 15));
        await fakePlayer.play();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // User manually drags down far past segment 2 while playing
        await tester.drag(scrollFinder, const Offset(0, -600));
        await tester.pump();
        await tester.drag(scrollFinder, const Offset(0, -600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final firstDetachedOffset = controller.offset;
        expect(firstDetachedOffset, greaterThan(900));
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);

        // Wait 2 seconds (< 3s delay): still detached, pill still visible
        await tester.pump(const Duration(seconds: 2));
        expect(controller.offset, closeTo(firstDetachedOffset, 1.0));
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);

        // Continued manual drag resets the 3s countdown
        await tester.drag(scrollFinder, const Offset(0, -150));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final secondDetachedOffset = controller.offset;
        expect(secondDetachedOffset, greaterThan(firstDetachedOffset));

        // Advance 2s after second drag (total > 4s since first drag, only 2s since second) -> STILL paused
        await tester.pump(const Duration(seconds: 2));
        expect(controller.offset, closeTo(secondDetachedOffset, 1.0));
        expect(find.byKey(const Key('reader_sync_pill')), findsOneWidget);

        // Advance playback to 00:30 (segment 2, still above) and finish remaining idle delay (> 3s total)
        fakePlayer.simulatePosition(const Duration(seconds: 30));
        await tester.pump(const Duration(milliseconds: 1100));
        // Allow smooth animateTo + AnimatedSwitcher transition to complete
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Auto-sync resumed automatically: pill hidden & viewport scrolled back UP to segment 2!
        expect(find.byKey(const Key('reader_sync_pill')), findsNothing);
        expect(controller.offset, lessThan(secondDetachedOffset));
        final seg2Rect = tester.getRect(find.byKey(const Key('segment_row_2')));
        expect(seg2Rect.top, greaterThanOrEqualTo(viewportRect.top - 1));
        expect(seg2Rect.top, lessThan(viewportRect.bottom));
      },
    );
  });
}
