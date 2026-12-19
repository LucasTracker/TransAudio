import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/audio/wav_encoder.dart';
import 'package:transaudio/services/demo/demo_transcription_service.dart';
import 'package:transaudio/services/gemini/gemini_live_client.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeWebSocketSink implements WebSocketSink {
  final List<dynamic> sent = [];
  bool closed = false;
  final _doneCompleter = Completer<void>();

  @override
  void add(dynamic data) => sent.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final item in stream) {
      sent.add(item);
    }
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    closed = true;
    if (!_doneCompleter.isCompleted) _doneCompleter.complete();
  }

  @override
  Future<void> get done => _doneCompleter.future;
}

class _FakeWebSocketChannel extends StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  final incoming = StreamController<dynamic>.broadcast();
  final _sink = _FakeWebSocketSink();
  int? fakeCloseCode;

  @override
  int? get closeCode => fakeCloseCode;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => Future<void>.value();

  @override
  WebSocketSink get sink => _sink;

  @override
  Stream<dynamic> get stream => incoming.stream;

  Future<void> dispose() => incoming.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Task 2.4 - GeminiLiveClient', () {
    test('sends setup frame, streams PCM, parses interim & finalized events',
        () async {
      final fakeChannel = _FakeWebSocketChannel();
      addTearDown(fakeChannel.dispose);

      late Uri connectedUri;
      final client = GeminiLiveClient(
        channelFactory: (uri) {
          connectedUri = uri;
          return fakeChannel;
        },
      );
      addTearDown(client.dispose);

      await client.connect(
        apiKey: 'AIzaSyLiveKey',
        mode: TranscriptionMode.verbatim,
      );

      expect(connectedUri.scheme, 'wss');
      expect(connectedUri.queryParameters['key'], 'AIzaSyLiveKey');

      // Setup message check
      final setupJson =
          jsonDecode(fakeChannel._sink.sent.first as String)
              as Map<String, dynamic>;
      expect(
        (setupJson['setup'] as Map<String, dynamic>)['model'],
        'models/gemini-3.5-transcribe-live',
      );

      final received = <LiveTranscriptEvent>[];
      final sub = client.events.listen(received.add);
      addTearDown(sub.cancel);

      // Send PCM chunk
      client.sendPcmChunk(Uint8List.fromList([1, 2, 3, 4]));
      final pcmJson =
          jsonDecode(fakeChannel._sink.sent[1] as String)
              as Map<String, dynamic>;
      final audioPayload =
          (pcmJson['realtimeInput'] as Map<String, dynamic>)['audio']
              as Map<String, dynamic>;
      expect(audioPayload['mimeType'], 'audio/pcm;rate=16000');
      expect(base64Decode(audioPayload['data'] as String), [1, 2, 3, 4]);

      // Emit interim + final server messages
      fakeChannel.incoming.add(
        jsonEncode({
          'serverContent': {
            'interimInputTranscription': {'text': 'Hello wor'},
          },
        }),
      );
      fakeChannel.incoming.add(
        jsonEncode({
          'serverContent': {
            'inputTranscription': {'text': 'Hello world.'},
          },
        }),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(received.whereType<LiveInterimEvent>().first.text, 'Hello wor');
      final finalEvt = received.whereType<LiveFinalEvent>().first;
      expect(finalEvt.text, 'Hello world.');
      expect(finalEvt.replacesBuffer, isFalse);

      await client.endAudioStream(gracePeriod: Duration.zero);
      final endJson =
          jsonDecode(fakeChannel._sink.sent.last as String)
              as Map<String, dynamic>;
      expect(
        (endJson['realtimeInput'] as Map<String, dynamic>)['audioStreamEnd'],
        isTrue,
      );
    });

    test('emits E1 Invalid Key on WebSocket 1008 auth rejection', () async {
      final fakeChannel = _FakeWebSocketChannel();
      addTearDown(fakeChannel.dispose);

      final client = GeminiLiveClient(channelFactory: (_) => fakeChannel);
      addTearDown(client.dispose);

      await client.connect(apiKey: 'bad', mode: TranscriptionMode.smart);
      final events = <LiveTranscriptEvent>[];
      final sub = client.events.listen(events.add);
      addTearDown(sub.cancel);

      fakeChannel.fakeCloseCode = 1008;
      await fakeChannel.incoming.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final err = events.whereType<LiveErrorEvent>().first.error;
      expect(err.code, AppErrorCode.e1InvalidKey);
    });
  });

  group('Task 2.5 - WavEncoder & AudioPlayerService', () {
    test('builds valid 44-byte RIFF/WAVE header and duration from PCM bytes',
        () {
      // 1 second of 16 kHz, 16-bit mono PCM = 32,000 bytes
      final pcm = Uint8List(32000);
      final wav = WavEncoder.wrapPcm(pcm);

      expect(wav.length, 32044);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(ascii.decode(wav.sublist(12, 16)), 'fmt ');
      expect(ascii.decode(wav.sublist(36, 40)), 'data');

      final bd = ByteData.sublistView(wav);
      expect(bd.getUint32(4, Endian.little), 32036);
      expect(bd.getUint16(20, Endian.little), 1); // PCM
      expect(bd.getUint16(22, Endian.little), 1); // Mono
      expect(bd.getUint32(24, Endian.little), 16000);
      expect(bd.getUint32(40, Endian.little), 32000);
      expect(
        WavEncoder.durationFromPcmLength(32000),
        const Duration(seconds: 1),
      );
    });

    test('FakeAudioPlayerService transitions load/play/seek/pause cleanly',
        () async {
      final player = FakeAudioPlayerService();
      addTearDown(player.dispose);

      final dur = await player.loadAsset(DemoTranscriptionService.sampleAudioAsset);
      expect(dur, const Duration(seconds: 20));
      expect(player.currentState.isLoaded, isTrue);

      await player.play();
      expect(player.currentState.isPlaying, isTrue);

      await player.seek(const Duration(seconds: 10));
      expect(player.currentState.position, const Duration(seconds: 10));
      expect(player.seekHistory, [const Duration(seconds: 10)]);

      await player.pause();
      expect(player.currentState.isPlaying, isFalse);
    });
  });

  group('Task 2.6 - DemoTranscriptionService', () {
    test('loads bundled demo transcript and emits simulated live captions',
        () async {
      final demo = DemoTranscriptionService();
      final staged = demo.buildDemoStagedFile();
      expect(staged.isDemo, isTrue);
      expect(staged.isAssetAudio, isTrue);

      final verbatimSession = await demo.loadDemoSession(
        mode: TranscriptionMode.verbatim,
        simulatedDelay: Duration.zero,
      );
      expect(verbatimSession.isDemo, isTrue);
      expect(verbatimSession.segments, hasLength(4));
      expect(verbatimSession.segments[1].formattedTimestamp, '00:05');

      final smartSession = await demo.loadDemoSession(
        mode: TranscriptionMode.smart,
        simulatedDelay: Duration.zero,
      );
      expect(smartSession.hasTimestamps, isFalse);
      expect(smartSession.segments, hasLength(1));

      final captions = await demo
          .simulateLiveCaptions(interval: Duration.zero)
          .toList();
      expect(captions.length, greaterThanOrEqualTo(3));
    });
  });
}
