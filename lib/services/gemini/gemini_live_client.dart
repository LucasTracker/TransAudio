import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef WebSocketChannelFactory = WebSocketChannel Function(Uri uri);

sealed class LiveTranscriptEvent {
  const LiveTranscriptEvent();
}

class LiveInterimEvent extends LiveTranscriptEvent {
  const LiveInterimEvent(this.text);
  final String text;
}

class LiveFinalEvent extends LiveTranscriptEvent {
  const LiveFinalEvent(this.text, {required this.replacesBuffer});
  final String text;
  final bool replacesBuffer;
}

class LiveErrorEvent extends LiveTranscriptEvent {
  const LiveErrorEvent(this.error);
  final AppError error;
}

class LiveClosedEvent extends LiveTranscriptEvent {
  const LiveClosedEvent();
}

/// Bidirectional WebSocket client for `gemini-3.5-transcribe-live` (`v1beta`).
class GeminiLiveClient {
  GeminiLiveClient({WebSocketChannelFactory? channelFactory})
    : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final WebSocketChannelFactory _channelFactory;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  StreamController<LiveTranscriptEvent>? _controller;
  TranscriptionMode _mode = TranscriptionMode.verbatim;
  bool _isClosing = false;

  Stream<LiveTranscriptEvent> get events =>
      _controller?.stream ?? const Stream.empty();

  Future<void> connect({
    required String apiKey,
    required TranscriptionMode mode,
  }) async {
    await dispose();
    _mode = mode;
    _isClosing = false;
    _controller = StreamController<LiveTranscriptEvent>.broadcast();

    final uri = Uri.parse(
      'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=${Uri.encodeQueryComponent(apiKey.trim())}',
    );

    try {
      _channel = _channelFactory(uri);
      await _channel!.ready;
    } catch (e) {
      final err = AppError(
        code: AppErrorCode.e4Interrupted,
        diagnostic: 'WS_CONNECT_FAILED',
        detail:
            'Could not connect to Gemini Live Transcribe. Check your network and try again.',
      );
      _controller?.add(LiveErrorEvent(err));
      rethrow;
    }

    final transcriptionConfig = <String, dynamic>{'languageCodes': <String>[]};
    if (mode == TranscriptionMode.smart) {
      transcriptionConfig['mode'] = 'SMART';
    }

    final setupMessage = {
      'setup': {
        'model': 'models/gemini-3.5-transcribe-live',
        'generationConfig': {
          'responseModalities': ['TEXT'],
        },
        'inputAudioTranscription': transcriptionConfig,
      },
    };
    _channel!.sink.add(jsonEncode(setupMessage));

    _subscription = _channel!.stream.listen(
      _handleIncomingMessage,
      onError: (Object error) {
        if (_isClosing) return;
        _controller?.add(
          LiveErrorEvent(
            AppError(
              code: AppErrorCode.e4Interrupted,
              diagnostic: 'WS_STREAM_ERROR · ${error.runtimeType}',
              detail:
                  'Live connection to Gemini dropped. Your captured audio was saved locally for retry.',
            ),
          ),
        );
      },
      onDone: () {
        if (!_isClosing) {
          final closeCode = _channel?.closeCode;
          if (closeCode == 1008 || closeCode == 4401 || closeCode == 4403) {
            _controller?.add(
              LiveErrorEvent(
                AppError(
                  code: AppErrorCode.e1InvalidKey,
                  diagnostic: 'WS $closeCode · API_KEY_INVALID',
                  detail:
                      'Your Gemini API key was rejected by Live Transcribe. Update it to continue.',
                ),
              ),
            );
          } else if (closeCode != null && closeCode != 1000 && closeCode != 1005) {
            _controller?.add(
              LiveErrorEvent(
                AppError(
                  code: AppErrorCode.e4Interrupted,
                  diagnostic: 'WS_$closeCode · CONNECTION_CLOSED',
                  detail:
                      'The live transcription connection dropped unexpectedly. Your recording is saved and ready to retry.',
                ),
              ),
            );
          }
        }
        _controller?.add(const LiveClosedEvent());
      },
    );
  }

  /// Sends raw 16-bit little-endian 16 kHz mono PCM audio bytes.
  void sendPcmChunk(Uint8List pcmBytes) {
    if (_channel == null || _isClosing || pcmBytes.isEmpty) return;
    final frame = {
      'realtimeInput': {
        'audio': {
          'data': base64Encode(pcmBytes),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    };
    _channel!.sink.add(jsonEncode(frame));
  }

  /// Signals end-of-stream and waits briefly for the trailing finalized event.
  Future<void> endAudioStream({
    Duration gracePeriod = const Duration(milliseconds: 600),
  }) async {
    if (_channel == null) return;
    _isClosing = true;
    try {
      _channel!.sink.add(
        jsonEncode({
          'realtimeInput': {'audioStreamEnd': true},
        }),
      );
      if (gracePeriod > Duration.zero) {
        await Future<void>.delayed(gracePeriod);
      }
      await _channel!.sink.close();
    } catch (_) {
      // Ignore already-closed sink errors.
    }
  }

  void _handleIncomingMessage(dynamic raw) {
    String? textPayload;
    if (raw is String) {
      textPayload = raw;
    } else if (raw is List<int>) {
      textPayload = utf8.decode(raw, allowMalformed: true);
    }
    if (textPayload == null || textPayload.isEmpty) return;

    try {
      final decoded = jsonDecode(textPayload);
      if (decoded is! Map<String, dynamic>) return;

      final serverContent =
          (decoded['serverContent'] ?? decoded['server_content'])
              as Map<String, dynamic>?;
      if (serverContent == null) return;

      final interim =
          (serverContent['interimInputTranscription'] ??
                  serverContent['interim_input_transcription'])
              as Map<String, dynamic>?;
      if (interim != null && interim['text'] is String) {
        final interimText = (interim['text'] as String).trim();
        if (interimText.isNotEmpty) {
          _controller?.add(LiveInterimEvent(interimText));
        }
      }

      final finalized =
          (serverContent['inputTranscription'] ??
                  serverContent['input_transcription'])
              as Map<String, dynamic>?;
      if (finalized != null && finalized['text'] is String) {
        final finalText = (finalized['text'] as String).trim();
        if (finalText.isNotEmpty) {
          _controller?.add(
            LiveFinalEvent(
              finalText,
              replacesBuffer: _mode == TranscriptionMode.smart,
            ),
          );
        }
      }
    } catch (_) {
      // Ignore non-JSON keepalive frames.
    }
  }

  Future<void> dispose() async {
    _isClosing = true;
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    await _controller?.close();
    _controller = null;
  }
}
