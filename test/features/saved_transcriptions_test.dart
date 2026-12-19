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
}
