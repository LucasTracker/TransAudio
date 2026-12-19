import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/transcript_cue_resolver.dart';

@immutable
class AudioPlaybackState {
  const AudioPlaybackState({
    this.isLoaded = false,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.loadedSessionId,
    this.sessionTitle,
    this.sessionSubtitle,
    this.sourceKind,
    this.activeSegmentIndex = -1,
    this.activeCueText,
    this.activeCueTimestamp,
  });

  final bool isLoaded;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final String? loadedSessionId;
  final String? sessionTitle;
  final String? sessionSubtitle;
  final TranscriptSourceKind? sourceKind;
  final int activeSegmentIndex;
  final String? activeCueText;
  final String? activeCueTimestamp;

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  AudioPlaybackState copyWith({
    bool? isLoaded,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    String? loadedSessionId,
    String? sessionTitle,
    String? sessionSubtitle,
    TranscriptSourceKind? sourceKind,
    int? activeSegmentIndex,
    String? activeCueText,
    String? activeCueTimestamp,
    bool clearCueTimestamp = false,
    bool clearSession = false,
  }) {
    if (clearSession) {
      return AudioPlaybackState(
        isLoaded: isLoaded ?? false,
        isPlaying: isPlaying ?? false,
        position: position ?? Duration.zero,
        duration: duration ?? Duration.zero,
      );
    }
    return AudioPlaybackState(
      isLoaded: isLoaded ?? this.isLoaded,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      loadedSessionId: loadedSessionId ?? this.loadedSessionId,
      sessionTitle: sessionTitle ?? this.sessionTitle,
      sessionSubtitle: sessionSubtitle ?? this.sessionSubtitle,
      sourceKind: sourceKind ?? this.sourceKind,
      activeSegmentIndex: activeSegmentIndex ?? this.activeSegmentIndex,
      activeCueText: activeCueText ?? this.activeCueText,
      activeCueTimestamp: clearCueTimestamp
          ? null
          : (activeCueTimestamp ?? this.activeCueTimestamp),
    );
  }
}

/// Abstract audio player contract so Transcript Reader & mini-player are 100% widget-testable.
abstract interface class AudioPlayerContract {
  Stream<AudioPlaybackState> get stateStream;
  AudioPlaybackState get currentState;

  /// Loads a [TranscriptSession]'s audio and metadata. No-op if the same
  /// session is already loaded.
  Future<Duration?> loadSession(TranscriptSession session, {String? ownerName});

  /// Updates title/subtitle/cue metadata for the active session without
  /// interrupting audio playback.
  Future<void> updateSessionMetadata(
    TranscriptSession session, {
    String? ownerName,
  });

  Future<Duration?> loadFile(String filePath);
  Future<Duration?> loadAsset(String assetPath);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> skipForward([Duration delta = const Duration(seconds: 10)]);
  Future<void> skipBackward([Duration delta = const Duration(seconds: 10)]);
  Future<void> stop();
  Future<void> dispose();
}

/// Helper to clamp seek targets safely within `[Duration.zero, duration]`.
Duration clampPlaybackPosition(Duration target, Duration totalDuration) {
  if (target < Duration.zero) return Duration.zero;
  if (totalDuration > Duration.zero && target > totalDuration) {
    return totalDuration;
  }
  return target;
}

/// Production `just_audio` implementation for local files and bundled demo assets.
class JustAudioPlayerService implements AudioPlayerContract {
  JustAudioPlayerService({AudioPlayer? player})
    : _player = player ?? AudioPlayer() {
    _positionSub = _player.positionStream.listen((pos) {
      _emit(_withResolvedCue(_current.copyWith(position: pos)));
    });
    _durationSub = _player.durationStream.listen((dur) {
      if (dur != null) {
        _emit(_current.copyWith(duration: dur));
      }
    });
    _playerStateSub = _player.playerStateStream.listen((ps) {
      final completed = ps.processingState == ProcessingState.completed;
      if (completed) {
        _player.seek(Duration.zero);
        _player.pause();
        _emit(
          _withResolvedCue(
            _current.copyWith(isPlaying: false, position: Duration.zero),
          ),
        );
      } else {
        _emit(_current.copyWith(isPlaying: ps.playing));
      }
    });
  }

