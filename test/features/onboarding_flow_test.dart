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
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_key_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_profile_screen.dart';
import 'package:transaudio/features/onboarding/splash_screen.dart';
import 'package:transaudio/services/gemini/gemini_key_validator.dart';
import 'package:transaudio/services/service_providers.dart';

class _FakePermissionBridge implements PermissionBridge {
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

  Future<ProviderContainer> createContainer({
    required http.Client mockHttp,
    Map<String, Object> initialPrefs = const {},
    String? initialKey,
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final prefs = await SharedPreferences.getInstance();
    final baseScreens = TransAudioScreenRegistry.placeholders();
    final registry = TransAudioScreenRegistry(
      splash: (_) => const SplashScreen(revealDuration: Duration(milliseconds: 10)),
      onboardingProfile: (_) => const OnboardingProfileScreen(),
      onboardingKey: (_) => const OnboardingKeyScreen(),
      onboardingPermissions: (_) => const OnboardingPermissionsScreen(),
      onboardingComplete: (_) => const OnboardingCompleteScreen(),
      canvas: baseScreens.canvas,
      staging: baseScreens.staging,
      transcribing: baseScreens.transcribing,
      reader: baseScreens.reader,
      preferences: baseScreens.preferences,
      preferencesSaved: baseScreens.preferencesSaved,
      keyRemoved: baseScreens.keyRemoved,
      addKey: baseScreens.addKey,
      keyRestored: baseScreens.keyRestored,
      editProfile: baseScreens.editProfile,
      profileSaved: baseScreens.profileSaved,
      error: baseScreens.error,
    );

    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        keyStorageProvider.overrideWithValue(
          InMemoryKeyStore(initialKey: initialKey),
        ),
        geminiKeyValidatorProvider.overrideWithValue(
          GeminiKeyValidator(httpClient: mockHttp),
        ),
        permissionBridgeProvider.overrideWithValue(_FakePermissionBridge()),
        screenRegistryProvider.overrideWithValue(registry),
      ],
    );
  }

  group('Group 3 - Onboarding & Access Flow', () {
    testWidgets('completes Splash -> Profile -> Key -> Permissions -> Complete -> Canvas',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await createContainer(
        mockHttp: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: TransAudioTheme.light(),
            routerConfig: container.read(appRouterProvider),
          ),
        ),
      );

      // 1. Splash routes to 1b. Profile Setup
      await tester.pumpAndSettle();
      expect(find.text('STEP 1 OF 3'), findsOneWidget);

      // Blank name triggers E7
      await tester.tap(find.byKey(const Key('onboarding_profile_next')));
      await tester.pumpAndSettle();
      expect(find.text('Error E7'), findsOneWidget);

      // Return and submit valid profile
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Maya Lin',
      );
      await tester.tap(find.byKey(const Key('onboarding_profile_next')));
      await tester.pumpAndSettle();

      // 1c. Key Setup
      expect(find.text('STEP 2 OF 3'), findsOneWidget);
      expect(find.text('Maya Lin'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onboarding_key_field')),
        'AIzaSyValidKey123',
      );
      await tester.tap(find.byKey(const Key('onboarding_key_next')));
      await tester.pumpAndSettle();

      // 1d. Permissions
      expect(find.text('STEP 3 OF 3'), findsOneWidget);
      expect(find.byKey(const Key('perm_mic_card')), findsOneWidget);
      expect(find.byKey(const Key('perm_folder_card')), findsOneWidget);
      expect(find.byKey(const Key('perm_notifications_card')), findsOneWidget);
      expect(find.text('Background player & lyrics'), findsOneWidget);
      expect(find.text('0 OF 3 PERMISSIONS GRANTED'), findsOneWidget);
      await tester.ensureVisible(find.text('Allow').first);
      await tester.tap(find.text('Allow').first);
      await tester.pumpAndSettle();
      expect(find.text('1 OF 3 PERMISSIONS GRANTED'), findsOneWidget);
      await tester.ensureVisible(find.text('Allow').first);
      await tester.tap(find.text('Allow').first);
      await tester.pumpAndSettle();
      expect(find.text('2 OF 3 PERMISSIONS GRANTED'), findsOneWidget);
      await tester.ensureVisible(find.text('Allow').first);
      await tester.tap(find.text('Allow').first);
      await tester.pumpAndSettle();
      expect(find.text('3 OF 3 PERMISSIONS GRANTED'), findsOneWidget);

      // 1e. Onboarding Complete -> Voice Canvas
      await tester.tap(find.byKey(const Key('onboarding_finish_setup')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('onboarding_start_transcribing')), findsOneWidget);

      await tester.tap(find.byKey(const Key('onboarding_start_transcribing')));
      await tester.pumpAndSettle();
      expect(find.text('Voice Canvas'), findsOneWidget);
    });

    testWidgets('invalid key routes to E8 and Try Demo enters Canvas directly',
        (tester) async {
      final container = await createContainer(
        mockHttp: MockClient((_) async => http.Response('{"error":{}}', 401)),
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: TransAudioTheme.light(),
            routerConfig: container.read(appRouterProvider),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Maya Lin',
      );
      await tester.tap(find.byKey(const Key('onboarding_profile_next')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('onboarding_key_field')),
        'bad-key',
      );
      await tester.tap(find.byKey(const Key('onboarding_key_next')));
      await tester.pumpAndSettle();
      expect(find.text('Error E8'), findsOneWidget);
      expect(
        container.read(lastErrorProvider)?.code,
        AppErrorCode.e8OnboardingKeyError,
      );

      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('try_demo_button')));
      await tester.pumpAndSettle();
      expect(find.text('Voice Canvas'), findsOneWidget);
      expect(container.read(appConfigProvider).isDemoMode, isTrue);
    });
  });
}
