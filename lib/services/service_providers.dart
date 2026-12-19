import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/audio/file_validator.dart';
import 'package:transaudio/services/audio/live_pcm_recorder.dart';
import 'package:transaudio/services/demo/demo_transcription_service.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/gemini/gemini_key_validator.dart';
import 'package:transaudio/services/gemini/gemini_live_client.dart';
import 'package:transaudio/services/gemini/gemini_transcribe_client.dart';

final geminiKeyValidatorProvider = Provider<GeminiKeyValidator>((ref) {
  return GeminiKeyValidator();
});

final fileValidatorProvider = Provider<FileValidator>((ref) {
  return FileValidator();
});

final geminiFilesClientProvider = Provider<GeminiFilesClient>((ref) {
  return GeminiFilesClient();
});

final geminiTranscribeClientProvider = Provider<GeminiTranscribeClient>((ref) {
  return GeminiTranscribeClient(
    filesClient: ref.watch(geminiFilesClientProvider),
  );
});

final geminiLiveClientProvider = Provider<GeminiLiveClient>((ref) {
  final client = GeminiLiveClient();
  ref.onDispose(client.dispose);
  return client;
});

final livePcmRecorderProvider = Provider<LivePcmRecorder>((ref) {
  final recorder = LivePcmRecorder();
  ref.onDispose(recorder.dispose);
  return recorder;
});

final audioPlayerProvider = Provider<AudioPlayerContract>((ref) {
  final player = JustAudioPlayerService();
  ref.onDispose(player.dispose);
  return player;
});

/// Live stream of [AudioPlaybackState] seeded immediately with `currentState`.
final audioPlaybackStateProvider = StreamProvider<AudioPlaybackState>((ref) {
  final player = ref.watch(audioPlayerProvider);
  final controller = StreamController<AudioPlaybackState>();
  controller.add(player.currentState);
  final sub = player.stateStream.listen(
    controller.add,
    onError: controller.addError,
  );
  ref.onDispose(() {
    sub.cancel();
    controller.close();
  });
  return controller.stream;
});

/// Emits `true` when the user taps the OS media playback notification.
/// Overridden in `main.dart` with `AudioService.notificationClicked`; defaults
/// to an empty stream in widget tests so platform channels are never touched.
final notificationClickStreamProvider = Provider<Stream<bool>>((ref) {
  return const Stream<bool>.empty();
});

final demoTranscriptionServiceProvider = Provider<DemoTranscriptionService>((
  ref,
) {
  return DemoTranscriptionService();
});
