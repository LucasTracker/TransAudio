import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/audio/transcript_cue_resolver.dart';

/// Normalized playback event emitted by [BackgroundAudioEngine].
@immutable
class PlaybackEngineEvent {
  const PlaybackEngineEvent({
    required this.isPlaying,
    required this.processingState,
    required this.position,
    this.bufferedPosition = Duration.zero,
    this.speed = 1.0,
  });

  final bool isPlaying;
  final AudioProcessingState processingState;
  final Duration position;
  final Duration bufferedPosition;
  final double speed;
}

/// Thin abstraction over `just_audio.AudioPlayer` so [TransAudioHandler] is
/// 100% unit-testable without platform channels.
abstract interface class BackgroundAudioEngine {
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<PlaybackEngineEvent> get playbackEventStream;

  Duration get position;
  Duration? get duration;

  Future<Duration?> setFilePath(String path);
  Future<Duration?> setAsset(String assetPath);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> stop();
  Future<void> dispose();
}

/// Production `just_audio` engine implementation.
class JustAudioBackgroundEngine implements BackgroundAudioEngine {
  JustAudioBackgroundEngine({ja.AudioPlayer? player})
    : _player = player ?? ja.AudioPlayer();

  final ja.AudioPlayer _player;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<PlaybackEngineEvent> get playbackEventStream =>
      _player.playbackEventStream.map((event) {
        final state = switch (event.processingState) {
          ja.ProcessingState.idle => AudioProcessingState.idle,
          ja.ProcessingState.loading => AudioProcessingState.loading,
          ja.ProcessingState.buffering => AudioProcessingState.buffering,
          ja.ProcessingState.ready => AudioProcessingState.ready,
          ja.ProcessingState.completed => AudioProcessingState.completed,
        };
        return PlaybackEngineEvent(
          isPlaying: _player.playing,
          processingState: state,
          position: event.updatePosition,
          bufferedPosition: event.bufferedPosition,
          speed: _player.speed,
        );
      });

  @override
  Duration get position => _player.position;

  @override
  Duration? get duration => _player.duration;

  @override
  Future<Duration?> setFilePath(String path) => _player.setFilePath(path);

  @override
  Future<Duration?> setAsset(String assetPath) => _player.setAsset(assetPath);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

/// Thin abstraction over `audio_session` for focus & headphone-unplug events.
abstract interface class AudioSessionBridge {
  Future<void> configureMusicSession();
  Future<bool> setActive(bool active);
  Stream<void> get becomingNoisyStream;
  Stream<bool> get pauseInterruptionStream;
  Future<void> dispose();
}

/// Production `audio_session` bridge configured for music playback.
class PlatformAudioSessionBridge implements AudioSessionBridge {
  AudioSession? _session;
  final _noisyController = StreamController<void>.broadcast();
  final _interruptionController = StreamController<bool>.broadcast();
  StreamSubscription<void>? _noisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  bool _configured = false;

  @override
  Future<void> configureMusicSession() async {
    if (_configured) return;
    _configured = true;
    try {
      final session = await AudioSession.instance;
      _session = session;
      await session.configure(const AudioSessionConfiguration.music());
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (!_noisyController.isClosed) _noisyController.add(null);
      });
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin && !_interruptionController.isClosed) {
          switch (event.type) {
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              _interruptionController.add(true);
            case AudioInterruptionType.duck:
              break;
          }
        }
      });
    } catch (_) {
      // Ignore platform channel unavailability in headless/test environments.
    }
  }

  @override
  Future<bool> setActive(bool active) async {
    try {
      await configureMusicSession();
      return await (_session?.setActive(active) ?? Future.value(true));
    } catch (_) {
      return true;
    }
  }

  @override
  Stream<void> get becomingNoisyStream => _noisyController.stream;

  @override
  Stream<bool> get pauseInterruptionStream => _interruptionController.stream;

  @override
  Future<void> dispose() async {
    await _noisySub?.cancel();
    await _interruptionSub?.cancel();
    await _noisyController.close();
    await _interruptionController.close();
  }
}

/// `audio_service` [BaseAudioHandler] driving TransAudio background playback
/// and live-transcription OS media notifications.
class TransAudioHandler extends BaseAudioHandler with SeekHandler {
  TransAudioHandler({
    BackgroundAudioEngine? engine,
    AudioSessionBridge? sessionBridge,
    this.defaultArtUri,
  }) : _engine = engine ?? JustAudioBackgroundEngine(),
       _sessionBridge = sessionBridge ?? PlatformAudioSessionBridge() {
    _positionSub = _engine.positionStream.listen(_handlePositionUpdate);
    _durationSub = _engine.durationStream.listen(_handleDurationUpdate);
    _eventSub = _engine.playbackEventStream.listen(_handlePlaybackEvent);
    _noisySub = _sessionBridge.becomingNoisyStream.listen((_) {
      if (_current.isPlaying) {
        unawaited(pause());
      }
    });
    _interruptionSub = _sessionBridge.pauseInterruptionStream.listen((
      shouldPause,
    ) {
      if (shouldPause && _current.isPlaying) {
        unawaited(pause());
      }
    });
  }

