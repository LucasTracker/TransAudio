import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/file_validator.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/gemini/gemini_key_validator.dart';
import 'package:transaudio/services/gemini/gemini_transcribe_client.dart';
import 'package:transaudio/services/gemini/transcript_paragraph_grouper.dart';

void main() {
  group('Task 2.1 - GeminiKeyValidator', () {
    test('returns valid on HTTP 200 with x-goog-api-key header', () async {
      late String capturedKey;
      final client = MockClient((request) async {
        capturedKey = request.headers['x-goog-api-key'] ?? '';
        expect(request.url.path, contains('v1beta/models/gemini-3.5-transcribe'));
        return http.Response('{"name":"models/gemini-3.5-transcribe"}', 200);
      });

      final validator = GeminiKeyValidator(httpClient: client);
      final result = await validator.validate('AIzaSyValid123');
      expect(result.isValid, isTrue);
      expect(capturedKey, 'AIzaSyValid123');
    });

    test('maps 400, 401, 403, 429 to E1/E8 diagnostics', () async {
      for (final status in [400, 401, 403, 429]) {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'status': 'API_KEY_INVALID'},
            }),
            status,
          ),
        );
        final validator = GeminiKeyValidator(httpClient: client);

        final onboardingRes = await validator.validate(
          'bad',
          isOnboarding: true,
        );
        expect(onboardingRes.isValid, isFalse);
        expect(onboardingRes.error?.code, AppErrorCode.e8OnboardingKeyError);
        expect(onboardingRes.error?.diagnostic, contains('HTTP $status'));

        final settingsRes = await validator.validate('bad');
        expect(settingsRes.error?.code, AppErrorCode.e1InvalidKey);
      }
    });

    test('maps network SocketException cleanly', () async {
      final client = MockClient((_) async {
        throw const SocketException('No internet');
      });
      final validator = GeminiKeyValidator(httpClient: client);
      final res = await validator.validate('AIzaSyAny');
      expect(res.isValid, isFalse);
      expect(res.error?.diagnostic, contains('OFFLINE'));
    });
  });

  group('Task 2.2 - FileValidator & GeminiFilesClient', () {
    test('validates supported extensions and duration caps per mode', () {
      final validator = FileValidator();

      final okM4a = validator.validate(
        fileName: 'sync.m4a',
        duration: const Duration(minutes: 25),
        mode: TranscriptionMode.verbatim,
      );
      expect(okM4a.isValid, isTrue);
      expect(okM4a.mimeType, 'audio/aac');

      final badExt = validator.validate(
        fileName: 'notes.pdf',
        mode: TranscriptionMode.verbatim,
      );
      expect(badExt.isValid, isFalse);
      expect(badExt.error?.code, AppErrorCode.e3UnsupportedFile);

      final tooLongVerbatim = validator.validate(
        fileName: 'long.mp3',
        duration: const Duration(minutes: 35),
        mode: TranscriptionMode.verbatim,
      );
      expect(tooLongVerbatim.isValid, isFalse);
      expect(tooLongVerbatim.error?.code, AppErrorCode.e3UnsupportedFile);

      final okSmart = validator.validate(
        fileName: 'long.mp3',
        duration: const Duration(minutes: 45),
        mode: TranscriptionMode.smart,
      );
      expect(okSmart.isValid, isTrue);
    });

    test('performs resumable upload handshake and best-effort delete', () async {
      var deleted = false;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.contains('/upload/v1beta/files')) {
          return http.Response(
            '',
            200,
            headers: {
              'x-goog-upload-url':
                  'https://generativelanguage.googleapis.com/upload/session/abc',
            },
          );
        }
        if (request.method == 'POST' &&
            request.url.path.contains('/upload/session/abc')) {
          return http.Response(
            jsonEncode({
              'file': {
                'name': 'files/12345',
                'uri': 'https://generativelanguage.googleapis.com/v1beta/files/12345',
                'mimeType': 'audio/wav',
              },
            }),
            200,
          );
        }
        if (request.method == 'DELETE' &&
            request.url.path.endsWith('/v1beta/files/12345')) {
          deleted = true;
          return http.Response('', 200);
        }
        return http.Response('unexpected', 500);
      });

      final filesClient = GeminiFilesClient(httpClient: client);
      final uploaded = await filesClient.uploadBytes(
        apiKey: 'AIzaSyKey',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        mimeType: 'audio/wav',
        displayName: 'sample.wav',
      );
      expect(uploaded.name, 'files/12345');
      expect(uploaded.uri, contains('files/12345'));

      await filesClient.deleteFile(apiKey: 'AIzaSyKey', fileName: uploaded.name);
      expect(deleted, isTrue);
    });
  });

  group('Task 2.3 - GeminiTranscribeClient & TranscriptParagraphGrouper', () {
    test('groups word timestamps on pause gap >= 1.5s', () {
      const grouper = TranscriptParagraphGrouper();
      final segments = grouper.groupWords(const [
        WordTimestamp(
          word: 'Good',
          startTime: Duration(seconds: 0),
          endTime: Duration(milliseconds: 400),
        ),
        WordTimestamp(
          word: 'morning.',
          startTime: Duration(milliseconds: 500),
          endTime: Duration(seconds: 1),
        ),
        WordTimestamp(
          word: 'Next',
          startTime: Duration(seconds: 4),
          endTime: Duration(milliseconds: 4500),
        ),
        WordTimestamp(
          word: 'item.',
          startTime: Duration(milliseconds: 4600),
          endTime: Duration(seconds: 5),
        ),
      ]);

      expect(segments, hasLength(2));
      expect(segments[0].formattedTimestamp, '00:00');
      expect(segments[0].text, 'Good morning.');
      expect(segments[1].formattedTimestamp, '00:04');
      expect(segments[1].text, 'Next item.');
    });

    test('sends verbatim/smart configs and cleans up uploaded file on error',
        () async {
      var deleteCalled = false;
      final client = MockClient((request) async {
        if (request.url.path.contains('/upload/v1beta/files')) {
          return http.Response(
            '',
            200,
            headers: {
              'x-goog-upload-url':
                  'https://generativelanguage.googleapis.com/upload/session/xyz',
            },
          );
        }
        if (request.url.path.contains('/upload/session/xyz')) {
          return http.Response(
            jsonEncode({
              'file': {
                'name': 'files/temp99',
                'uri': 'https://generativelanguage.googleapis.com/v1beta/files/temp99',
                'mimeType': 'audio/wav',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/v1beta/interactions')) {
          expect(request.headers['Api-Revision'], '2026-05-20');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['model'], 'gemini-3.5-transcribe');
          final inputList = body['input'] as List<dynamic>;
          final audioInput = inputList.first as Map<String, dynamic>;
          expect(audioInput['type'], 'audio');
          expect(audioInput['uri'], isNotEmpty);
          expect(audioInput['mime_type'], isNotEmpty);

          final mode =
              (body['generation_config'] as Map<String, dynamic>)['transcription_config']
                  as Map<String, dynamic>;
          if (mode['mode'] == 'smart') {
            return http.Response(
              jsonEncode({
                'outputs': [
                  {'type': 'text', 'text': 'Cleaned paragraph one.\n\nParagraph two.'},
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'outputs': [
                {
                  'type': 'text',
                  'text': 'Hello world. Next section.',
                  'annotations': [
                    {
                      'type': 'word_info',
                      'text': 'Hello',
                      'start_offset': '0.0s',
                      'end_offset': '0.4s',
                    },
                    {
                      'type': 'word_info',
                      'text': 'world.',
                      'start_offset': '0.5s',
                      'end_offset': '1.0s',
                    },
                    {
                      'type': 'word_info',
                      'text': 'Next',
                      'start_offset': '3.5s',
                      'end_offset': '3.9s',
                    },
                    {
                      'type': 'word_info',
                      'text': 'section.',
                      'start_offset': '4.0s',
                      'end_offset': '4.5s',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'DELETE' &&
            request.url.path.endsWith('/v1beta/files/temp99')) {
          deleteCalled = true;
          return http.Response('', 200);
        }
        return http.Response('not found', 404);
      });

      final tmpDir = await Directory.systemTemp.createTemp('transaudio_test');
      addTearDown(() => tmpDir.delete(recursive: true));
      final audioFile = File('${tmpDir.path}/clip.wav')
        ..writeAsBytesSync([0, 1, 2, 3]);

      final transcribeClient = GeminiTranscribeClient(httpClient: client);
      final verbatimRes = await transcribeClient.transcribeLocalFile(
        apiKey: 'AIzaSyKey',
        file: audioFile,
        mimeType: 'audio/wav',
        displayName: 'clip.wav',
        mode: TranscriptionMode.verbatim,
      );
      expect(verbatimRes.segments, hasLength(2));
      expect(verbatimRes.segments.first.formattedTimestamp, '00:00');
      expect(verbatimRes.segments.last.formattedTimestamp, '00:03');
      expect(deleteCalled, isTrue);

      final smartRes = await transcribeClient.transcribeFileUri(
        apiKey: 'AIzaSyKey',
        fileUri: 'https://example.com/file',
        mode: TranscriptionMode.smart,
      );
      expect(smartRes.segments, hasLength(2));
      expect(smartRes.segments.first.text, 'Cleaned paragraph one.');
    });

    test('throws E5 No Speech Detected when response text is empty', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'outputs': []}), 200),
      );
      final transcribeClient = GeminiTranscribeClient(httpClient: client);

      expect(
        () => transcribeClient.transcribeFileUri(
          apiKey: 'AIzaSyKey',
          fileUri: 'https://example.com/silent',
          mode: TranscriptionMode.verbatim,
        ),
        throwsA(
          isA<GeminiApiException>().having(
            (e) => e.error.code,
            'code',
            AppErrorCode.e5NoSpeech,
          ),
        ),
      );
    });
  });
}