  final AudioPlayer _player;
  final _controller = StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _current = const AudioPlaybackState();
  TranscriptSession? _session;
  String? _ownerName;

  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration?> _durationSub;
  late final StreamSubscription<PlayerState> _playerStateSub;

  @override
  Stream<AudioPlaybackState> get stateStream => _controller.stream;

  @override
  AudioPlaybackState get currentState => _current;

  void _emit(AudioPlaybackState next) {
    _current = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  AudioPlaybackState _withResolvedCue(AudioPlaybackState base) {
    final session = _session;
    if (session == null) return base;
    final cue = TranscriptCueResolver.resolve(session, base.position);
    return base.copyWith(
      activeSegmentIndex: cue.segmentIndex,
      activeCueText: cue.text,
      activeCueTimestamp: cue.formattedTimestamp,
      clearCueTimestamp: cue.formattedTimestamp == null,
    );
  }

  @override
  Future<Duration?> loadSession(
    TranscriptSession session, {
    String? ownerName,
  }) async {
    if (_current.isLoaded && _current.loadedSessionId == session.id) {
      await updateSessionMetadata(session, ownerName: ownerName);
      return _current.duration;
    }

    final path = session.audioFilePath;
    if (path == null || path.isEmpty) return null;

    _session = session;
    _ownerName = ownerName;

    final dur = session.isAssetAudio
        ? await _player.setAsset(path)
        : await _player.setFilePath(path);
    final resolvedDuration = (dur != null && dur > Duration.zero)
        ? dur
        : session.duration;
    final cue = TranscriptCueResolver.resolve(session, Duration.zero);

    _emit(
      AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: resolvedDuration,
        loadedSessionId: session.id,
        sessionTitle: session.title,
        sessionSubtitle: TranscriptCueResolver.buildSubtitle(
          session,
          ownerName: ownerName,
        ),
        sourceKind: session.sourceKind,
        activeSegmentIndex: cue.segmentIndex,
        activeCueText: cue.text,
        activeCueTimestamp: cue.formattedTimestamp,
      ),
    );
    return resolvedDuration;
  }

  @override
  Future<void> updateSessionMetadata(
    TranscriptSession session, {
    String? ownerName,
  }) async {
    if (_current.loadedSessionId != session.id) return;
    _session = session;
    final resolvedOwner = ownerName ?? _ownerName;
    _ownerName = resolvedOwner;
    _emit(
      _withResolvedCue(
        _current.copyWith(
          sessionTitle: session.title,
          sessionSubtitle: TranscriptCueResolver.buildSubtitle(
            session,
            ownerName: resolvedOwner,
          ),
          sourceKind: session.sourceKind,
        ),
      ),
    );
  }

  @override
  Future<Duration?> loadFile(String filePath) async {
    _session = null;
    final dur = await _player.setFilePath(filePath);
    _emit(
      AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur ?? Duration.zero,
      ),
    );
    return dur;
  }

  @override
  Future<Duration?> loadAsset(String assetPath) async {
    _session = null;
    final dur = await _player.setAsset(assetPath);
    _emit(
      AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur ?? Duration.zero,
      ),
    );
    return dur;
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) async {
    final clamped = clampPlaybackPosition(position, _current.duration);
    await _player.seek(clamped);
    _emit(_withResolvedCue(_current.copyWith(position: clamped)));
  }

  @override
  Future<void> skipForward([
    Duration delta = const Duration(seconds: 10),
  ]) async {
    await seek(_current.position + delta);
  }

  @override
  Future<void> skipBackward([
    Duration delta = const Duration(seconds: 10),
  ]) async {
    await seek(_current.position - delta);
  }

  @override
  Future<void> stop() async {
    _session = null;
    _ownerName = null;
    await _player.stop();
    _emit(const AudioPlaybackState());
  }

  @override
  Future<void> dispose() async {
    await _positionSub.cancel();
    await _durationSub.cancel();
    await _playerStateSub.cancel();
    await _player.dispose();
    await _controller.close();
  }
}

/// Deterministic in-memory audio player used in unit and widget tests.
class FakeAudioPlayerService implements AudioPlayerContract {
  final _controller = StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _current = const AudioPlaybackState();
  TranscriptSession? _session;
  String? _ownerName;

  final List<Duration> seekHistory = [];
  final List<String> metadataUpdates = [];
  String? lastLoadedFilePath;
  String? lastLoadedAssetPath;
  int loadSessionCalls = 0;
  int stopCalls = 0;

