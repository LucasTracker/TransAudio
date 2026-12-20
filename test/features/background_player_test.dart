import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/app.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/service_providers.dart';

class _AllowAllPermissions implements PermissionBridge {
  @override
  Future<bool> hasMicrophone() async => true;

  @override
  Future<void> openSettings() async {}

  @override
  Future<bool> requestAudioFiles() async => true;

  @override
  Future<bool> requestMicrophone() async => true;

  @override
  Future<bool> requestNotifications() async => true;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final sampleSong = TranscriptSession(
    id: 'song-4b',
    title: 'Midnight Echoes (Acoustic)',
    createdAt: DateTime(2026, 12, 19),
    duration: const Duration(minutes: 3, seconds: 42),
    mode: TranscriptionMode.verbatim,
    sourceKind: TranscriptSourceKind.song,
    audioFilePath: '/tmp/midnight.mp3',
    segments: const [
      TranscriptSegment(
        startTime: Duration.zero,
        text: 'Soft acoustic strings open in the quiet room.',
      ),
      TranscriptSegment(
        startTime: Duration(minutes: 1, seconds: 14),
        text: 'And the cobalt light spills across the floor.',
      ),
    ],
  );

  Future<
    (ProviderContainer, FakeAudioPlayerService, StreamController<bool>)
  >
  buildAppContainer({List<TranscriptSession> saved = const []}) async {
    SharedPreferences.setMockInitialValues({
      'transaudio_profile_name': 'Maya Lin',
      'transaudio_onboarding_complete': true,
      'transaudio_demo_mode': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final fakePlayer = FakeAudioPlayerService();
    final notifClicks = StreamController<bool>.broadcast();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
        audioPlayerProvider.overrideWithValue(fakePlayer),
        notificationClickStreamProvider.overrideWithValue(notifClicks.stream),
        permissionBridgeProvider.overrideWithValue(_AllowAllPermissions()),
        screenRegistryProvider.overrideWithValue(
          buildProductionScreenRegistry(),
        ),
      ],
    );
    await container.read(appConfigProvider.notifier).hydrate();
    for (final s in saved) {
      await container.read(savedTranscriptsProvider.notifier).saveOrUpdate(s);
    }
    return (container, fakePlayer, notifClicks);
  }

