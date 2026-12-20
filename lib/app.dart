import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/errors/error_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_key_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/onboarding/onboarding_profile_screen.dart';
import 'package:transaudio/features/onboarding/splash_screen.dart';
import 'package:transaudio/features/player/background_mini_player_bar.dart';
import 'package:transaudio/features/preferences/edit_profile_screens.dart';
import 'package:transaudio/features/preferences/key_lifecycle_screens.dart';
import 'package:transaudio/features/preferences/preferences_screen.dart';
import 'package:transaudio/features/reader/transcript_reader_screen.dart';
import 'package:transaudio/features/saved/removing_transcription_screen.dart';
import 'package:transaudio/features/saved/saved_transcriptions_screen.dart';
import 'package:transaudio/features/voice_canvas/audio_staging_screen.dart';
import 'package:transaudio/features/voice_canvas/transcribing_screen.dart';
import 'package:transaudio/features/voice_canvas/voice_canvas_screen.dart';
import 'package:transaudio/services/service_providers.dart';

/// Production registry wiring all TransAudio Stitch screens into GoRouter.
TransAudioScreenRegistry buildProductionScreenRegistry() {
  return TransAudioScreenRegistry(
    splash: (_) => const SplashScreen(),
    onboardingProfile: (_) => const OnboardingProfileScreen(),
    onboardingKey: (_) => const OnboardingKeyScreen(),
    onboardingPermissions: (_) => const OnboardingPermissionsScreen(),
    onboardingComplete: (_) => const OnboardingCompleteScreen(),
    canvas: (_) => const VoiceCanvasScreen(),
    saved: (_) => const SavedTranscriptionsScreen(),
    removingSaved: (_) => const RemovingTranscriptionScreen(),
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

class TransAudioApp extends ConsumerStatefulWidget {
  const TransAudioApp({super.key});

  @override
  ConsumerState<TransAudioApp> createState() => _TransAudioAppState();
}

class _TransAudioAppState extends ConsumerState<TransAudioApp> {
  StreamSubscription<bool>? _notificationClickSub;

  @override
  void initState() {
    super.initState();
    _notificationClickSub = ref
        .read(notificationClickStreamProvider)
        .listen(_handleNotificationClick);
  }

  void _handleNotificationClick(bool clicked) {
    if (!clicked || !mounted) return;
    final config = ref.read(appConfigProvider);
    final activeSession = ref.read(activeSessionProvider);
    if (!config.hasWorkspaceAccess || activeSession == null) return;
    ref.read(appRouterProvider).go(AppRoutes.reader);
  }

  @override
  void dispose() {
    _notificationClickSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'TransAudio',
      debugShowCheckedModeBanner: false,
      theme: TransAudioTheme.light(),
      routerConfig: router,
      builder: (context, child) {
        return Material(
          color: TransAudioColors.surface,
          child: Column(
            children: [
              Expanded(child: child ?? const SizedBox.shrink()),
              ListenableBuilder(
                listenable: router.routerDelegate,
                builder: (context, _) {
                  final location =
                      router.routeInformationProvider.value.uri.path;
                  if (!shouldShowMiniPlayerForRoute(location)) {
                    return const SizedBox.shrink();
                  }
                  return BackgroundMiniPlayerBar(
                    onOpenReader: () => router.go(AppRoutes.reader),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
