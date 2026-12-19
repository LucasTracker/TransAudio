import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/voice_canvas/audio_staging_screen.dart';
import 'package:transaudio/features/voice_canvas/file_picker_bridge.dart';
import 'package:transaudio/features/voice_canvas/transcribing_screen.dart';
import 'package:transaudio/features/voice_canvas/voice_canvas_screen.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/gemini/gemini_transcribe_client.dart';
import 'package:transaudio/services/service_providers.dart';

class _DeniedMicPermissionBridge implements PermissionBridge {
  @override
  Future<bool> hasMicrophone() async => false;

  @override
  Future<void> openSettings() async {}

  @override
  Future<bool> requestAudioFiles() async => true;

  @override
  Future<bool> requestMicrophone() async => false;

  @override
  Future<bool> requestNotifications() async => true;
}

class _FakeFilePickerBridge implements FilePickerBridge {
  _FakeFilePickerBridge(this.nextFile);
  PickedAudioFile? nextFile;

  @override
  Future<PickedAudioFile?> pickAudioFile() async => nextFile;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<ProviderContainer> buildContainer({
    bool demoMode = false,
    String? apiKey = 'AIzaSyKey',
    PickedAudioFile? pickedFile,
    http.Client? mockHttp,
    PermissionBridge? permBridge,
  }) async {
    SharedPreferences.setMockInitialValues({
      'transaudio_profile_name': 'Maya Lin',
      'transaudio_onboarding_complete': true,
      'transaudio_demo_mode': demoMode,
    });
    final prefs = await SharedPreferences.getInstance();
    final base = TransAudioScreenRegistry.placeholders();
    final registry = TransAudioScreenRegistry(
      splash: base.splash,
      onboardingProfile: base.onboardingProfile,
      onboardingKey: base.onboardingKey,
      onboardingPermissions: base.onboardingPermissions,
      onboardingComplete: base.onboardingComplete,
      canvas: (_) => const VoiceCanvasScreen(),
      staging: (_) => const AudioStagingScreen(),
      transcribing: (_) => const TranscribingScreen(demoDelay: Duration.zero),
      reader: base.reader,
      preferences: base.preferences,
      preferencesSaved: base.preferencesSaved,
      keyRemoved: base.keyRemoved,
      addKey: base.addKey,
      keyRestored: base.keyRestored,
      editProfile: base.editProfile,
      profileSaved: base.profileSaved,
      error: base.error,
    );

    final httpClient =
        mockHttp ?? MockClient((_) async => http.Response('error', 500));

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        keyStorageProvider.overrideWithValue(
          InMemoryKeyStore(initialKey: apiKey),
        ),
        permissionBridgeProvider.overrideWithValue(
          permBridge ?? _DeniedMicPermissionBridge(),
        ),
        filePickerBridgeProvider.overrideWithValue(
          _FakeFilePickerBridge(pickedFile),
        ),
        geminiFilesClientProvider.overrideWithValue(
          GeminiFilesClient(
            httpClient: httpClient,
            readFileBytes: (f) async => f.readAsBytesSync(),
          ),
        ),
        geminiTranscribeClientProvider.overrideWithValue(
          GeminiTranscribeClient(
            httpClient: httpClient,
            filesClient: GeminiFilesClient(
              httpClient: httpClient,
              readFileBytes: (f) async => f.readAsBytesSync(),
            ),
          ),
        ),
        screenRegistryProvider.overrideWithValue(registry),
      ],
    );
    await container.read(appConfigProvider.notifier).hydrate();
    return container;
  }

  group('Group 4 - Voice Canvas & Audio Staging', () {
    testWidgets('Demo Mode shows badge, stages demo file, and opens Reader',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await buildContainer(demoMode: true, apiKey: null);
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

      router.go(AppRoutes.canvas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('demo_mode_badge')), findsOneWidget);

      await tester.tap(find.byKey(const Key('import_file_btn')));
      await tester.pumpAndSettle();

      expect(find.text('product-sync-q3.wav'), findsOneWidget);
      await tester.tap(find.byKey(const Key('transcribe_audio_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Transcript Reader'), findsOneWidget);
      expect(container.read(activeSessionProvider)?.isDemo, isTrue);
    });

    testWidgets('Denied microphone routes to E2 and unsupported file routes to E3',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await buildContainer(
        pickedFile: const PickedAudioFile(
          path: '/tmp/notes.pdf',
          name: 'notes.pdf',
          sizeBytes: 1024,
        ),
      );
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
      router.go(AppRoutes.canvas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Mic denied -> E2
      await tester.tap(find.byKey(const Key('capture_live_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Error E2'), findsOneWidget);

      // Back to canvas -> unsupported file -> E3
      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byKey(const Key('import_file_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Error E3'), findsOneWidget);
    });

    testWidgets('Staging allows Replace and interrupted transcription routes to E4 keeping file staged',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tmpDir = Directory.systemTemp.createTempSync('staging_test');
      addTearDown(() => tmpDir.deleteSync(recursive: true));
      final audio1 = File('${tmpDir.path}/first.wav')..writeAsBytesSync([1, 2]);
      final audio2 = File('${tmpDir.path}/second.mp3')
        ..writeAsBytesSync([1, 2, 3, 4]);

      final container = await buildContainer(
        pickedFile: PickedAudioFile(
          path: audio2.path,
          name: 'second.mp3',
          sizeBytes: 4,
          duration: const Duration(minutes: 2),
        ),
        mockHttp: MockClient((_) async => http.Response('server error', 503)),
      );
      addTearDown(container.dispose);

      container.read(stagedAudioProvider.notifier).stage(
        StagedAudioFile(
          filePath: audio1.path,
          fileName: 'first.wav',
          mimeType: 'audio/wav',
          sizeBytes: 2,
          duration: const Duration(seconds: 30),
        ),
      );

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
      router.go(AppRoutes.staging);
      await tester.pumpAndSettle();

      expect(find.text('first.wav'), findsOneWidget);

      // Replace updates staged metadata
      await tester.tap(find.byKey(const Key('replace_staged_file_btn')));
      await tester.pumpAndSettle();
      expect(find.text('second.mp3'), findsOneWidget);

      // Transcribe fails with 503 -> routes to E4 while preserving staged file
      await tester.tap(find.byKey(const Key('transcribe_audio_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Error E4'), findsOneWidget);
      expect(container.read(stagedAudioProvider)?.fileName, 'second.mp3');
    });
  });
}
