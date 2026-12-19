import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:transaudio/core/models/transaudio_models.dart';

class UploadedGeminiFile {
  const UploadedGeminiFile({
    required this.uri,
    required this.name,
    required this.mimeType,
  });

  final String uri;
  final String name;
  final String mimeType;
}

class GeminiApiException implements Exception {
  const GeminiApiException(this.error);

  final AppError error;

  @override
  String toString() =>
      'GeminiApiException(${error.code.name}: ${error.diagnostic})';
}

typedef FileBytesReader = Future<Uint8List> Function(File file);

/// Resumable audio upload and cleanup client for the Gemini Files API (`v1beta`).
class GeminiFilesClient {
  GeminiFilesClient({
    http.Client? httpClient,
    FileBytesReader? readFileBytes,
  }) : _client = httpClient ?? http.Client(),
       _readFileBytes = readFileBytes ?? ((file) => file.readAsBytes());

  static final Uri _uploadStartUri = Uri.parse(
    'https://generativelanguage.googleapis.com/upload/v1beta/files',
  );

  final http.Client _client;
  final FileBytesReader _readFileBytes;

  Future<UploadedGeminiFile> uploadBytes({
    required String apiKey,
    required Uint8List bytes,
    required String mimeType,
    required String displayName,
  }) async {
    try {
      // Step 1: Initiate resumable upload session.
      final startResponse = await _client
          .post(
            _uploadStartUri,
            headers: {
              'x-goog-api-key': apiKey,
              'X-Goog-Upload-Protocol': 'resumable',
              'X-Goog-Upload-Command': 'start',
              'X-Goog-Upload-Header-Content-Length': '${bytes.length}',
              'X-Goog-Upload-Header-Content-Type': mimeType,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'file': {'display_name': displayName},
            }),
          )
          .timeout(const Duration(seconds: 30));

      _throwIfHttpError(startResponse, fileName: displayName, progress: 15);

      final uploadUrl = _findHeaderIgnoreCase(
        startResponse.headers,
        'x-goog-upload-url',
      );
      if (uploadUrl == null || uploadUrl.isEmpty) {
        throw GeminiApiException(
          AppError(
            code: AppErrorCode.e4Interrupted,
            fileName: displayName,
            savedProgressPercent: 15,
            diagnostic: 'UPLOAD_INIT_MISSING_URL',
            detail: 'Gemini Files API did not return a resumable upload URL.',
          ),
        );
      }

      // Step 2: Upload audio payload and finalize.
      final uploadResponse = await _client
          .post(
            Uri.parse(uploadUrl),
            headers: {
              'Content-Length': '${bytes.length}',
              'X-Goog-Upload-Offset': '0',
              'X-Goog-Upload-Command': 'upload, finalize',
            },
            body: bytes,
          )
          .timeout(const Duration(minutes: 2));

      _throwIfHttpError(uploadResponse, fileName: displayName, progress: 55);

      final decoded = jsonDecode(uploadResponse.body);
      final fileObj = decoded is Map<String, dynamic>
          ? (decoded['file'] as Map<String, dynamic>? ?? decoded)
          : <String, dynamic>{};

      final uri = fileObj['uri'] as String?;
      final name = fileObj['name'] as String?;
      final returnedMime = fileObj['mimeType'] as String? ?? mimeType;
      final state = fileObj['state'] as String?;

      if (uri == null || uri.isEmpty || name == null || name.isEmpty) {
        throw GeminiApiException(
          AppError(
            code: AppErrorCode.e4Interrupted,
            fileName: displayName,
            savedProgressPercent: 55,
            diagnostic: 'UPLOAD_MALFORMED_RESPONSE',
            detail: 'Gemini Files API returned an incomplete file reference.',
          ),
        );
      }

      if (state == 'PROCESSING') {
        await _waitUntilActive(
          apiKey: apiKey,
          fileName: name,
          displayName: displayName,
        );
      }

      return UploadedGeminiFile(uri: uri, name: name, mimeType: returnedMime);
    } on GeminiApiException {
      rethrow;
    } on TimeoutException {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e4Interrupted,
          fileName: displayName,
          savedProgressPercent: 35,
          diagnostic: 'UPLOAD_TIMEOUT',
          detail:
              'Uploading your audio timed out. Your recording is still staged and ready to retry.',
        ),
      );
    } on SocketException {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e4Interrupted,
          fileName: displayName,
          savedProgressPercent: 35,
          diagnostic: 'NETWORK_DISCONNECTED',
          detail:
              'The connection to Gemini dropped during upload. Your recording is still staged.',
        ),
      );
    }
  }

  Future<UploadedGeminiFile> uploadFile({
    required String apiKey,
    required File file,
    required String mimeType,
    required String displayName,
  }) async {
    final bytes = await _readFileBytes(file);
    return uploadBytes(
      apiKey: apiKey,
      bytes: bytes,
      mimeType: mimeType,
      displayName: displayName,
    );
  }

  Future<void> _waitUntilActive({
    required String apiKey,
    required String fileName,
    required String displayName,
  }) async {
    final normalized = fileName.startsWith('files/')
        ? fileName
        : 'files/$fileName';
    final statusUri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/$normalized',
    );
    for (var attempt = 0; attempt < 25; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      final res = await _client
          .get(statusUri, headers: {'x-goog-api-key': apiKey})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) continue;
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        final state = decoded['state'] as String?;
        if (state == 'ACTIVE') return;
        if (state == 'FAILED') {
          throw GeminiApiException(
            AppError(
              code: AppErrorCode.e3UnsupportedFile,
              fileName: displayName,
              diagnostic: 'FILE_PROCESSING_FAILED',
              detail:
                  'Gemini could not decode this audio file. Try converting it to WAV or standard MP3.',
            ),
          );
        }
      }
    }
  }

  /// Best-effort cleanup of temporary uploaded audio in Gemini Files API.
  Future<void> deleteFile({
    required String apiKey,
    required String fileName,
  }) async {
    final normalized = fileName.startsWith('files/')
        ? fileName
        : 'files/$fileName';
    final deleteUri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/$normalized',
    );
    try {
      await _client
          .delete(deleteUri, headers: {'x-goog-api-key': apiKey})
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Best-effort cleanup: never fail transcription if delete fails.
    }
  }

  void _throwIfHttpError(
    http.Response response, {
    required String fileName,
    required int progress,
  }) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    if (response.statusCode == 401 ||
        response.statusCode == 403 ||
        response.statusCode == 429) {
      throw GeminiApiException(
        AppError(
          code: AppErrorCode.e1InvalidKey,
          fileName: fileName,
          diagnostic: 'HTTP ${response.statusCode} · API_KEY_REJECTED',
          detail:
              'This key appears invalid, revoked, or out of quota. Update it to continue transcribing.',
        ),
      );
    }

    throw GeminiApiException(
      AppError(
        code: AppErrorCode.e4Interrupted,
        fileName: fileName,
        savedProgressPercent: progress,
        diagnostic: 'HTTP ${response.statusCode} · UPLOAD_FAILED',
        detail:
            'The upload to Gemini was interrupted. Your recording is still staged and ready to retry.',
      ),
    );
  }

  String? _findHeaderIgnoreCase(Map<String, String> headers, String key) {
    final target = key.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) return entry.value;
    }
    return null;
  }
}
