import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/transaudio_background_handler.dart';

class _FakeBackgroundEngine implements BackgroundAudioEngine {
  final _posController = StreamController<Duration>.broadcast();
  final _durController = StreamController<Duration?>.broadcast();
  final _eventController = StreamController<PlaybackEngineEvent>.broadcast();

  Duration _pos = Duration.zero;
  Duration? _dur;
  bool isPlaying = false;
  int pauseCalls = 0;
  int stopCalls = 0;
  final List<Duration> seeks = [];

  @override
  Stream<Duration> get positionStream => _posController.stream;

  @override
  Stream<Duration?> get durationStream => _durController.stream;

  @override
  Stream<PlaybackEngineEvent> get playbackEventStream =>
      _eventController.stream;

  @override
  Duration get position => _pos;

  @override
  Duration? get duration => _dur;

  @override
  Future<Duration?> setAsset(String assetPath) async {
    _dur = const Duration(minutes: 3, seconds: 42);
    _pos = Duration.zero;
    return _dur;
  }

  @override
  Future<Duration?> setFilePath(String path) async {
    _dur = const Duration(minutes: 3, seconds: 42);
    _pos = Duration.zero;
    return _dur;
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    _eventController.add(
      PlaybackEngineEvent(
        isPlaying: true,
        processingState: AudioProcessingState.ready,
        position: _pos,
      ),
    );
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    isPlaying = false;
    _eventController.add(
      PlaybackEngineEvent(
        isPlaying: false,
        processingState: AudioProcessingState.ready,
        position: _pos,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    _pos = position;
    seeks.add(position);
    _posController.add(position);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    isPlaying = false;
    _pos = Duration.zero;
  }

  void emitPosition(Duration pos) {
    _pos = pos;
    _posController.add(pos);
  }

  void emitCompleted() {
    _eventController.add(
      PlaybackEngineEvent(
        isPlaying: false,
        processingState: AudioProcessingState.completed,
        position: _dur ?? Duration.zero,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    await _posController.close();
    await _durController.close();
    await _eventController.close();
  }
}

class _FakeAudioSessionBridge implements AudioSessionBridge {
  final _noisy = StreamController<void>.broadcast();
  final _interrupt = StreamController<bool>.broadcast();
  bool configured = false;
  bool active = false;

  @override
  Future<void> configureMusicSession() async {
    configured = true;
  }

  @override
  Future<bool> setActive(bool active) async {
    this.active = active;
    return true;
  }

  @override
  Stream<void> get becomingNoisyStream => _noisy.stream;

  @override
  Stream<bool> get pauseInterruptionStream => _interrupt.stream;

  void triggerBecomingNoisy() => _noisy.add(null);
  void triggerPauseInterruption() => _interrupt.add(true);

  @override
  Future<void> dispose() async {
    await _noisy.close();
    await _interrupt.close();
  }
}

void main() {
  group('TransAudioHandler', () {
    final song = TranscriptSession(
      id: 'song-4b',
      title: 'Midnight Echoes (Acoustic)',
      createdAt: DateTime(2026, 12, 19),
      duration: const Duration(minutes: 3, seconds: 42),
      mode: TranscriptionMode.verbatim,
      sourceKind: TranscriptSourceKind.song,
      audioFilePath: '/tmp/midnight-echoes.mp3',
      segments: const [
        TranscriptSegment(
          startTime: Duration.zero,
          text: 'Soft acoustic strings open in the quiet room.',
        ),
        TranscriptSegment(
          startTime: Duration(seconds: 45),
          text: 'Paper lanterns sway above the street.',
        ),
        TranscriptSegment(
          startTime: Duration(minutes: 1, seconds: 14),
          text: 'And the cobalt light spills across the floor.',
        ),
      ],
    );

    test('publishes MediaItem only on segment or title transitions and handles controls', () async {
      final engine = _FakeBackgroundEngine();
      final sessionBridge = _FakeAudioSessionBridge();
      final handler = TransAudioHandler(
        engine: engine,
        sessionBridge: sessionBridge,
      );
      addTearDown(handler.disposeHandler);

      final emittedItems = <MediaItem?>[];
      final sub = handler.mediaItem.listen(emittedItems.add);
      addTearDown(sub.cancel);

      await handler.loadSession(song, ownerName: 'Maya Lin');
      expect(sessionBridge.configured, isTrue);

      // Initial mediaItem emitted for segment 0
      expect(handler.mediaItem.value?.title, 'Midnight Echoes (Acoustic)');
      expect(
        handler.mediaItem.value?.artist,
        '[00:00] Soft acoustic strings open in the quiet room.',
      );
      expect(handler.mediaItem.value?.album, 'Saved Song · Maya Lin');
      await Future<void>.delayed(Duration.zero);
      final initialCount = emittedItems.length;

      // Play and emit several ticks inside segment 0 -> should NOT republish MediaItem
      await handler.play();
      expect(sessionBridge.active, isTrue);
      expect(
        handler.playbackState.value.controls,
        containsAll([
          TransAudioHandler.rewindControl,
          MediaControl.pause,
          TransAudioHandler.forwardControl,
          TransAudioHandler.closeControl,
        ]),
      );

      engine.emitPosition(const Duration(seconds: 5));
      engine.emitPosition(const Duration(seconds: 12));
      engine.emitPosition(const Duration(seconds: 28));
      await Future<void>.delayed(Duration.zero);
      expect(emittedItems.length, initialCount);

      // Cross into segment 1 (00:45) -> MediaItem updates once!
      engine.emitPosition(const Duration(seconds: 46));
      await Future<void>.delayed(Duration.zero);
      expect(emittedItems.length, initialCount + 1);
      expect(
        handler.mediaItem.value?.artist,
        '[00:45] Paper lanterns sway above the street.',
      );

      // Fast forward (+10s) and Rewind (-10s)
      await handler.seek(const Duration(minutes: 1, seconds: 14));
      expect(
        handler.mediaItem.value?.artist,
        '[01:14] And the cobalt light spills across the floor.',
      );
      await handler.fastForward();
      expect(
        handler.currentAppState.position,
        const Duration(minutes: 1, seconds: 24),
      );
      await handler.rewind();
      expect(
        handler.currentAppState.position,
        const Duration(minutes: 1, seconds: 14),
      );

      // Rename updates MediaItem title immediately without pausing
      await handler.updateSessionMetadata(
        song.copyWith(title: 'Midnight Echoes (Unplugged)'),
      );
      expect(handler.mediaItem.value?.title, 'Midnight Echoes (Unplugged)');
      expect(handler.currentAppState.isPlaying, isTrue);
    });

    test('pauses automatically on becoming noisy, interruptions, and resets on completion', () async {
      final engine = _FakeBackgroundEngine();
      final sessionBridge = _FakeAudioSessionBridge();
      final handler = TransAudioHandler(
        engine: engine,
        sessionBridge: sessionBridge,
      );
      addTearDown(handler.disposeHandler);

      await handler.loadSession(song);
      await handler.play();
      expect(handler.currentAppState.isPlaying, isTrue);

      // Headphone unplug (becoming noisy) pauses playback
      sessionBridge.triggerBecomingNoisy();
      await Future<void>.delayed(Duration.zero);
      expect(handler.currentAppState.isPlaying, isFalse);

      // Resume then trigger OS audio focus interruption
      await handler.play();
      expect(handler.currentAppState.isPlaying, isTrue);
      sessionBridge.triggerPauseInterruption();
      await Future<void>.delayed(Duration.zero);
      expect(handler.currentAppState.isPlaying, isFalse);

      // Resume then complete track -> resets to 00:00 and paused
      await handler.play();
      await handler.seek(const Duration(minutes: 1, seconds: 20));
      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);
      expect(handler.currentAppState.isPlaying, isFalse);
      expect(handler.currentAppState.position, Duration.zero);
      expect(handler.currentAppState.activeSegmentIndex, 0);

      // Stop clears mediaItem and session
      await handler.stop();
      expect(engine.stopCalls, 1);
      expect(sessionBridge.active, isFalse);
      expect(handler.mediaItem.value, isNull);
      expect(handler.currentAppState.isLoaded, isFalse);
    });
  });
}
