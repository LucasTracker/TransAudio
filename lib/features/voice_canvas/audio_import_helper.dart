import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/features/voice_canvas/file_picker_bridge.dart';
import 'package:transaudio/services/service_providers.dart';

/// Launches audio file import (or Demo Mode sample staging), validates the
/// selected file against the active transcription mode, and navigates to
/// Audio Staging (`/staging`) or the E3 unsupported-file error screen.
Future<void> importAudioFileToStaging(
  BuildContext context,
  WidgetRef ref,
) async {
  final config = ref.read(appConfigProvider);

  if (config.isDemoMode) {
    final demoFile = ref
        .read(demoTranscriptionServiceProvider)
        .buildDemoStagedFile();
    ref.read(stagedAudioProvider.notifier).stage(demoFile);
    context.go(AppRoutes.staging);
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
  context.go(AppRoutes.staging);
}
