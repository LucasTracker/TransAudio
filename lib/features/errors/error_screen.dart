import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/voice_canvas/file_picker_bridge.dart';
import 'package:transaudio/services/service_providers.dart';

/// Unified Editorial Error Recovery screen covering Stitch states E1 through E8.
class TransAudioErrorScreen extends ConsumerWidget {
  const TransAudioErrorScreen({super.key, required this.code});

  final AppErrorCode code;

  Future<void> _pickAnotherFile(BuildContext context, WidgetRef ref) async {
    final config = ref.read(appConfigProvider);
    final picked = await ref.read(filePickerBridgeProvider).pickAudioFile();
    if (picked == null || !context.mounted) return;

    final validation = ref
        .read(fileValidatorProvider)
        .validate(
          fileName: picked.name,
          mimeType: picked.mimeType,
          duration: picked.duration,
          mode: config.transcriptionMode,
        );
    if (!validation.isValid) {
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            validation.error ??
                AppError(
                  code: AppErrorCode.e3UnsupportedFile,
                  fileName: picked.name,
                ),
          );
      return;
    }
    ref
        .read(stagedAudioProvider.notifier)
        .stage(
          StagedAudioFile(
            filePath: picked.path,
            fileName: picked.name,
            mimeType: validation.mimeType!,
            sizeBytes: picked.sizeBytes,
            duration: picked.duration,
          ),
        );
    context.go(AppRoutes.staging);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(lastErrorProvider);
    final error = (stored != null && stored.code == code)
        ? stored
        : AppError(code: code);
    final staged = ref.watch(stagedAudioProvider);

