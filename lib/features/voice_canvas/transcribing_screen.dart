import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/service_providers.dart';

/// Transcribing transition screen (`/transcribing`) running unary Gemini 3.5
/// Transcribe or Demo Mode sample transcription for the currently staged file.
class TranscribingScreen extends ConsumerStatefulWidget {
  const TranscribingScreen({
    super.key,
    this.demoDelay = const Duration(milliseconds: 900),
  });

  final Duration demoDelay;

  @override
  ConsumerState<TranscribingScreen> createState() => _TranscribingScreenState();
}

class _TranscribingScreenState extends ConsumerState<TranscribingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  String _statusLabel = 'Uploading audio to Gemini...';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTranscription());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _runTranscription() async {
    final staged = ref.read(stagedAudioProvider);
    final config = ref.read(appConfigProvider);

    if (staged == null) {
      if (mounted) context.go(AppRoutes.canvas);
      return;
    }

    if (staged.isDemo || config.isDemoMode) {
      setState(() => _statusLabel = 'Preparing Demo Mode transcript...');
      final session = await ref
          .read(demoTranscriptionServiceProvider)
          .loadDemoSession(
            mode: config.transcriptionMode,
            simulatedDelay: widget.demoDelay,
          );
      if (!mounted) return;
      await ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(session);
      if (!mounted) return;
      ref.read(activeSessionProvider.notifier).setSession(session);
      context.go(AppRoutes.reader);
      return;
    }

    final apiKey = config.apiKey;
    if (apiKey == null || apiKey.isEmpty) {
      if (mounted) context.go(AppRoutes.keyRemoved);
      return;
    }

    try {
      setState(
        () => _statusLabel = 'Transcribing with gemini-3.5-transcribe...',
      );
      final result = await ref
          .read(geminiTranscribeClientProvider)
          .transcribeLocalFile(
            apiKey: apiKey,
            file: File(staged.filePath),
            mimeType: staged.mimeType,
            displayName: staged.fileName,
            mode: config.transcriptionMode,
          );

      if (!mounted) return;
      final now = DateTime.now();
      final computedDuration =
          staged.duration ??
          (result.segments.isNotEmpty
              ? (result.segments.last.endTime ?? result.segments.last.startTime)
              : Duration.zero);

      final persistentAudioPath = await _persistLocalAudioCopy(
        staged.filePath,
        staged.fileName,
      );

      final session = TranscriptSession(
        id: 'file-${now.millisecondsSinceEpoch}',
        title: staged.defaultTitle,
        createdAt: now,
        duration: computedDuration,
        mode: config.transcriptionMode,
        sourceKind: staged.fromLiveCapture
            ? TranscriptSourceKind.voice
            : TranscriptSourceKind.song,
        segments: result.segments,
        audioFilePath: persistentAudioPath,
      );
      await ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(session);
      if (!mounted) return;
      ref.read(activeSessionProvider.notifier).setSession(session);
      context.go(AppRoutes.reader);
    } on GeminiApiException catch (e) {
      if (!mounted) return;
      // Preserve stagedAudioProvider on E4 for lossless retry.
      ref.read(lastErrorProvider.notifier).setError(e.error);
      context.go(AppRoutes.error(e.error.code));
    } catch (e) {
      if (!mounted) return;
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            AppError(
              code: AppErrorCode.e4Interrupted,
              fileName: staged.fileName,
              savedProgressPercent: 72,
              diagnostic: 'UNEXPECTED_ERROR · ${e.runtimeType}',
              detail:
                  'Transcription was interrupted. Your recording is still staged and ready to retry.',
            ),
          );
      context.go(AppRoutes.error(AppErrorCode.e4Interrupted));
    }
  }

  Future<String> _persistLocalAudioCopy(
    String sourcePath,
    String fileName,
  ) async {
    try {
      final src = File(sourcePath);
      if (!src.existsSync()) return sourcePath;
      final docsDir = await getApplicationDocumentsDirectory().timeout(
        const Duration(milliseconds: 500),
      );
      final recordingsDir = Directory(p.join(docsDir.path, 'recordings'));
      if (!recordingsDir.existsSync()) {
        recordingsDir.createSync(recursive: true);
      }
      final ext = p.extension(fileName).isNotEmpty
          ? p.extension(fileName)
          : p.extension(sourcePath);
      final destPath = p.join(
        recordingsDir.path,
        'rec_${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      src.copySync(destPath);
      return destPath;
    } catch (_) {
      return sourcePath;
    }
  }

  @override
  Widget build(BuildContext context) {
    final staged = ref.watch(stagedAudioProvider);
    final config = ref.watch(appConfigProvider);

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 0.94 + (_pulseController.value * 0.08);
                return Transform.scale(scale: scale, child: child);
              },
              child: const BrandLogoMark(size: 76),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Decoding your ',
            accent: 'audio',
            suffix: '...',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            _statusLabel,
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          if (staged != null)
            HairlineCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      staged.fileName,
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
                    config.transcriptionMode.displayName,
                    style: TransAudioTypography.mono(
                      fontSize: 11,
                      color: TransAudioColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          const Spacer(),
          const LinearProgressIndicator(
            color: TransAudioColors.primary,
            backgroundColor: TransAudioColors.surfaceContainerLow,
            minHeight: 3,
          ),
          const SizedBox(height: TransAudioSpacing.md),
        ],
      ),
    );
  }
}
