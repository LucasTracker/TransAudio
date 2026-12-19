import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/app.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/gemini/gemini_transcribe_client.dart';
import 'package:transaudio/services/service_providers.dart';

class _SpyPermissionBridge implements PermissionBridge {
  bool openedSettings = false;

  @override
  Future<bool> hasMicrophone() async => false;

  @override
  Future<void> openSettings() async => openedSettings = true;

  @override
  Future<bool> requestAudioFiles() async => true;

  @override
  Future<bool> requestMicrophone() async => false;

  @override
  Future<bool> requestNotifications() async => true;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Group 7 - Runtime-Mapped Error Recovery (E1-E8)', () {
    testWidgets('renders all 8 error screens E1-E8 with distinct pills and CTAs',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'transaudio_profile_name': 'Maya Lin',
        'transaudio_onboarding_complete': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final spyPerms = _SpyPermissionBridge();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          keyStorageProvider.overrideWithValue(
            InMemoryKeyStore(initialKey: 'AIzaSyKey'),
          ),
          permissionBridgeProvider.overrideWithValue(spyPerms),
          screenRegistryProvider.overrideWithValue(
            buildProductionScreenRegistry(),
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

      for (final code in AppErrorCode.values) {
        router.go(AppRoutes.error(code));
        await tester.pumpAndSettle();
        expect(find.text(code.routeParam.toUpperCase()), findsOneWidget);
        expect(find.byKey(const Key('error_primary_cta')), findsOneWidget);
      }

      // E2 opens OS settings
      router.go(AppRoutes.error(AppErrorCode.e2MicDenied));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('error_primary_cta')));
      await tester.pump();
      expect(spyPerms.openedSettings, isTrue);
    });

    testWidgets('E4 lossless retry submits preserved live WAV to unary Gemini 3.5 Transcribe',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tmpDir = Directory.systemTemp.createTempSync('e4_retry');
      addTearDown(() => tmpDir.deleteSync(recursive: true));
      final wavFile = File('${tmpDir.path}/live-recording.wav')
        ..writeAsBytesSync([82, 73, 70, 70, 0, 0, 0, 0]);

      final mockHttp = MockClient((request) async {
        if (request.url.path.contains('/upload/v1beta/files')) {
          return http.Response(
            '',
            200,
            headers: {
              'x-goog-upload-url':
                  'https://generativelanguage.googleapis.com/upload/session/retry1',
            },
          );
        }
        if (request.url.path.contains('/upload/session/retry1')) {
          return http.Response(
            jsonEncode({
              'file': {
                'name': 'files/retry1',
                'uri': 'https://generativelanguage.googleapis.com/v1beta/files/retry1',
                'mimeType': 'audio/wav',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/v1beta/interactions')) {
          return http.Response(
            jsonEncode({
              'outputs': [
                {
                  'type': 'text',
                  'text': 'Recovered from saved local wav.',
                  'annotations': [
                    {'word': 'Recovered', 'start_time': '0.0s', 'end_time': '0.6s'},
                    {'word': 'successfully.', 'start_time': '0.7s', 'end_time': '1.2s'},
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('', 200);
      });

      SharedPreferences.setMockInitialValues({
        'transaudio_profile_name': 'Maya Lin',
        'transaudio_onboarding_complete': true,
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          keyStorageProvider.overrideWithValue(
            InMemoryKeyStore(initialKey: 'AIzaSyKey'),
          ),
          audioPlayerProvider.overrideWithValue(FakeAudioPlayerService()),
          geminiFilesClientProvider.overrideWithValue(
            GeminiFilesClient(
              httpClient: mockHttp,
              readFileBytes: (f) async => f.readAsBytesSync(),
            ),
          ),
          geminiTranscribeClientProvider.overrideWithValue(
            GeminiTranscribeClient(
              httpClient: mockHttp,
              filesClient: GeminiFilesClient(
                httpClient: mockHttp,
                readFileBytes: (f) async => f.readAsBytesSync(),
              ),
            ),
          ),
          screenRegistryProvider.overrideWithValue(
            buildProductionScreenRegistry(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(appConfigProvider.notifier).hydrate();

      // Simulate preserved WAV from interrupted live stream
      container.read(stagedAudioProvider.notifier).stage(
        StagedAudioFile(
          filePath: wavFile.path,
          fileName: 'live-recording.wav',
          mimeType: 'audio/wav',
          sizeBytes: 8,
          duration: const Duration(seconds: 12),
          fromLiveCapture: true,
        ),
      );
      container.read(lastErrorProvider.notifier).setError(
        const AppError(
          code: AppErrorCode.e4Interrupted,
          fileName: 'live-recording.wav',
          savedProgressPercent: 100,
        ),
      );

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TransAudioApp(),
        ),
      );

      router.go(AppRoutes.error(AppErrorCode.e4Interrupted));
      await tester.pumpAndSettle();
      expect(find.text('live-recording.wav'), findsOneWidget);
      expect(find.text('100% saved'), findsOneWidget);

      // Tap Retry Transcription -> uploads preserved WAV -> opens Reader
      await tester.tap(find.byKey(const Key('error_primary_cta')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('reader_title_text')), findsOneWidget);
      expect(find.text('Recovered successfully.'), findsOneWidget);
    });
  });
}
