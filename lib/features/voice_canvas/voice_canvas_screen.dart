import 'dart:async';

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
import 'package:transaudio/services/gemini/gemini_live_client.dart';
import 'package:transaudio/services/service_providers.dart';

/// Editorial Voice Canvas (`/canvas`) — live capture + imported audio entry.
class VoiceCanvasScreen extends ConsumerStatefulWidget {
  const VoiceCanvasScreen({super.key});

  @override
  ConsumerState<VoiceCanvasScreen> createState() => _VoiceCanvasScreenState();
}

class _VoiceCanvasScreenState extends ConsumerState<VoiceCanvasScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  Timer? _elapsedTimer;
  StreamSubscription<LiveTranscriptEvent>? _liveSub;
  StreamSubscription<String>? _demoLiveSub;

  bool _isRecording = false;
  bool _isStopping = false;
  Duration _elapsed = Duration.zero;
  String _interimCaption = '';
  Duration? _currentUtteranceStart;
  final List<TranscriptSegment> _liveSegments = [];

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _liveSub?.cancel();
    _demoLiveSub?.cancel();
    _waveController.dispose();
    super.dispose();
  }

  Future<void> _toggleLiveCapture() async {
    if (_isStopping) return;
    if (_isRecording) {
      await _stopLiveCapture();
    } else {
      await _startLiveCapture();
    }
  }

  Future<void> _startLiveCapture() async {
    final player = ref.read(audioPlayerProvider);
    if (player.currentState.isPlaying) {
      await player.pause();
    }

    final config = ref.read(appConfigProvider);
    if (config.isDemoMode) {
      _startDemoLiveCapture();
      return;
    }

    final permBridge = ref.read(permissionBridgeProvider);
    final hasMic =
        await permBridge.hasMicrophone() || await permBridge.requestMicrophone();
    if (!mounted) return;
    if (!hasMic) {
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            const AppError(
              code: AppErrorCode.e2MicDenied,
              diagnostic: 'PERMISSION_DENIED · RECORD_AUDIO',
              detail:
                  'Microphone access is required for live recording. Enable it in Settings to continue.',
            ),
          );
      context.push(AppRoutes.error(AppErrorCode.e2MicDenied));
      return;
    }

    final apiKey = config.apiKey;
    if (apiKey == null || apiKey.isEmpty) {
      context.go(AppRoutes.keyRemoved);
      return;
    }

    setState(() {
      _isRecording = true;
      _elapsed = Duration.zero;
      _interimCaption = 'Connecting to Gemini 3.5 Transcribe Live...';
      _currentUtteranceStart = null;
      _liveSegments.clear();
    });

    final liveClient = ref.read(geminiLiveClientProvider);
    final recorder = ref.read(livePcmRecorderProvider);

    try {
      await liveClient.connect(apiKey: apiKey, mode: config.transcriptionMode);
      _liveSub = liveClient.events.listen(_handleLiveEvent);

      await recorder.start(onPcmChunk: liveClient.sendPcmChunk);

      if (mounted) {
        setState(() => _interimCaption = '');
      }
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _elapsed += const Duration(seconds: 1));
        }
      });
    } catch (_) {
      final captured = await recorder.stopAndFinalizeWav();
      await _cleanupLiveSession();
      if (!mounted) return;
      if (captured != null) {
        ref
            .read(stagedAudioProvider.notifier)
            .stage(
              StagedAudioFile(
                filePath: captured.wavFile.path,
                fileName: 'live-recording.wav',
                mimeType: 'audio/wav',
                sizeBytes: captured.sizeBytes,
                duration: captured.duration,
                fromLiveCapture: true,
              ),
            );
      }
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            const AppError(
              code: AppErrorCode.e4Interrupted,
              fileName: 'live-recording.wav',
              savedProgressPercent: 100,
              diagnostic: 'WS_CONNECT_FAILED',
              detail:
                  'Could not connect to Gemini Live Transcribe. Tap retry to transcribe your recording.',
            ),
          );
      context.go(AppRoutes.error(AppErrorCode.e4Interrupted));
    }
  }

  void _startDemoLiveCapture() {
    setState(() {
      _isRecording = true;
      _elapsed = Duration.zero;
      _interimCaption = 'Listening in Demo Mode...';
      _liveSegments.clear();
    });

    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed += const Duration(seconds: 1));
      }
    });

    final demoService = ref.read(demoTranscriptionServiceProvider);
    _demoLiveSub = demoService.simulateLiveCaptions().listen((caption) {
      if (!mounted) return;
      setState(() => _interimCaption = caption);
    });
  }

  void _handleLiveEvent(LiveTranscriptEvent event) {
    if (!mounted) return;
    switch (event) {
      case LiveInterimEvent(:final text):
        setState(() {
          _currentUtteranceStart ??= _elapsed;
          _interimCaption = text;
        });
      case LiveFinalEvent(:final text, :final replacesBuffer):
        setState(() {
          if (replacesBuffer) {
            _liveSegments
              ..clear()
              ..add(TranscriptSegment(startTime: Duration.zero, text: text));
          } else {
            _liveSegments.add(
              TranscriptSegment(
                startTime: _currentUtteranceStart ?? _elapsed,
                text: text,
              ),
            );
          }
          _interimCaption = '';
          _currentUtteranceStart = null;
        });
      case LiveErrorEvent(:final error):
        _handleLiveInterruption(error);
      case LiveClosedEvent():
        break;
    }
  }

  Future<void> _handleLiveInterruption(AppError error) async {
    if (_isStopping) return;
    _isStopping = true;
    final recorder = ref.read(livePcmRecorderProvider);
    final captured = await recorder.stopAndFinalizeWav();
    await _cleanupLiveSession();

    if (!mounted) return;
    if (captured != null) {
      ref
          .read(stagedAudioProvider.notifier)
          .stage(
            StagedAudioFile(
              filePath: captured.wavFile.path,
              fileName: 'live-recording.wav',
              mimeType: 'audio/wav',
              sizeBytes: captured.sizeBytes,
              duration: captured.duration,
              fromLiveCapture: true,
            ),
          );
    }

    ref
        .read(lastErrorProvider.notifier)
        .setError(
          AppError(
            code: error.code,
            diagnostic: error.diagnostic,
            detail: error.detail,
            fileName: captured != null ? 'live-recording.wav' : error.fileName,
            savedProgressPercent: captured != null ? 100 : null,
          ),
        );
    _isStopping = false;
    context.go(AppRoutes.error(error.code));
  }

  Future<void> _stopLiveCapture() async {
    _isStopping = true;
    final config = ref.read(appConfigProvider);

    if (config.isDemoMode) {
      await _cleanupLiveSession();
      final demoSession = await ref
          .read(demoTranscriptionServiceProvider)
          .loadDemoSession(
            mode: config.transcriptionMode,
            simulatedDelay: Duration.zero,
          );
      if (!mounted) return;
      final voiceDemo = demoSession.copyWith(
        sourceKind: TranscriptSourceKind.voice,
      );
      await ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(voiceDemo);
      if (!mounted) return;
      ref.read(activeSessionProvider.notifier).setSession(voiceDemo);
      _isStopping = false;
      context.go(AppRoutes.reader);
      return;
    }

    final liveClient = ref.read(geminiLiveClientProvider);
    final recorder = ref.read(livePcmRecorderProvider);
    final captured = await recorder.stopAndFinalizeWav();
    await liveClient.endAudioStream();

    // Commit trailing interim text if finalization did not emit a last segment.
    if (_interimCaption.trim().isNotEmpty) {
      _liveSegments.add(
        TranscriptSegment(
          startTime: _currentUtteranceStart ?? _elapsed,
          text: _interimCaption.trim(),
        ),
      );
    }

    final segments = List<TranscriptSegment>.from(_liveSegments);
    final totalDuration = captured?.duration ?? _elapsed;
    await _cleanupLiveSession();

    if (!mounted) return;
    _isStopping = false;

    if (segments.isEmpty) {
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            const AppError(
              code: AppErrorCode.e5NoSpeech,
              diagnostic: 'EMPTY_LIVE_TRANSCRIPT',
              detail:
                  'No speech was detected during your live capture. Try speaking closer to the microphone.',
            ),
          );
      context.go(AppRoutes.error(AppErrorCode.e5NoSpeech));
      return;
    }

    final now = DateTime.now();
    final session = TranscriptSession(
      id: 'live-${now.millisecondsSinceEpoch}',
      title: 'Live Capture · ${_formatShortDate(now)}',
      createdAt: now,
      duration: totalDuration,
      mode: config.transcriptionMode,
      sourceKind: TranscriptSourceKind.voice,
      segments: segments,
      audioFilePath: captured?.wavFile.path,
    );
    await ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(session);
    if (!mounted) return;
    ref.read(activeSessionProvider.notifier).setSession(session);
    context.go(AppRoutes.reader);
  }

  Future<void> _cleanupLiveSession() async {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    await _liveSub?.cancel();
    _liveSub = null;
    await _demoLiveSub?.cancel();
    _demoLiveSub = null;
    if (mounted) {
      setState(() {
        _isRecording = false;
        _interimCaption = '';
        _currentUtteranceStart = null;
      });
    }
  }

  Future<void> _importAudioFile() async {
    if (_isRecording) return;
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
    if (picked == null || !mounted) return;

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

  String _formatShortDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'TransAudio',
                      style: TransAudioTypography.labelLg(
                        color: TransAudioColors.primary,
                      ),
                    ),
                    if (config.isDemoMode) ...[
                      const SizedBox(width: 8),
                      const Flexible(
                        child: EditorialStepPill(
                          key: Key('demo_mode_badge'),
                          label: 'DEMO',
                          dotColor: TransAudioColors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EditorialCircleIconButton(
                    key: const Key('open_saved_btn'),
                    icon: Icons.bookmarks_outlined,
                    tooltip: 'Saved transcriptions',
                    onPressed: _isRecording
                        ? null
                        : () => context.go(AppRoutes.saved),
                  ),
                  const SizedBox(width: 8),
                  EditorialCircleIconButton(
                    key: const Key('open_settings_btn'),
                    icon: Icons.settings_outlined,
                    tooltip: 'Open settings',
                    onPressed: _isRecording
                        ? null
                        : () => context.push(AppRoutes.preferences),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: TransAudioSpacing.md),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EditorialHeading(
                    prefix: 'Speak now, or ',
                    accent: 'import',
                    suffix: ' a recording.',
                  ),
                  const SizedBox(height: TransAudioSpacing.md),
                  AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, _) {
                      final phase = _waveController.value * 6.28318530718;
                      return CobaltAcousticRibbon(
                        phase: _isRecording ? phase * 2.5 : phase * 0.4,
                        amplitude: _isRecording ? 1.25 : 0.72,
                      );
                    },
                  ),
                  if (_isRecording && _interimCaption.isNotEmpty) ...[
                    const SizedBox(height: TransAudioSpacing.md),
                    HairlineCard(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _interimCaption,
                        key: const Key('live_interim_caption'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TransAudioTypography.bodyMd(
                          color: TransAudioColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          if (_isRecording) ...[
            Center(
              child: EditorialStepPill(
                key: const Key('live_listening_pill'),
                label: 'Listening live...  ${_elapsed.toMmSs()}',
                dotColor: TransAudioColors.primary,
              ),
            ),
            const SizedBox(height: TransAudioSpacing.md),
          ],
          HairlineCard(
            padding: const EdgeInsets.all(14),
            backgroundColor: TransAudioColors.surfaceContainerLowest,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: const Key('capture_live_btn'),
                    onTap: _toggleLiveCapture,
                    borderRadius: BorderRadius.circular(TransAudioRadius.md),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: TransAudioMotion.stateChange,
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isRecording
                                  ? TransAudioColors.error
                                  : TransAudioColors.primary,
                            ),
                            child: Icon(
                              _isRecording ? Icons.stop_rounded : Icons.mic,
                              color: TransAudioColors.onPrimary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isRecording ? 'Stop capture' : 'Capture live',
                                  style: TransAudioTypography.title(
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  config.transcriptionMode ==
                                          TranscriptionMode.verbatim
                                      ? 'Instant timestamps'
                                      : 'Smart Clean prose',
                                  style: TransAudioTypography.labelSm(
                                    color: TransAudioColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('import_file_btn'),
                  onPressed: _isRecording ? null : _importAudioFile,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: TransAudioColors.surfaceContainerLow,
                    foregroundColor: TransAudioColors.primary,
                    side: const BorderSide(
                      color: TransAudioColors.outlineVariant,
                    ),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                  label: Text(
                    'Import file',
                    style: TransAudioTypography.labelSm(
                      color: TransAudioColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
