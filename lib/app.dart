import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/errors/error_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_key_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_profile_screen.dart';
import 'package:transaudio/features/onboarding/splash_screen.dart';
import 'package:transaudio/features/preferences/edit_profile_screens.dart';
import 'package:transaudio/features/preferences/key_lifecycle_screens.dart';
import 'package:transaudio/features/preferences/preferences_screen.dart';
import 'package:transaudio/features/reader/transcript_reader_screen.dart';
import 'package:transaudio/features/saved/saved_transcriptions_screen.dart';
import 'package:transaudio/features/voice_canvas/audio_staging_screen.dart';
import 'package:transaudio/features/voice_canvas/transcribing_screen.dart';
import 'package:transaudio/features/voice_canvas/voice_canvas_screen.dart';

/// Production registry wiring all 25 TransAudio Stitch screens into GoRouter.
TransAudioScreenRegistry buildProductionScreenRegistry() {
  return TransAudioScreenRegistry(
    splash: (_) => const SplashScreen(),
    onboardingProfile: (_) => const OnboardingProfileScreen(),
    onboardingKey: (_) => const OnboardingKeyScreen(),
    onboardingPermissions: (_) => const OnboardingPermissionsScreen(),
    onboardingComplete: (_) => const OnboardingCompleteScreen(),
    canvas: (_) => const VoiceCanvasScreen(),
    saved: (_) => const SavedTranscriptionsScreen(),
    staging: (_) => const AudioStagingScreen(),
    transcribing: (_) => const TranscribingScreen(),
    reader: (_) => const TranscriptReaderScreen(),
    preferences: (_) => const PreferencesScreen(),
    preferencesSaved: (_) => const PreferencesSavedScreen(),
    keyRemoved: (_) => const ApiKeyRemovedScreen(),
    addKey: (_) => const AddNewKeyScreen(),
    keyRestored: (_) => const ApiKeyRestoredScreen(),
    editProfile: (_) => const EditProfileScreen(),
    profileSaved: (_) => const ProfileSavedScreen(),
    error: (_, code) => TransAudioErrorScreen(code: code),
  );
}

class TransAudioApp extends ConsumerWidget {
  const TransAudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'TransAudio',
      debugShowCheckedModeBanner: false,
      theme: TransAudioTheme.light(),
      routerConfig: router,
    );
  }
}
