import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';

/// Canonical route paths mapping all 25 TransAudio Stitch screens.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboardingProfile = '/onboarding/profile';
  static const onboardingKey = '/onboarding/key';
  static const onboardingPermissions = '/onboarding/permissions';
  static const onboardingComplete = '/onboarding/complete';

  static const canvas = '/canvas';
  static const saved = '/saved';
  static const removingSaved = '/saved/removing';
  static const staging = '/staging';
  static const transcribing = '/transcribing';
  static const reader = '/reader';

  static const preferences = '/preferences';
  static const preferencesSaved = '/preferences/saved';
  static const keyRemoved = '/preferences/key-removed';
  static const addKey = '/preferences/add-key';
  static const keyRestored = '/preferences/key-restored';
  static const editProfile = '/profile/edit';
  static const profileSaved = '/profile/saved';

  static const errorPattern = '/error/:code';
  static String error(AppErrorCode code) => '/error/${code.routeParam}';

  static const _workspaceRoutes = {
    canvas,
    saved,
    removingSaved,
    staging,
    transcribing,
    reader,
  };

  /// Computes the target screen once the splash logo reveal finishes.
  static String resolvePostSplashDestination(AppConfigState config) {
    if (config.hasWorkspaceAccess) return canvas;
    if (config.onboardingComplete && config.keyRemoved) return keyRemoved;
    if (config.profile != null) return onboardingKey;
    return onboardingProfile;
  }

  /// Guard applied by GoRouter on route transitions.
  static String? evaluateRedirect(AppConfigState config, String location) {
    if (!config.isLoaded) {
      return location == splash ? null : splash;
    }

    if (_workspaceRoutes.contains(location) && !config.hasWorkspaceAccess) {
      return resolvePostSplashDestination(config);
    }

    return null;
  }
}
