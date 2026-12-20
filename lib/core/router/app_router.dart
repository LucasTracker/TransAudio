import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';

/// Screen builder registry so all 25 routes are wired cleanly and testable.
class TransAudioScreenRegistry {
  const TransAudioScreenRegistry({
    required this.splash,
    required this.onboardingProfile,
    required this.onboardingKey,
    required this.onboardingPermissions,
    required this.onboardingComplete,
    required this.canvas,
    this.saved,
    this.removingSaved,
    required this.staging,
    required this.transcribing,
    required this.reader,
    required this.preferences,
    required this.preferencesSaved,
    required this.keyRemoved,
    required this.addKey,
    required this.keyRestored,
    required this.editProfile,
    required this.profileSaved,
    required this.error,
  });

  final WidgetBuilder splash;
  final WidgetBuilder onboardingProfile;
  final WidgetBuilder onboardingKey;
  final WidgetBuilder onboardingPermissions;
  final WidgetBuilder onboardingComplete;
  final WidgetBuilder canvas;
  final WidgetBuilder? saved;
  final WidgetBuilder? removingSaved;
  final WidgetBuilder staging;
  final WidgetBuilder transcribing;
  final WidgetBuilder reader;
  final WidgetBuilder preferences;
  final WidgetBuilder preferencesSaved;
  final WidgetBuilder keyRemoved;
  final WidgetBuilder addKey;
  final WidgetBuilder keyRestored;
  final WidgetBuilder editProfile;
  final WidgetBuilder profileSaved;
  final Widget Function(BuildContext context, AppErrorCode code) error;

  factory TransAudioScreenRegistry.placeholders() {
    Widget stub(String title) => Scaffold(body: Center(child: Text(title)));
    return TransAudioScreenRegistry(
      splash: (_) => stub('Splash'),
      onboardingProfile: (_) => stub('Onboarding Profile'),
      onboardingKey: (_) => stub('Onboarding Key'),
      onboardingPermissions: (_) => stub('Onboarding Permissions'),
      onboardingComplete: (_) => stub('Onboarding Complete'),
      canvas: (_) => stub('Voice Canvas'),
      saved: (_) => stub('Saved Transcriptions'),
      removingSaved: (_) => stub('Removing Transcription'),
      staging: (_) => stub('Audio Staging'),
      transcribing: (_) => stub('Transcribing'),
      reader: (_) => stub('Transcript Reader'),
      preferences: (_) => stub('Preferences'),
      preferencesSaved: (_) => stub('Preferences Saved'),
      keyRemoved: (_) => stub('API Key Removed'),
      addKey: (_) => stub('Add New Key'),
      keyRestored: (_) => stub('API Key Restored'),
      editProfile: (_) => stub('Edit Profile'),
      profileSaved: (_) => stub('Profile Saved'),
      error: (_, code) => stub('Error ${code.routeParam.toUpperCase()}'),
    );
  }
}

final screenRegistryProvider = Provider<TransAudioScreenRegistry>((ref) {
  return TransAudioScreenRegistry.placeholders();
});

final routerRefreshNotifierProvider = Provider<_RouterRefreshNotifier>((ref) {
  final notifier = _RouterRefreshNotifier();
  ref.listen<AppConfigState>(appConfigProvider, (_, _) {
    notifier.notify();
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final screens = ref.watch(screenRegistryProvider);
  final refreshNotifier = ref.watch(routerRefreshNotifierProvider);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final config = ref.read(appConfigProvider);
      return AppRoutes.evaluateRedirect(config, state.matchedLocation);
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => screens.splash(context),
      ),
      GoRoute(
        path: AppRoutes.onboardingProfile,
        builder: (context, state) => screens.onboardingProfile(context),
      ),
      GoRoute(
        path: AppRoutes.onboardingKey,
        builder: (context, state) => screens.onboardingKey(context),
      ),
      GoRoute(
        path: AppRoutes.onboardingPermissions,
        builder: (context, state) => screens.onboardingPermissions(context),
      ),
      GoRoute(
        path: AppRoutes.onboardingComplete,
        builder: (context, state) => screens.onboardingComplete(context),
      ),
      GoRoute(
        path: AppRoutes.canvas,
        builder: (context, state) => screens.canvas(context),
      ),
      GoRoute(
        path: AppRoutes.saved,
        builder: (context, state) =>
            screens.saved?.call(context) ??
            const Scaffold(body: Center(child: Text('Saved Transcriptions'))),
      ),
      GoRoute(
        path: AppRoutes.removingSaved,
        builder: (context, state) =>
            screens.removingSaved?.call(context) ??
            const Scaffold(body: Center(child: Text('Removing Transcription'))),
      ),
      GoRoute(
        path: AppRoutes.staging,
        builder: (context, state) => screens.staging(context),
      ),
      GoRoute(
        path: AppRoutes.transcribing,
        builder: (context, state) => screens.transcribing(context),
      ),
      GoRoute(
        path: AppRoutes.reader,
        builder: (context, state) => screens.reader(context),
      ),
      GoRoute(
        path: AppRoutes.preferences,
        builder: (context, state) => screens.preferences(context),
      ),
      GoRoute(
        path: AppRoutes.preferencesSaved,
        builder: (context, state) => screens.preferencesSaved(context),
      ),
      GoRoute(
        path: AppRoutes.keyRemoved,
        builder: (context, state) => screens.keyRemoved(context),
      ),
      GoRoute(
        path: AppRoutes.addKey,
        builder: (context, state) => screens.addKey(context),
      ),
      GoRoute(
        path: AppRoutes.keyRestored,
        builder: (context, state) => screens.keyRestored(context),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (context, state) => screens.editProfile(context),
      ),
      GoRoute(
        path: AppRoutes.profileSaved,
        builder: (context, state) => screens.profileSaved(context),
      ),
      GoRoute(
        path: AppRoutes.errorPattern,
        builder: (context, state) {
          final code = AppErrorCode.fromRouteParam(
            state.pathParameters['code'],
          );
          return screens.error(context, code);
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
