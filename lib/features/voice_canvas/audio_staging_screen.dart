import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/voice_canvas/file_picker_bridge.dart';
import 'package:transaudio/services/service_providers.dart';

/// 3b. Imported Audio Staging (`/staging`).
class AudioStagingScreen extends ConsumerWidget {
  const AudioStagingScreen({super.key});

  static const _waveformHeights = [
    12.0, 20.0, 28.0, 16.0, 32.0, 24.0, 12.0, 28.0, 36.0, 20.0,
    16.0, 32.0, 24.0, 12.0, 20.0, 28.0, 16.0, 24.0, 12.0, 20.0,
  ];

  Future<void> _replaceFile(BuildContext context, WidgetRef ref) async {
    final config = ref.read(appConfigProvider);
    if (config.isDemoMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo Mode uses the bundled sample recording. Add a Gemini key in Preferences to import your own files.',
          ),
        ),
      );
      return;
    }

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
      context.push(AppRoutes.error(AppErrorCode.e3UnsupportedFile));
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staged = ref.watch(stagedAudioProvider);
    final config = ref.watch(appConfigProvider);

    if (staged == null) {
      return EditorialScreenShell(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No audio file staged.',
                style: TransAudioTypography.bodyMd(),
              ),
              const SizedBox(height: 16),
              CobaltPrimaryButton(
                label: 'Back to Voice Canvas',
                fullWidth: false,
                onPressed: () => context.go(AppRoutes.canvas),
              ),
            ],
          ),
        ),
      );
    }

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                icon: Icons.arrow_back,
                tooltip: 'Back to voice canvas',
                onPressed: () => context.go(AppRoutes.canvas),
              ),
              Text(
                'IMPORTED FILE',
                style: TransAudioTypography.labelSm(
                  color: TransAudioColors.primary,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(width: 38),
            ],
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Ready to ',
            accent: 'transcribe',
            suffix: ' your recording.',
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: TransAudioColors.primary,
                      ),
                      child: const Icon(
                        Icons.audio_file_outlined,
                        color: TransAudioColors.onPrimary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            staged.fileName,
                            key: const Key('staged_file_name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TransAudioTypography.title(fontSize: 14),
                          ),
                          Text(
                            '${staged.formattedDuration} · ${staged.formattedSize}',
                            key: const Key('staged_file_meta'),
                            style: TransAudioTypography.mono(
                              fontSize: 12,
                              color: TransAudioColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: const Key('replace_staged_file_btn'),
                      onPressed: () => _replaceFile(context, ref),
                      child: Text(
                        'Replace',
                        style: TransAudioTypography.labelSm(
                          color: TransAudioColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TransAudioSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var i = 0; i < _waveformHeights.length; i++)
                              Container(
                                width: 4,
                                height: _waveformHeights[i],
                                decoration: BoxDecoration(
                                  color: TransAudioColors.primary.withValues(
                                    alpha: 0.35 + ((i % 3) * 0.3),
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      staged.formattedDuration,
                      style: TransAudioTypography.mono(
                        fontSize: 12,
                        color: TransAudioColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          EditorialStepPill(
            label:
                'GEMINI 3.5 TRANSCRIBE · ${config.transcriptionMode.displayName.toUpperCase()}',
            dotColor: TransAudioColors.primary,
          ),
          const Spacer(),
          Row(
            children: [
              CobaltSecondaryButton(
                key: const Key('cancel_staging_btn'),
                label: 'Cancel',
                fullWidth: false,
                foregroundColor: TransAudioColors.onSurfaceVariant,
                onPressed: () {
                  ref.read(stagedAudioProvider.notifier).clear();
                  context.go(AppRoutes.canvas);
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CobaltPrimaryButton(
                  key: const Key('transcribe_audio_btn'),
                  label: 'Transcribe Audio',
                  trailingIcon: Icons.arrow_forward,
                  onPressed: () => context.go(AppRoutes.transcribing),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