    final spec = _buildSpec(context, ref, error, staged);

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                key: const Key('error_back_btn'),
                icon: Icons.arrow_back,
                tooltip: 'Back',
                onPressed: spec.onBack,
              ),
              EditorialStepPill(label: code.routeParam.toUpperCase()),
              const SizedBox(width: 38),
            ],
          ),
          const Spacer(),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TransAudioColors.surfaceContainerLow,
                border: Border.all(
                  color: TransAudioColors.primary,
                  width: 2,
                ),
              ),
              child: Icon(
                spec.icon,
                size: 40,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          EditorialHeading(
            prefix: spec.titlePrefix,
            accent: spec.titleAccent,
            suffix: spec.titleSuffix,
            fontSize: 34,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            spec.body,
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          if (spec.infoCard != null) ...[
            const SizedBox(height: TransAudioSpacing.lg),
            spec.infoCard!,
          ],
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('error_primary_cta'),
            label: spec.primaryLabel,
            onPressed: spec.onPrimary,
          ),
          if (spec.secondaryLabel != null && spec.onSecondary != null) ...[
            const SizedBox(height: 12),
            CobaltSecondaryButton(
              key: const Key('error_secondary_cta'),
              label: spec.secondaryLabel!,
              onPressed: spec.onSecondary,
            ),
          ],
        ],
      ),
    );
  }

  _ErrorViewSpec _buildSpec(
    BuildContext context,
    WidgetRef ref,
    AppError error,
    StagedAudioFile? staged,
  ) {
    Widget diagnosticCard(String label, String value) {
      return HairlineCard(
        padding: const EdgeInsets.all(16),
        backgroundColor: TransAudioColors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TransAudioTypography.mono(
                fontSize: 11,
                color: TransAudioColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              key: const Key('error_diagnostic_value'),
              style: TransAudioTypography.mono(
                fontSize: 12,
                color: TransAudioColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    switch (code) {
      case AppErrorCode.e1InvalidKey:
        return _ErrorViewSpec(
          icon: Icons.key_off_outlined,
          titlePrefix: 'Gemini API Key ',
          titleAccent: 'rejected',
          titleSuffix: '.',
          body:
              error.detail ??
              'This key appears invalid, revoked, or out of quota. Update it to continue transcribing.',
          infoCard: diagnosticCard(
            'DIAGNOSTIC',
            error.diagnostic ?? 'HTTP 401 · API_KEY_INVALID',
          ),
          primaryLabel: 'Update API Key',
          onPrimary: () => context.go(AppRoutes.addKey),
          secondaryLabel: 'Back to Setup',
          onSecondary: () => context.go(AppRoutes.onboardingKey),
          onBack: () => context.go(AppRoutes.preferences),
        );

      case AppErrorCode.e2MicDenied:
        return _ErrorViewSpec(
          icon: Icons.mic_off_outlined,
          titlePrefix: 'Microphone access ',
          titleAccent: 'denied',
          titleSuffix: '.',
          body:
              error.detail ??
              'TransAudio needs microphone access for live speech capture. Enable it in your device settings.',
          infoCard: diagnosticCard(
            'PERMISSION',
            error.diagnostic ?? 'PERMISSION_DENIED · RECORD_AUDIO',
          ),
          primaryLabel: 'Open Device Settings',
          onPrimary: () => ref.read(permissionBridgeProvider).openSettings(),
          secondaryLabel: 'Back to Voice Canvas',
          onSecondary: () => context.go(AppRoutes.canvas),
          onBack: () => context.go(AppRoutes.canvas),
        );

      case AppErrorCode.e3UnsupportedFile:
        return _ErrorViewSpec(
          icon: Icons.audio_file_outlined,
          titlePrefix: 'Unsupported ',
          titleAccent: 'audio',
          titleSuffix: ' file.',
          body:
              error.detail ??
              'Select a WAV, MP3, M4A, AAC, OGG, FLAC, or AIFF file within Gemini 3.5 Transcribe duration limits.',
          infoCard: diagnosticCard(
            error.fileName ?? 'FILE VALIDATION',
            error.diagnostic ?? 'UNSUPPORTED_FORMAT',
          ),
          primaryLabel: 'Choose Another File',
          onPrimary: () => _pickAnotherFile(context, ref),
          secondaryLabel: 'Back to Voice Canvas',
          onSecondary: () => context.go(AppRoutes.canvas),
          onBack: () => context.go(AppRoutes.canvas),
        );

      case AppErrorCode.e4Interrupted:
        final savedName = staged?.fileName ?? error.fileName ?? 'recording.wav';
        final pct = error.savedProgressPercent ?? 100;
        return _ErrorViewSpec(
          icon: Icons.cloud_off_outlined,
          titlePrefix: 'Transcription ',
          titleAccent: 'interrupted',
          titleSuffix: '.',
          body:
              error.detail ??
              'The connection to Gemini dropped. Your recording is still staged and ready to retry.',
          infoCard: HairlineCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        savedName,
                        key: const Key('e4_preserved_filename'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TransAudioTypography.mono(
                          fontSize: 12,
                          color: TransAudioColors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$pct% saved',
                      style: TransAudioTypography.mono(
                        fontSize: 12,
                        color: TransAudioColors.primary,
                      ),
                    ),
                  ],
                ),
                if (error.diagnostic != null &&
                    error.diagnostic!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    error.diagnostic!,
                    key: const Key('error_diagnostic_value'),
                    style: TransAudioTypography.mono(
                      fontSize: 11,
                      color: TransAudioColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          primaryLabel: 'Retry Transcription',
          onPrimary: () {
            if (staged != null) {
              context.go(AppRoutes.transcribing);
            } else {
              context.go(AppRoutes.canvas);
            }
          },
          secondaryLabel: 'Check API & Engine Settings',
          onSecondary: () => context.go(AppRoutes.preferences),
          onBack: () => context.go(
            staged != null ? AppRoutes.staging : AppRoutes.canvas,
          ),
        );

      case AppErrorCode.e5NoSpeech:
        return _ErrorViewSpec(
          icon: Icons.graphic_eq_outlined,
          titlePrefix: 'No ',
          titleAccent: 'speech',
          titleSuffix: ' detected.',
          body:
              error.detail ??
              'Gemini completed analysis but found no discernible speech. Try recording closer to the mic or choosing another audio clip.',
          primaryLabel: 'Try Again',
          onPrimary: () => context.go(AppRoutes.canvas),
          onBack: () => context.go(AppRoutes.canvas),
        );

      case AppErrorCode.e6ProfileUpdateFailed:
        return _ErrorViewSpec(
          icon: Icons.person_off_outlined,
          titlePrefix: 'Profile update ',
          titleAccent: 'failed',
          titleSuffix: '.',
          body:
              error.detail ??
              'Could not save your profile changes. Your previous details remain intact.',
          infoCard: diagnosticCard(
            'DIAGNOSTIC',
            error.diagnostic ?? 'PROFILE_VALIDATION_FAILED',
          ),
          primaryLabel: 'Retry Edit Profile',
          onPrimary: () => context.go(AppRoutes.editProfile),
          secondaryLabel: 'Back to Preferences',
          onSecondary: () => context.go(AppRoutes.preferences),
          onBack: () => context.go(AppRoutes.editProfile),
        );

      case AppErrorCode.e7OnboardingProfileError:
        return _ErrorViewSpec(
          icon: Icons.badge_outlined,
          titlePrefix: 'Profile setup ',
          titleAccent: 'incomplete',
          titleSuffix: '.',
          body:
              error.detail ??
              'Please enter your display name so we can personalize your local workspace.',
          primaryLabel: 'Back to Profile Setup',
          onPrimary: () => context.go(AppRoutes.onboardingProfile),
          onBack: () => context.go(AppRoutes.onboardingProfile),
        );

      case AppErrorCode.e8OnboardingKeyError:
        return _ErrorViewSpec(
          icon: Icons.vpn_key_off_outlined,
          titlePrefix: 'Gemini key ',
          titleAccent: 'not verified',
          titleSuffix: '.',
          body:
              error.detail ??
              'Double-check your key from Google AI Studio, or explore TransAudio in Demo Mode without a key.',
          infoCard: diagnosticCard(
            'DIAGNOSTIC',
            error.diagnostic ?? 'HTTP 401 · API_KEY_INVALID',
          ),
          primaryLabel: 'Try Another Key',
          onPrimary: () => context.go(AppRoutes.onboardingKey),
          secondaryLabel: 'Try Demo without a key',
          onSecondary: () async {
            await ref
                .read(appConfigProvider.notifier)
                .enableDemoMode(markOnboardingComplete: true);
            if (context.mounted) context.go(AppRoutes.canvas);
          },
          onBack: () => context.go(AppRoutes.onboardingKey),
        );
    }
  }
}

class _ErrorViewSpec {
  const _ErrorViewSpec({
    required this.icon,
    required this.titlePrefix,
    required this.titleAccent,
    required this.titleSuffix,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onBack,
    this.infoCard,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String titlePrefix;
  final String titleAccent;
  final String titleSuffix;
  final String body;
  final Widget? infoCard;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final VoidCallback onBack;
}
