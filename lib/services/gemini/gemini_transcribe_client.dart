import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/gemini/gemini_files_client.dart';
import 'package:transaudio/services/gemini/transcript_paragraph_grouper.dart';

class UnaryTranscriptionResult {
  const UnaryTranscriptionResult({
    required this.segments,
    required this.rawText,
  });

  final List<TranscriptSegment> segments;
  final String rawText;
}

/// Direct HTTPS client for `POST /v1beta/interactions` using `gemini-3.5-transcribe`.
class GeminiTranscribeClient {
  GeminiTranscribeClient({
    http.Client? httpClient,
    GeminiFilesClient? filesClient,
    TranscriptParagraphGrouper? paragraphGrouper,
  }) : _client = httpClient ?? http.Client(),
       _filesClient = filesClient ?? GeminiFilesClient(httpClient: httpClient),
       _grouper = paragraphGrouper ?? const TranscriptParagraphGrouper();

  static final Uri _interactionsEndpoint = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/interactions',
  );

  final http.Client _client;
  final GeminiFilesClient _filesClient;
  final TranscriptParagraphGrouper _grouper;

  /// Uploads [file], transcribes via `gemini-3.5-transcribe`, and deletes the
  /// temporary Gemini Files API artifact in a `finally` block.
  Future<UnaryTranscriptionResult> transcribeLocalFile({
    required String apiKey,
    required File file,
    required String mimeType,
    required String displayName,
    required TranscriptionMode mode,
  }) async {
    final uploaded = await _filesClient.uploadFile(
      apiKey: apiKey,
      file: file,
      mimeType: mimeType,
      displayName: displayName,
    );

    try {
      return await transcribeFileUri(
        apiKey: apiKey,
        fileUri: uploaded.uri,
        mimeType: uploaded.mimeType,
        mode: mode,
        fileName: displayName,
      );
    } finally {
      await _filesClient.deleteFile(apiKey: apiKey, fileName: uploaded.name);
    }
  }

  Future<UnaryTranscriptionResult> transcribeFileUri({
    required String apiKey,
    required String fileUri,
    String mimeType = 'audio/wav',
    required TranscriptionMode mode,
    String? fileName,
  }) async {
    final transcriptionConfig = switch (mode) {
      TranscriptionMode.verbatim => {
        'language_codes': <String>[],
        'mode': {
          'type': 'verbatim',
          'timestamp_granularities': ['word'],
        },
      },
      TranscriptionMode.smart => {
        'language_codes': <String>[],
        'mode': 'smart',
      },
    };

    final payload = {
      'model': 'gemini-3.5-transcribe',
      'input': [
        {
          'type': 'audio',
          'uri': fileUri,
          'mime_type': mimeType,
        },
      ],
      'generation_config': {'transcription_config': transcriptionConfig},
    };

    try {
      final response = await _client
          .post(
            _interactionsEndpoint,
            headers: {
              'x-goog-api-key': apiKey,
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Api-Revision': '2026-05-20',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(minutes: 3));

      if (response.statusCode == 401 ||
          response.statusCode == 403 ||
          response.statusCode == 429) {
        final apiMsg = _extractErrorMessage(response.body);
        throw GeminiApiException(
          AppError(
            code: AppErrorCode.e1InvalidKey,
            fileName: fileName,
            diagnostic: 'HTTP ${response.statusCode} · API_KEY_REJECTED',
            detail:
                apiMsg ??
                'This key appears invalid, revoked, or out of quota. Update it to continue transcribing.',
          ),
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final apiMsg = _extractErrorMessage(response.body);
        throw GeminiApiException(
          AppError(
            code: AppErrorCode.e4Interrupted,
            fileName: fileName,
            savedProgressPercent: 72,
            diagnostic: 'HTTP ${response.statusCode} · TRANSCRIPTION_FAILED',
            detail:
                apiMsg ??
                'Gemini could not finish transcribing this file. Your recording is still staged and ready to retry.',
          ),
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw GeminiApiException(
          AppError(
            code: AppErrorCode.e4Interrupted,
            fileName: fileName,
            savedProgressPercent: 72,
            diagnostic: 'MALFORMED_INTERACTION_RESPONSE',
            detail: 'Unexpected response format returned by Gemini.',
          ),
        );
      }

      return parseInteractionResponse(decoded, mode: mode, fileName: fileName);
    } on GeminiApiException {
      rethrow;
    } on TimeoutException {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e4Interrupted,
          fileName: fileName,
          savedProgressPercent: 72,
          diagnostic: 'TRANSCRIPTION_TIMEOUT',
          detail:
              'The transcription request timed out. Your recording is still staged and ready to retry.',
        ),
      );
    } on SocketException {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e4Interrupted,
          fileName: fileName,
          savedProgressPercent: 72,
          diagnostic: 'NETWORK_DISCONNECTED',
          detail:
              'The connection to Gemini dropped mid-transcription. Your recording is still staged and ready to retry.',
        ),
      );
    }
  }

  /// Defensively parses `v1beta/interactions` text and word annotations.
  UnaryTranscriptionResult parseInteractionResponse(
    Map<String, dynamic> json, {
    required TranscriptionMode mode,
    String? fileName,
  }) {
    final textParts = <String>[];
    final words = <WordTimestamp>[];

    void inspectContentList(dynamic list) {
      if (list is! List) return;
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        final text = item['text'];
        if (text is String && text.trim().isNotEmpty) {
          textParts.add(text.trim());
        }
        _extractWordAnnotations(item['annotations'], words);
        _extractWordAnnotations(item['word_timestamps'], words);
        _extractWordAnnotations(item['words'], words);
      }
    }

    if (json['output_text'] is String &&
        (json['output_text'] as String).trim().isNotEmpty) {
      textParts.add((json['output_text'] as String).trim());
    }
    inspectContentList(json['outputs']);
    if (json['steps'] is List) {
      for (final step in json['steps'] as List) {
        if (step is Map<String, dynamic>) {
          inspectContentList(step['content']);
          inspectContentList(step['outputs']);
        }
      }
    }
    _extractWordAnnotations(json['annotations'], words);
    _extractWordAnnotations(json['word_timestamps'], words);

    final rawText = textParts.join('\n\n').trim();
    if (rawText.isEmpty && words.isEmpty) {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e5NoSpeech,
          fileName: fileName,
          diagnostic: 'EMPTY_TRANSCRIPT',
          detail:
              'No discernible speech was found in this audio. Try recording closer to the microphone or selecting another file.',
        ),
      );
    }

    if (mode == TranscriptionMode.verbatim && words.isNotEmpty) {
      final grouped = _grouper.groupWords(words);
      if (grouped.isNotEmpty) {
        return UnaryTranscriptionResult(
          segments: grouped,
          rawText: rawText.isNotEmpty
              ? rawText
              : grouped.map((s) => s.text).join(' '),
        );
      }
    }

    final paragraphs = rawText
        .split(RegExp(r'\n{2,}'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (paragraphs.isEmpty) {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e5NoSpeech,
          fileName: fileName,
          diagnostic: 'EMPTY_TRANSCRIPT',
          detail: 'No discernible speech was found in this audio.',
        ),
      );
    }

    return UnaryTranscriptionResult(
      segments: paragraphs
          .map((p) => TranscriptSegment(startTime: Duration.zero, text: p))
          .toList(),
      rawText: rawText,
    );
  }

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          final msg = (err['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
        if (decoded['message'] is String) {
          final msg = (decoded['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
      }
    } catch (_) {}
    return null;
  }

  void _extractWordAnnotations(dynamic rawList, List<WordTimestamp> out) {
    if (rawList is! List) return;
    for (final entry in rawList) {
      if (entry is! Map<String, dynamic>) continue;
      final type = entry['type'];
      if (type is String && type.isNotEmpty && type != 'word_info') continue;
      final word =
          (entry['word'] ?? entry['text'] ?? entry['token']) as String?;
      if (word == null || word.trim().isEmpty) continue;
      final start = _parseDuration(
        entry['start_offset'] ?? entry['start_time'] ?? entry['startTime'],
      );
      final end = _parseDuration(
        entry['end_offset'] ?? entry['end_time'] ?? entry['endTime'],
      );
      if (start != null) {
        out.add(
          WordTimestamp(
            word: word,
            startTime: start,
            endTime: end ?? start,
          ),
        );
      }
    }
  }

  Duration? _parseDuration(dynamic value) {
    if (value == null) return null;
    if (value is num) {
      return Duration(milliseconds: (value * 1000).round());
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.endsWith('s')) {
        final secs = double.tryParse(trimmed.substring(0, trimmed.length - 1));
        if (secs != null) {
          return Duration(milliseconds: (secs * 1000).round());
        }
      }
      final secs = double.tryParse(trimmed);
      if (secs != null) {
        return Duration(milliseconds: (secs * 1000).round());
      }
    }
    return null;
  }
}