  group('Background Player Notification & Mini-Player', () {
    testWidgets(
      'mini-player hides on /reader, shows on workspace routes with live cues, handles transport, tap-to-return, and stop',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final (container, fakePlayer, notifClicks) = await buildAppContainer(
          saved: [sampleSong],
        );
        addTearDown(() async {
          await notifClicks.close();
          container.dispose();
        });

        container.read(activeSessionProvider.notifier).setSession(sampleSong);
        final router = container.read(appRouterProvider);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        router.go(AppRoutes.reader);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // On /reader, mini-player is hidden to avoid duplicate transport dock
        expect(find.byKey(const Key('background_mini_player')), findsNothing);

        // Start playback and navigate back to /canvas
        await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
        await tester.pump();
        expect(fakePlayer.currentState.isPlaying, isTrue);

        await tester.tap(find.byKey(const Key('reader_back_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();

        // Mini-player appears on /canvas with title & live cue 0
        final miniPlayer = find.byKey(const Key('background_mini_player'));
        expect(miniPlayer, findsOneWidget);
        expect(
          find.descendant(
            of: miniPlayer,
            matching: find.text('Midnight Echoes (Acoustic)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: miniPlayer,
            matching: find.text('Soft acoustic strings open in the quiet room.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: miniPlayer, matching: find.text('00:00')),
          findsOneWidget,
        );

        // Advancing playback updates mini-player transcription cue in real time
        fakePlayer.simulatePosition(const Duration(minutes: 1, seconds: 14));
        await tester.pump();
        expect(
          find.descendant(
            of: miniPlayer,
            matching: find.text('And the cobalt light spills across the floor.'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('mini_player_cue_time')), findsOneWidget);
        expect(
          find.descendant(of: miniPlayer, matching: find.text('01:14')),
          findsOneWidget,
        );

        // Transport controls work directly from mini-player
        await tester.tap(find.byKey(const Key('mini_player_forward_btn')));
        await tester.pump();
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 1, seconds: 24),
        );

        await tester.tap(find.byKey(const Key('mini_player_rewind_btn')));
        await tester.pump();
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 1, seconds: 14),
        );

        await tester.tap(find.byKey(const Key('mini_player_play_pause_btn')));
        await tester.pump();
        expect(fakePlayer.currentState.isPlaying, isFalse);

        // Tapping the mini-player opens /reader without resetting position
        await tester.tap(find.byKey(const Key('mini_player_open_reader_tap')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('reader_title_text')), findsOneWidget);
        expect(find.byKey(const Key('background_mini_player')), findsNothing);
        expect(
          fakePlayer.currentState.position,
          const Duration(minutes: 1, seconds: 14),
        );

        // Navigate to /saved and dismiss via Close/Stop
        router.go(AppRoutes.saved);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('background_mini_player')), findsOneWidget);

        await tester.tap(find.byKey(const Key('mini_player_close_btn')));
        await tester.pump();
        expect(fakePlayer.stopCalls, 1);
        expect(find.byKey(const Key('background_mini_player')), findsNothing);
      },
    );

    testWidgets(
      'notification tap routes directly to /reader and live capture pauses background playback',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final (container, fakePlayer, notifClicks) = await buildAppContainer(
          saved: [sampleSong],
        );
        addTearDown(() async {
          await notifClicks.close();
          container.dispose();
        });

        container.read(activeSessionProvider.notifier).setSession(sampleSong);
        await fakePlayer.loadSession(sampleSong, ownerName: 'Maya Lin');
        await fakePlayer.play();

        final router = container.read(appRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        router.go(AppRoutes.canvas);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Emitting OS notification click navigates straight to /reader
        notifClicks.add(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('reader_title_text')), findsOneWidget);

        // Return to /canvas and start live/demo capture -> pauses background playback
        router.go(AppRoutes.canvas);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(fakePlayer.currentState.isPlaying, isTrue);

        await tester.tap(find.byKey(const Key('capture_live_btn')));
        await tester.pump();
        expect(fakePlayer.currentState.isPlaying, isFalse);

        // Stop demo capture cleanly and drain the demo caption stream's delay timer
        await tester.tap(find.byKey(const Key('capture_live_btn')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'deleting currently playing saved transcription stops background playback',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final (container, fakePlayer, notifClicks) = await buildAppContainer(
          saved: [sampleSong],
        );
        addTearDown(() async {
          await notifClicks.close();
          container.dispose();
        });

        container.read(activeSessionProvider.notifier).setSession(sampleSong);
        await fakePlayer.loadSession(sampleSong, ownerName: 'Maya Lin');
        await fakePlayer.play();

        final router = container.read(appRouterProvider);
        router.go(AppRoutes.saved);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('background_mini_player')), findsOneWidget);

        // Swipe-to-delete opens 3e confirmation modal; playback continues until confirmed
        await tester.drag(
          find.byKey(const Key('saved_item_song-4b')),
          const Offset(-400, 0),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const Key('remove_saved_dialog')), findsOneWidget);
        expect(fakePlayer.stopCalls, 0);
        expect(fakePlayer.currentState.isPlaying, isTrue);

        // Confirming removal stops playback, clears active session, and routes to 3e-b
        await tester.tap(find.byKey(const Key('remove_modal_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(fakePlayer.stopCalls, 1);
        expect(fakePlayer.currentState.isLoaded, isFalse);
        expect(container.read(activeSessionProvider), isNull);
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.removingSaved,
        );
        expect(find.byKey(const Key('background_mini_player')), findsNothing);

        // Auto-return brings user back to 3f empty library state
        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, AppRoutes.saved);
        expect(find.text('0 SAVED ITEMS'), findsOneWidget);
        expect(find.byKey(const Key('background_mini_player')), findsNothing);
      },
    );
  });
}
