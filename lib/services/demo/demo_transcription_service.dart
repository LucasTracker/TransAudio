import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:transaudio/core/models/transaudio_models.dart';

/// Offline Demo Mode transcription & sample audio provider for portfolio reviewers.
class DemoTranscriptionService {
  DemoTranscriptionService({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String sampleAudioAsset = 'assets/demo/product_sync_demo.wav';
  static const String sampleTranscriptAsset =
      'assets/demo/product_sync_demo.json';

  final AssetBundle _bundle;

  StagedAudioFile buildDemoStagedFile() {
    return const StagedAudioFile(
      filePath: sampleAudioAsset,
      fileName: 'product-sync-q3.wav',
      mimeType: 'audio/wav',
      sizeBytes: 320044,
      duration: Duration(seconds: 20),
      isAssetAudio: true,
      isDemo: true,
    );
  }

  Future<TranscriptSession> loadDemoSession({
    required TranscriptionMode mode,
    Duration simulatedDelay = const Duration(milliseconds: 900),
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    final raw = await _bundle.loadString(sampleTranscriptAsset);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final rawSegments = (json['segments'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    final segments = rawSegments.map((item) {
      return TranscriptSegment(
        startTime: Duration(seconds: (item['startSeconds'] as num).toInt()),
        endTime: Duration(seconds: (item['endSeconds'] as num).toInt()),
        text: item['text'] as String,
      );
    }).toList();

    final resolvedSegments = mode == TranscriptionMode.smart
        ? [
            TranscriptSegment(
              startTime: Duration.zero,
              text: segments.map((s) => s.text).join('\n\n'),
            ),
          ]
        : segments;

    return TranscriptSession(
      id: 'demo-${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Product Sync: Latency & Upload Flow',
      createdAt: DateTime.now(),
      duration: Duration(
        seconds: (json['durationSeconds'] as num?)?.toInt() ?? 20,
      ),
      mode: mode,
      segments: resolvedSegments,
      audioFilePath: sampleAudioAsset,
      isAssetAudio: true,
      isDemo: true,
    );
  }

  /// Emits realistic simulated live interim captions for Demo Mode live capture.
  Stream<String> simulateLiveCaptions({
    Duration interval = const Duration(milliseconds: 850),
  }) async* {
    const snippets = [
      'Good morning everyone...',
      "Good morning everyone. Let's lock in the final upload pipeline.",
      'Live microphone chunks stream smoothly at 16 kHz...',
      'Every spoken paragraph anchors to its exact MM:SS timestamp.',
      'Tap Stop anytime to review and scrub playback in the Reader.',
    ];
    for (final text in snippets) {
      yield text;
      await Future<void>.delayed(interval);
    }
  }
}
