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

final demoTranscriptionServiceProvider = Provider<DemoTranscriptionService>((
  ref,
) {
  return DemoTranscriptionService();
});
