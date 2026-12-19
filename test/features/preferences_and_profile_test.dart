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
import 'package:transaudio/services/gemini/gemini_key_validator.dart';
import 'package:transaudio/services/service_providers.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<ProviderContainer> buildContainer({
    required http.Client mockHttp,
    String? apiKey = 'AIzaSyInitialKey',
    bool demoMode = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'transaudio_profile_name': 'Maya Lin',
      'transaudio_onboarding_complete': true,
      'transaudio_demo_mode': demoMode,
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        keyStorageProvider.overrideWithValue(
          InMemoryKeyStore(initialKey: apiKey),
        ),
        geminiKeyValidatorProvider.overrideWithValue(
          GeminiKeyValidator(httpClient: mockHttp),
        ),
        screenRegistryProvider.overrideWithValue(
          buildProductionScreenRegistry(),
        ),
      ],
    );
    await container.read(appConfigProvider.notifier).hydrate();
    return container;
  }

  group('Group 6 - Preferences, Key Lifecycle & Edit Profile', () {
    testWidgets('updates mode -> 5b, deletes key -> 5c -> adds key 5d -> 5e',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await buildContainer(
        mockHttp: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TransAudioApp(),
        ),
      );
      router.go(AppRoutes.preferences);
      await tester.pumpAndSettle();

      expect(find.text('Maya Lin'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);

      // Change mode to Smart Clean and save -> 5b
      await tester.tap(find.byKey(const Key('prefs_mode_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Smart Clean').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('prefs_save_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('prefs_saved_done_btn')), findsOneWidget);
      expect(
        container.read(appConfigProvider).transcriptionMode,
        TranscriptionMode.smart,
      );

      // Go back to Preferences and delete key -> 5c
      router.go(AppRoutes.preferences);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('prefs_delete_key_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_key_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('key_removed_add_new_btn')), findsOneWidget);
      expect(container.read(appConfigProvider).hasApiKey, isFalse);

      // Add New Key (5d) -> Restored (5e)
      await tester.tap(find.byKey(const Key('key_removed_add_new_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('add_new_key_field')),
        'AIzaSyRestoredKey999',
      );
      await tester.tap(find.byKey(const Key('add_new_key_save_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('key_restored_canvas_btn')), findsOneWidget);
      expect(
        container.read(appConfigProvider).apiKey,
        'AIzaSyRestoredKey999',
      );
    });

    testWidgets('Edit Profile saves valid name -> 6b and blank name -> E6',
        (tester) async {
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await buildContainer(
        mockHttp: MockClient((_) async => http.Response('{}', 401)),
      );
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TransAudioApp(),
        ),
      );
      router.go(AppRoutes.editProfile);
      await tester.pumpAndSettle();

      // Blank name -> E6
      await tester.enterText(
        find.byKey(const Key('edit_profile_name_field')),
        '   ',
      );
      await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
      await tester.pumpAndSettle();
      expect(find.text('E6'), findsOneWidget);
      expect(container.read(appConfigProvider).profile?.fullName, 'Maya Lin');

      // Retry -> valid name -> 6b
      await tester.tap(find.byKey(const Key('error_primary_cta')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('edit_profile_name_field')),
        'Alex Rivera',
      );
      await tester.tap(find.byKey(const Key('edit_profile_save_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_saved_back_btn')), findsOneWidget);
      expect(
        container.read(appConfigProvider).profile?.fullName,
        'Alex Rivera',
      );
    });
  });
}
