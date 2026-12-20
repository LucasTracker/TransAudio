import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/features/player/background_mini_player_bar.dart';

void main() {
  group('AppRoutes redirect guards', () {
    test('first-launch routes to onboarding profile', () {
      const config = AppConfigState(isLoaded: true);
      expect(
        AppRoutes.resolvePostSplashDestination(config),
        AppRoutes.onboardingProfile,
      );
      expect(
        AppRoutes.evaluateRedirect(config, AppRoutes.canvas),
        AppRoutes.onboardingProfile,
      );
    });

    test('returning user with API key routes to Voice Canvas', () {
      const config = AppConfigState(
        isLoaded: true,
        profile: UserProfile(fullName: 'Maya Lin'),
        apiKey: 'AIzaSyValidKey',
        onboardingComplete: true,
      );
      expect(
        AppRoutes.resolvePostSplashDestination(config),
        AppRoutes.canvas,
      );
      expect(AppRoutes.evaluateRedirect(config, AppRoutes.canvas), isNull);
    });

    test('removed key redirects workspace access to key-removed screen', () {
      const config = AppConfigState(
        isLoaded: true,
        profile: UserProfile(fullName: 'Maya Lin'),
        onboardingComplete: true,
        keyRemoved: true,
      );
      expect(
        AppRoutes.resolvePostSplashDestination(config),
        AppRoutes.keyRemoved,
      );
      expect(
        AppRoutes.evaluateRedirect(config, AppRoutes.canvas),
        AppRoutes.keyRemoved,
      );
    });

    test('Demo Mode allows direct access to Voice Canvas', () {
      const config = AppConfigState(
        isLoaded: true,
        profile: UserProfile(fullName: 'Portfolio Reviewer'),
        onboardingComplete: true,
        isDemoMode: true,
      );
      expect(
        AppRoutes.resolvePostSplashDestination(config),
        AppRoutes.canvas,
      );
      expect(AppRoutes.evaluateRedirect(config, AppRoutes.canvas), isNull);
    });

    test('/saved/removing requires workspace access and hides mini-player', () {
      const unauth = AppConfigState(isLoaded: true);
      expect(
        AppRoutes.evaluateRedirect(unauth, AppRoutes.removingSaved),
        AppRoutes.onboardingProfile,
      );

      const auth = AppConfigState(
        isLoaded: true,
        profile: UserProfile(fullName: 'Maya Lin'),
        onboardingComplete: true,
        isDemoMode: true,
      );
      expect(
        AppRoutes.evaluateRedirect(auth, AppRoutes.removingSaved),
        isNull,
      );
      expect(shouldShowMiniPlayerForRoute(AppRoutes.removingSaved), isFalse);
      expect(shouldShowMiniPlayerForRoute(AppRoutes.saved), isTrue);
    });
  });

  group('GoRouter integration', () {
    testWidgets('redirects unauthenticated canvas navigation to onboarding', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final keyStore = InMemoryKeyStore();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          keyStorageProvider.overrideWithValue(keyStore),
        ],
      );
      addTearDown(container.dispose);

      await container.read(appConfigProvider.notifier).hydrate();
      final router = container.read(appRouterProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      router.go(AppRoutes.canvas);
      await tester.pumpAndSettle();
      expect(find.text('Onboarding Profile'), findsOneWidget);

      router.go(AppRoutes.error(AppErrorCode.e4Interrupted));
      await tester.pumpAndSettle();
      expect(find.text('Error E4'), findsOneWidget);
    });
  });
}
