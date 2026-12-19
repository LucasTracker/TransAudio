import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

@immutable
class AudioPlaybackState {
  const AudioPlaybackState({
    this.isLoaded = false,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final bool isLoaded;
  final bool isPlaying;
  final Duration position;
  final Duration duration;

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  AudioPlaybackState copyWith({
    bool? isLoaded,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
  }) {
    return AudioPlaybackState(
      isLoaded: isLoaded ?? this.isLoaded,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
    );
  }
}

/// Abstract audio player contract so Transcript Reader is 100% widget-testable.
abstract interface class AudioPlayerContract {
  Stream<AudioPlaybackState> get stateStream;
  AudioPlaybackState get currentState;

  Future<Duration?> loadFile(String filePath);
  Future<Duration?> loadAsset(String assetPath);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

/// Production `just_audio` implementation for local files and bundled demo assets.
class JustAudioPlayerService implements AudioPlayerContract {
  JustAudioPlayerService({AudioPlayer? player})
    : _player = player ?? AudioPlayer() {
    _positionSub = _player.positionStream.listen((pos) {
      _emit(_current.copyWith(position: pos));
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
        _emit(_current.copyWith(isPlaying: false, position: Duration.zero));
      } else {
        _emit(_current.copyWith(isPlaying: ps.playing));
      }
    });
  }

  final AudioPlayer _player;
  final _controller = StreamController<AudioPlaybackState>.broadcast();
  AudioPlaybackState _current = const AudioPlaybackState();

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

  @override
  Future<Duration?> loadFile(String filePath) async {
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
    final clamped = _current.duration > Duration.zero && position > _current.duration
        ? _current.duration
        : (position < Duration.zero ? Duration.zero : position);
    await _player.seek(clamped);
    _emit(_current.copyWith(position: clamped));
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

  final List<Duration> seekHistory = [];
  String? lastLoadedFilePath;
  String? lastLoadedAssetPath;

  @override
  Stream<AudioPlaybackState> get stateStream => _controller.stream;

  @override
  AudioPlaybackState get currentState => _current;

  void _emit(AudioPlaybackState next) {
    _current = next;
    if (!_controller.isClosed) _controller.add(next);
  }

  @override
  Future<Duration?> loadAsset(String assetPath) async {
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
    seekHistory.add(position);
    _emit(_current.copyWith(position: position));
  }

  void simulatePosition(Duration position) {
    _emit(_current.copyWith(position: position));
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
