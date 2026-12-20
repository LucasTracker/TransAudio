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
import 'package:transaudio/features/saved/remove_saved_transcription_dialog.dart';
import 'package:transaudio/features/saved/removing_transcription_screen.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/service_providers.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('3d. Saved Transcriptions', () {
    testWidgets(
      'persists saved sessions, filters by Songs/Voice and search, and reopens in Reader',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'transaudio_profile_name': 'Maya Lin',
          'transaudio_onboarding_complete': true,
          'transaudio_demo_mode': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final fakePlayer = FakeAudioPlayerService();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
            audioPlayerProvider.overrideWithValue(fakePlayer),
            screenRegistryProvider.overrideWithValue(
              buildProductionScreenRegistry(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appConfigProvider.notifier).hydrate();

        final savedNotifier = container.read(savedTranscriptsProvider.notifier);
        await savedNotifier.saveOrUpdate(
          TranscriptSession(
            id: 'song-1',
            title: 'My Sacrifice — Creed',
            createdAt: DateTime(2026, 12, 18, 12),
            duration: const Duration(minutes: 4, seconds: 54),
            mode: TranscriptionMode.verbatim,
            sourceKind: TranscriptSourceKind.song,
            audioFilePath: '/recordings/my_sacrifice.mp3',
            segments: const [
              TranscriptSegment(
                startTime: Duration.zero,
                text: 'Hello my friend we meet again.',
              ),
              TranscriptSegment(
                startTime: Duration(seconds: 32),
                text: 'It has been a while where should we begin.',
              ),
            ],
          ),
        );
        await savedNotifier.saveOrUpdate(
          TranscriptSession(
            id: 'voice-1',
            title: 'Product Sync: Latency & Upload',
            createdAt: DateTime(2026, 12, 18, 14),
            duration: const Duration(minutes: 4, seconds: 15),
            mode: TranscriptionMode.verbatim,
            sourceKind: TranscriptSourceKind.voice,
            segments: const [
              TranscriptSegment(
                startTime: Duration.zero,
                text: 'Good morning everyone.',
              ),
            ],
          ),
        );

        final router = container.read(appRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );

        // Open Saved from Voice Canvas header button
        router.go(AppRoutes.canvas);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byKey(const Key('open_saved_btn')));
        await tester.pumpAndSettle();

        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('My Sacrifice — Creed'), findsOneWidget);
        expect(find.text('Product Sync: Latency & Upload'), findsOneWidget);

        // Filter: Songs
        await tester.tap(find.byKey(const Key('saved_filter_song')));
        await tester.pumpAndSettle();
        expect(find.text('My Sacrifice — Creed'), findsOneWidget);
        expect(find.text('Product Sync: Latency & Upload'), findsNothing);

        // Filter: Voice
        await tester.tap(find.byKey(const Key('saved_filter_voice')));
        await tester.pumpAndSettle();
        expect(find.text('Product Sync: Latency & Upload'), findsOneWidget);
        expect(find.text('My Sacrifice — Creed'), findsNothing);

        // Back to All + Search
        await tester.tap(find.byKey(const Key('saved_filter_all')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('saved_search_field')),
          'Sacrifice',
        );
        await tester.pumpAndSettle();
        expect(find.text('My Sacrifice — Creed'), findsOneWidget);
        expect(find.text('Product Sync: Latency & Upload'), findsNothing);

        // Empty search state
        await tester.enterText(
          find.byKey(const Key('saved_search_field')),
          'nonexistent-query',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('No saved transcriptions match your search.'),
          findsOneWidget,
        );

        // Clear search and tap item -> opens in Reader
        await tester.enterText(find.byKey(const Key('saved_search_field')), '');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('saved_item_song-1')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('reader_title_text')), findsOneWidget);
        expect(find.text('My Sacrifice — Creed'), findsOneWidget);
        expect(find.text('Hello my friend we meet again.'), findsOneWidget);
        // Plays & scrubs saved local song directly with zero Gemini re-upload
        expect(fakePlayer.lastLoadedFilePath, '/recordings/my_sacrifice.mp3');
        await tester.tap(find.byKey(const Key('reader_play_pause_btn')));
        await tester.pump();
        expect(fakePlayer.currentState.isPlaying, isTrue);
        await tester.tap(find.byKey(const Key('segment_row_1')));
        await tester.pump();
        expect(fakePlayer.seekHistory, contains(const Duration(seconds: 32)));
      },
    );
  });

  group('3e. Remove Saved Transcription dialog', () {
    testWidgets(
      'renders item preview and returns false on Cancel/Close and true on Remove from Saved',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = TranscriptSession(
          id: 'song-3e',
          title: 'Midnight Echoes (Acoustic)',
          createdAt: DateTime(2026, 12, 18),
          duration: const Duration(minutes: 3, seconds: 42),
          mode: TranscriptionMode.verbatim,
          sourceKind: TranscriptSourceKind.song,
          segments: const [],
        );

        bool? lastResult;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('open_dialog_btn'),
                    onPressed: () async {
                      lastResult = await showRemoveSavedTranscriptionDialog(
                        context,
                        session,
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Open and verify preview + Cancel -> false
        await tester.tap(find.byKey(const Key('open_dialog_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('remove_saved_dialog')), findsOneWidget);
        expect(find.text('Midnight Echoes (Acoustic)'), findsOneWidget);
        expect(find.text('SONG · 03:42 · DEC 18'), findsOneWidget);
        expect(find.text('Remove from Saved'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);

        await tester.tap(find.byKey(const Key('remove_modal_cancel_btn')));
        await tester.pumpAndSettle();
        expect(lastResult, isFalse);

        // Open and tap Close (x) -> false
        await tester.tap(find.byKey(const Key('open_dialog_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('remove_modal_close_btn')));
        await tester.pumpAndSettle();
        expect(lastResult, isFalse);

        // Open and tap Remove from Saved -> true
        await tester.tap(find.byKey(const Key('open_dialog_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('remove_modal_confirm_btn')));
        await tester.pumpAndSettle();
        expect(lastResult, isTrue);
      },
    );
  });

  group('3e-b. Removing Transcription screen', () {
    testWidgets(
      'displays removal feedback without Replay button and auto-returns to /saved',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'transaudio_profile_name': 'Maya Lin',
          'transaudio_onboarding_complete': true,
          'transaudio_demo_mode': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
            audioPlayerProvider.overrideWithValue(FakeAudioPlayerService()),
            screenRegistryProvider.overrideWithValue(
              buildProductionScreenRegistry(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appConfigProvider.notifier).hydrate();

        container
            .read(lastRemovedSessionProvider.notifier)
            .setRemoved(
              TranscriptSession(
                id: 'song-3eb',
                title: 'Midnight Echoes (Acoustic)',
                createdAt: DateTime(2026, 12, 18),
                duration: const Duration(minutes: 3, seconds: 42),
                mode: TranscriptionMode.verbatim,
                segments: const [],
              ),
            );

        final router = container.read(appRouterProvider);
        router.go(AppRoutes.removingSaved);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('LIBRARY UPDATED · 1 ITEM CLEARED'), findsOneWidget);
        expect(find.text('Midnight Echoes (Acoustic)'), findsOneWidget);
        expect(find.text('Replay'), findsNothing);
        expect(find.byKey(const Key('removing_check_graphic')), findsOneWidget);
        expect(find.byKey(const Key('removing_progress_bar')), findsOneWidget);

        // Wait past the 1500ms default auto-return delay
        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();

        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.saved,
        );
        expect(find.byKey(const Key('saved_search_field')), findsOneWidget);
      },
    );

    testWidgets(
      'top-left Back button returns immediately to /saved before auto-return fires',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'transaudio_profile_name': 'Maya Lin',
          'transaudio_onboarding_complete': true,
          'transaudio_demo_mode': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final prod = buildProductionScreenRegistry();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
            audioPlayerProvider.overrideWithValue(FakeAudioPlayerService()),
            screenRegistryProvider.overrideWithValue(
              TransAudioScreenRegistry(
                splash: prod.splash,
                onboardingProfile: prod.onboardingProfile,
                onboardingKey: prod.onboardingKey,
                onboardingPermissions: prod.onboardingPermissions,
                onboardingComplete: prod.onboardingComplete,
                canvas: prod.canvas,
                saved: prod.saved,
                removingSaved: (_) => const RemovingTranscriptionScreen(
                  autoReturnDelay: Duration(seconds: 5),
                ),
                staging: prod.staging,
                transcribing: prod.transcribing,
                reader: prod.reader,
                preferences: prod.preferences,
                preferencesSaved: prod.preferencesSaved,
                keyRemoved: prod.keyRemoved,
                addKey: prod.addKey,
                keyRestored: prod.keyRestored,
                editProfile: prod.editProfile,
                profileSaved: prod.profileSaved,
                error: prod.error,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appConfigProvider.notifier).hydrate();

        final router = container.read(appRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );

        router.go(AppRoutes.removingSaved);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('removing_back_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('removing_back_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('saved_search_field')), findsOneWidget);
      },
    );
  });

  group('3d -> 3e -> 3e-b -> 3f deletion and empty library flows', () {
    testWidgets(
      'trash icon and swipe-to-delete open 3e modal, preserve on cancel, and flow through 3e-b into 3f when last item removed',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'transaudio_profile_name': 'Maya Lin',
          'transaudio_onboarding_complete': true,
          'transaudio_demo_mode': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
            audioPlayerProvider.overrideWithValue(FakeAudioPlayerService()),
            screenRegistryProvider.overrideWithValue(
              buildProductionScreenRegistry(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appConfigProvider.notifier).hydrate();

        final savedNotifier = container.read(savedTranscriptsProvider.notifier);
        await savedNotifier.saveOrUpdate(
          TranscriptSession(
            id: 'song-a',
            title: 'Midnight Echoes (Acoustic)',
            createdAt: DateTime(2026, 12, 18, 12),
            duration: const Duration(minutes: 3, seconds: 42),
            mode: TranscriptionMode.verbatim,
            sourceKind: TranscriptSourceKind.song,
            segments: const [],
          ),
        );
        await savedNotifier.saveOrUpdate(
          TranscriptSession(
            id: 'voice-b',
            title: 'Product Sync: Latency & Upload',
            createdAt: DateTime(2026, 12, 18, 14),
            duration: const Duration(minutes: 4, seconds: 15),
            mode: TranscriptionMode.verbatim,
            sourceKind: TranscriptSourceKind.voice,
            segments: const [],
          ),
        );

        final router = container.read(appRouterProvider);
        router.go(AppRoutes.saved);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('All (2)'), findsOneWidget);
        expect(find.byKey(const Key('saved_delete_btn_song-a')), findsOneWidget);

        // Tap trash icon -> opens 3e confirmation without opening Reader
        await tester.tap(find.byKey(const Key('saved_delete_btn_song-a')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('remove_saved_dialog')), findsOneWidget);
        expect(find.byKey(const Key('reader_title_text')), findsNothing);
        expect(
          find.byKey(const Key('remove_modal_preview_title')),
          findsOneWidget,
        );
        expect(find.text('SONG · 03:42 · DEC 18'), findsNWidgets(2));

        // Cancel preserves the item
        await tester.tap(find.byKey(const Key('remove_modal_cancel_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('remove_saved_dialog')), findsNothing);
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Midnight Echoes (Acoustic)'), findsOneWidget);

        // Confirm delete via trash icon -> 3e-b -> auto-returns to 3d with 1 item left
        await tester.tap(find.byKey(const Key('saved_delete_btn_song-a')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('remove_modal_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.removingSaved,
        );
        expect(find.text('LIBRARY UPDATED · 1 ITEM CLEARED'), findsOneWidget);
        expect(find.text('Midnight Echoes (Acoustic)'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();

        expect(router.routeInformationProvider.value.uri.path, AppRoutes.saved);
        expect(find.text('All (1)'), findsOneWidget);
        expect(find.text('Midnight Echoes (Acoustic)'), findsNothing);
        expect(find.text('Product Sync: Latency & Upload'), findsOneWidget);

        // Swipe-to-delete opens 3e modal; cancel keeps card intact
        await tester.drag(
          find.byKey(const Key('saved_item_voice-b')),
          const Offset(-400, 0),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('remove_saved_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('remove_modal_close_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Product Sync: Latency & Upload'), findsOneWidget);

        // Swipe-to-delete again and confirm -> removes final item -> 3e-b -> 3f empty library
        await tester.drag(
          find.byKey(const Key('saved_item_voice-b')),
          const Offset(-400, 0),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('remove_modal_confirm_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.removingSaved,
        );

        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();

        // Now on 3f. Saved Transcriptions (Empty)
        expect(router.routeInformationProvider.value.uri.path, AppRoutes.saved);
        expect(find.text('All (0)'), findsOneWidget);
        expect(find.text('0 SAVED ITEMS'), findsOneWidget);
        expect(
          find.byKey(const Key('saved_empty_library_card')),
          findsOneWidget,
        );
        final searchField = tester.widget<TextField>(
          find.byKey(const Key('saved_search_field')),
        );
        expect(searchField.enabled, isFalse);
      },
    );

    testWidgets(
      '3f empty library state triggers direct audio import into staging',
      (tester) async {
        tester.view.physicalSize = const Size(390, 884);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'transaudio_profile_name': 'Maya Lin',
          'transaudio_onboarding_complete': true,
          'transaudio_demo_mode': true,
        });
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
            audioPlayerProvider.overrideWithValue(FakeAudioPlayerService()),
            screenRegistryProvider.overrideWithValue(
              buildProductionScreenRegistry(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(appConfigProvider.notifier).hydrate();

        final router = container.read(appRouterProvider);
        router.go(AppRoutes.saved);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TransAudioApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0 SAVED ITEMS'), findsOneWidget);
        expect(find.text('Import an audio file'), findsOneWidget);
        expect(find.byKey(const Key('saved_empty_text')), findsNothing);

        await tester.tap(find.byKey(const Key('saved_empty_import_btn')));
        await tester.pumpAndSettle();

        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.staging,
        );
        expect(find.byKey(const Key('staged_file_name')), findsOneWidget);
      },
    );
  });
}
