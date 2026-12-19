import 'package:path/path.dart' as p;
import 'package:transaudio/core/models/transaudio_models.dart';

class FileValidationResult {
  const FileValidationResult.valid(this.mimeType)
    : isValid = true,
      error = null;
  const FileValidationResult.invalid(this.error)
    : isValid = false,
      mimeType = null;

  final bool isValid;
  final String? mimeType;
  final AppError? error;
}

/// Validates imported audio formats and duration caps for Gemini 3.5 Transcribe.
class FileValidator {
  static const Map<String, String> supportedExtensions = {
    '.wav': 'audio/wav',
    '.mp3': 'audio/mp3',
    '.m4a': 'audio/aac',
    '.aac': 'audio/aac',
    '.ogg': 'audio/ogg',
    '.flac': 'audio/flac',
    '.aiff': 'audio/aiff',
    '.aif': 'audio/aiff',
    '.mpeg': 'audio/mpeg',
    '.mpga': 'audio/mpeg',
  };

  static const Set<String> supportedMimeTypes = {
    'audio/wav',
    'audio/x-wav',
    'audio/wave',
    'audio/mp3',
    'audio/mpeg',
    'audio/mp4',
    'audio/x-m4a',
    'audio/m4a',
    'audio/aac',
    'audio/ogg',
    'audio/flac',
    'audio/x-flac',
    'audio/aiff',
    'audio/x-aiff',
  };

  FileValidationResult validate({
    required String fileName,
    String? mimeType,
    Duration? duration,
    required TranscriptionMode mode,
  }) {
    final ext = p.extension(fileName).toLowerCase();
    final normalizedMime = mimeType?.toLowerCase().trim();

    String? resolvedMime;
    if (supportedExtensions.containsKey(ext)) {
      resolvedMime = supportedExtensions[ext];
    } else if (normalizedMime != null &&
        supportedMimeTypes.contains(normalizedMime)) {
      resolvedMime = normalizedMime == 'audio/x-m4a' ||
              normalizedMime == 'audio/m4a' ||
              normalizedMime == 'audio/mp4'
          ? 'audio/aac'
          : normalizedMime;
    }

    if (resolvedMime == null) {
      return FileValidationResult.invalid(
        AppError(
          code: AppErrorCode.e3UnsupportedFile,
          fileName: fileName,
          diagnostic: 'UNSUPPORTED_FORMAT · ${ext.isEmpty ? 'UNKNOWN' : ext.toUpperCase()}',
          detail:
              'Supported audio formats are WAV, MP3, M4A, AAC, OGG, FLAC, AIFF, and MPEG.',
        ),
      );
    }

    final maxDuration = mode.maxAudioDuration;
    if (duration != null && duration > maxDuration) {
      return FileValidationResult.invalid(
        AppError(
          code: AppErrorCode.e3UnsupportedFile,
          fileName: fileName,
          diagnostic:
              'DURATION_EXCEEDED · ${duration.toMmSs()} > ${maxDuration.toMmSs()}',
          detail: mode == TranscriptionMode.verbatim
              ? 'Verbatim mode with word timestamps supports up to 30 minutes. Switch to Smart Clean in Preferences for files up to 60 minutes.'
              : 'Gemini 3.5 Transcribe supports audio files up to 60 minutes per request.',
        ),
      );
    }

    return FileValidationResult.valid(resolvedMime);
  }
}