  static const Duration defaultSkipDelta = Duration(seconds: 10);

  static const MediaControl rewindControl = MediaControl(
    androidIcon: 'drawable/ic_media_replay_10',
    label: 'Rewind 10s',
    action: MediaAction.rewind,
  );

  static const MediaControl forwardControl = MediaControl(
    androidIcon: 'drawable/ic_media_forward_10',
    label: 'Forward 10s',
    action: MediaAction.fastForward,
  );

  static const MediaControl closeControl = MediaControl(
    androidIcon: 'drawable/ic_media_close',
    label: 'Close',
    action: MediaAction.stop,
  );

  final BackgroundAudioEngine _engine;
  final AudioSessionBridge _sessionBridge;
  final Uri? defaultArtUri;
  final _stateController = StreamController<AudioPlaybackState>.broadcast();

  AudioPlaybackState _current = const AudioPlaybackState();
  TranscriptSession? _session;
  String? _ownerName;
  String? _lastMediaItemSignature;
  bool _handlingCompletion = false;

  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration?> _durationSub;
  late final StreamSubscription<PlaybackEngineEvent> _eventSub;
  late final StreamSubscription<void> _noisySub;
  late final StreamSubscription<bool> _interruptionSub;

  Stream<AudioPlaybackState> get appStateStream => _stateController.stream;
  AudioPlaybackState get currentAppState => _current;