  @override
  Stream<AudioPlaybackState> get stateStream => _controller.stream;

  @override
  AudioPlaybackState get currentState => _current;

  void _emit(AudioPlaybackState next) {
    _current = next;
    if (!_controller.isClosed) _controller.add(next);
  }

  AudioPlaybackState _withResolvedCue(AudioPlaybackState base) {
    final session = _session;
    if (session == null) return base;
    final cue = TranscriptCueResolver.resolve(session, base.position);
    return base.copyWith(
      activeSegmentIndex: cue.segmentIndex,
      activeCueText: cue.text,
      activeCueTimestamp: cue.formattedTimestamp,
      clearCueTimestamp: cue.formattedTimestamp == null,
    );
  }

  @override
  Future<Duration?> loadSession(
    TranscriptSession session, {
    String? ownerName,
  }) async {
    if (_current.isLoaded && _current.loadedSessionId == session.id) {
      await updateSessionMetadata(session, ownerName: ownerName);
      return _current.duration;
    }

    final path = session.audioFilePath;
    if (path == null || path.isEmpty) return null;

    loadSessionCalls++;
    _session = session;
    _ownerName = ownerName;
    if (session.isAssetAudio) {
      lastLoadedAssetPath = path;
    } else {
      lastLoadedFilePath = path;
    }

    final dur = session.duration > Duration.zero
        ? session.duration
        : const Duration(minutes: 3, seconds: 42);
    final cue = TranscriptCueResolver.resolve(session, Duration.zero);
    _emit(
      AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur,
        loadedSessionId: session.id,
        sessionTitle: session.title,
        sessionSubtitle: TranscriptCueResolver.buildSubtitle(
          session,
          ownerName: ownerName,
        ),
        sourceKind: session.sourceKind,
        activeSegmentIndex: cue.segmentIndex,
        activeCueText: cue.text,
        activeCueTimestamp: cue.formattedTimestamp,
      ),
    );
    return dur;
  }

  @override
  Future<void> updateSessionMetadata(
    TranscriptSession session, {
    String? ownerName,
  }) async {
    if (_current.loadedSessionId != session.id) return;
    _session = session;
    final resolvedOwner = ownerName ?? _ownerName;
    _ownerName = resolvedOwner;
    metadataUpdates.add(session.title);
    _emit(
      _withResolvedCue(
        _current.copyWith(
          sessionTitle: session.title,
          sessionSubtitle: TranscriptCueResolver.buildSubtitle(
            session,
            ownerName: resolvedOwner,
          ),
          sourceKind: session.sourceKind,
        ),
      ),
    );
  }

  @override
  Future<Duration?> loadAsset(String assetPath) async {
    _session = null;
    lastLoadedAssetPath = assetPath;
    const dur = Duration(seconds: 20);
    _emit(
      const AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur,
      ),
    );
    return dur;
  }

  @override
  Future<Duration?> loadFile(String filePath) async {
    _session = null;
    lastLoadedFilePath = filePath;
    const dur = Duration(minutes: 4, seconds: 15);
    _emit(
      const AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur,
      ),
    );
    return dur;
  }

  @override
  Future<void> play() async {
    _emit(_current.copyWith(isPlaying: true));
  }

  @override
  Future<void> pause() async {
    _emit(_current.copyWith(isPlaying: false));
  }

  @override
  Future<void> seek(Duration position) async {
    final clamped = clampPlaybackPosition(position, _current.duration);
    seekHistory.add(clamped);
    _emit(_withResolvedCue(_current.copyWith(position: clamped)));
  }

  @override
  Future<void> skipForward([
    Duration delta = const Duration(seconds: 10),
  ]) async {
    await seek(_current.position + delta);
  }

  @override
  Future<void> skipBackward([
    Duration delta = const Duration(seconds: 10),
  ]) async {
    await seek(_current.position - delta);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _session = null;
    _ownerName = null;
    _emit(const AudioPlaybackState());
  }

  void simulatePosition(Duration position) {
    final clamped = clampPlaybackPosition(position, _current.duration);
    _emit(_withResolvedCue(_current.copyWith(position: clamped)));
  }

  void simulateCompletion() {
    _emit(
      _withResolvedCue(
        _current.copyWith(isPlaying: false, position: Duration.zero),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