  void _emitAppState(AudioPlaybackState next) {
    _current = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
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

  void _handlePositionUpdate(Duration pos) {
    final next = _withResolvedCue(_current.copyWith(position: pos));
    _emitAppState(next);
    _publishMediaItemIfChanged();
  }

  void _handleDurationUpdate(Duration? dur) {
    if (dur == null || dur <= Duration.zero) return;
    _emitAppState(_current.copyWith(duration: dur));
    _publishMediaItemIfChanged();
  }

  void _handlePlaybackEvent(PlaybackEngineEvent event) {
    if (event.processingState == AudioProcessingState.completed) {
      if (_handlingCompletion) return;
      _handlingCompletion = true;
      unawaited(_finishTrackCleanly());
      return;
    }

    _emitAppState(
      _withResolvedCue(
        _current.copyWith(
          isPlaying: event.isPlaying,
          position: event.position,
        ),
      ),
    );
    _broadcastPlaybackState(
      playing: event.isPlaying,
      processingState: event.processingState,
      position: event.position,
      bufferedPosition: event.bufferedPosition,
      speed: event.speed,
    );
    _publishMediaItemIfChanged();
  }

  Future<void> _finishTrackCleanly() async {
    try {
      await _engine.seek(Duration.zero);
      await _engine.pause();
      final reset = _withResolvedCue(
        _current.copyWith(isPlaying: false, position: Duration.zero),
      );
      _emitAppState(reset);
      _broadcastPlaybackState(
        playing: false,
        processingState: AudioProcessingState.ready,
        position: Duration.zero,
      );
      _publishMediaItemIfChanged(force: true);
    } finally {
      _handlingCompletion = false;
    }
  }

  void _broadcastPlaybackState({
    required bool playing,
    required AudioProcessingState processingState,
    required Duration position,
    Duration bufferedPosition = Duration.zero,
    double speed = 1.0,
  }) {
    playbackState.add(
      PlaybackState(
        controls: [
          rewindControl,
          if (playing) MediaControl.pause else MediaControl.play,
          forwardControl,
          closeControl,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.rewind,
          MediaAction.fastForward,
          MediaAction.playPause,
          MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: processingState,
        playing: playing,
        updatePosition: position,
        bufferedPosition: bufferedPosition,
        speed: playing ? speed : 0.0,
      ),
    );
  }

  void _publishMediaItemIfChanged({bool force = false}) {
    final session = _session;
    if (session == null || !_current.isLoaded) return;

    final cue = TranscriptCueResolver.resolve(session, _current.position);
    final subtitle = TranscriptCueResolver.buildSubtitle(
      session,
      ownerName: _ownerName,
    );
    final duration = _current.duration > Duration.zero
        ? _current.duration
        : session.duration;
    final signature =
        '${session.id}|${session.title}|$subtitle|${cue.segmentIndex}|${cue.notificationLine}|${duration.inMilliseconds}';

    if (!force && signature == _lastMediaItemSignature) {
      return;
    }
    _lastMediaItemSignature = signature;

    mediaItem.add(
      MediaItem(
        id: session.id,
        title: session.title,
        artist: cue.notificationLine,
        album: subtitle,
        displayTitle: session.title,
        displaySubtitle: cue.notificationLine,
        displayDescription: subtitle,
        artUri: defaultArtUri,
        duration: duration > Duration.zero ? duration : null,
      ),
    );
  }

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

    await _sessionBridge.configureMusicSession();
    _session = session;
    _ownerName = ownerName;
    _lastMediaItemSignature = null;

    final dur = session.isAssetAudio
        ? await _engine.setAsset(path)
        : await _engine.setFilePath(path);
    final resolvedDuration = (dur != null && dur > Duration.zero)
        ? dur
        : session.duration;
    final cue = TranscriptCueResolver.resolve(session, Duration.zero);

    _emitAppState(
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
    _publishMediaItemIfChanged(force: true);
    _broadcastPlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      position: Duration.zero,
    );
    return resolvedDuration;
  }

  Future<void> updateSessionMetadata(
    TranscriptSession session, {
    String? ownerName,
  }) async {
    if (_current.loadedSessionId != session.id) return;
    _session = session;
    final resolvedOwner = ownerName ?? _ownerName;
    _ownerName = resolvedOwner;
    _emitAppState(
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
    _publishMediaItemIfChanged(force: true);
  }

  Future<Duration?> loadFile(String filePath) async {
    await _sessionBridge.configureMusicSession();
    _session = null;
    _lastMediaItemSignature = null;
    final dur = await _engine.setFilePath(filePath);
    _emitAppState(
      AudioPlaybackState(
        isLoaded: true,
        isPlaying: false,
        position: Duration.zero,
        duration: dur ?? Duration.zero,
      ),
    );
    return dur;
  }

  Future<Duration?> loadAsset(String assetPath) async {
    await _sessionBridge.configureMusicSession();
    _session = null;
    _lastMediaItemSignature = null;
    final dur = await _engine.setAsset(assetPath);
    _emitAppState(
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
  Future<void> play() async {
    await _sessionBridge.setActive(true);
    _emitAppState(_current.copyWith(isPlaying: true));
    _broadcastPlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      position: _current.position,
    );
    await _engine.play();
  }

  @override
  Future<void> pause() async {
    await _engine.pause();
    _emitAppState(_current.copyWith(isPlaying: false));
    _broadcastPlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      position: _current.position,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    final clamped = clampPlaybackPosition(position, _current.duration);
    await _engine.seek(clamped);
    final next = _withResolvedCue(_current.copyWith(position: clamped));
    _emitAppState(next);
    _broadcastPlaybackState(
      playing: next.isPlaying,
      processingState: AudioProcessingState.ready,
      position: clamped,
    );
    _publishMediaItemIfChanged();
  }

  @override
  Future<void> rewind() => skipBackward(defaultSkipDelta);

  @override
  Future<void> fastForward() => skipForward(defaultSkipDelta);

  Future<void> skipForward([Duration delta = defaultSkipDelta]) async {
    await seek(_current.position + delta);
  }

  Future<void> skipBackward([Duration delta = defaultSkipDelta]) async {
    await seek(_current.position - delta);
  }

  @override
  Future<void> stop() async {
    _session = null;
    _ownerName = null;
    _lastMediaItemSignature = null;
    await _engine.stop();
    await _sessionBridge.setActive(false);
    mediaItem.add(null);
    _emitAppState(const AudioPlaybackState());
    playbackState.add(
      PlaybackState(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
    await super.stop();
  }

  Future<void> disposeHandler() async {
    await _positionSub.cancel();
    await _durationSub.cancel();
    await _eventSub.cancel();
    await _noisySub.cancel();
    await _interruptionSub.cancel();
    await _engine.dispose();
    await _sessionBridge.dispose();
    await _stateController.close();
  }
}

/// Adapts [TransAudioHandler] to the app's [AudioPlayerContract].
class BackgroundAudioPlayerService implements AudioPlayerContract {
  BackgroundAudioPlayerService(this._handler);

  final TransAudioHandler _handler;

  @override
  Stream<AudioPlaybackState> get stateStream => _handler.appStateStream;

  @override
  AudioPlaybackState get currentState => _handler.currentAppState;

  @override
  Future<Duration?> loadSession(
    TranscriptSession session, {
    String? ownerName,
  }) => _handler.loadSession(session, ownerName: ownerName);

  @override
  Future<void> updateSessionMetadata(
    TranscriptSession session, {
    String? ownerName,
  }) => _handler.updateSessionMetadata(session, ownerName: ownerName);

  @override
  Future<Duration?> loadFile(String filePath) => _handler.loadFile(filePath);

  @override
  Future<Duration?> loadAsset(String assetPath) =>
      _handler.loadAsset(assetPath);

  @override
  Future<void> play() => _handler.play();

  @override
  Future<void> pause() => _handler.pause();

  @override
  Future<void> seek(Duration position) => _handler.seek(position);

  @override
  Future<void> skipForward([
    Duration delta = const Duration(seconds: 10),
  ]) => _handler.skipForward(delta);

  @override
  Future<void> skipBackward([
    Duration delta = const Duration(seconds: 10),
  ]) => _handler.skipBackward(delta);

  @override
  Future<void> stop() => _handler.stop();

  @override
  Future<void> dispose() => _handler.disposeHandler();
}
