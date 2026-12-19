import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:transaudio/core/models/transaudio_models.dart';

class KeyValidationResult {
  const KeyValidationResult.valid() : isValid = true, error = null;
  const KeyValidationResult.invalid(this.error) : isValid = false;

  final bool isValid;
  final AppError? error;
}

/// Validates a BYOK Gemini API key with a zero-token model metadata call.
class GeminiKeyValidator {
  GeminiKeyValidator({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  static final Uri _modelEndpoint = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-transcribe',
  );

  final http.Client _client;

  Future<KeyValidationResult> validate(
    String apiKey, {
    bool isOnboarding = false,
  }) async {
    final trimmed = apiKey.trim();
    final authErrorCode = isOnboarding
        ? AppErrorCode.e8OnboardingKeyError
        : AppErrorCode.e1InvalidKey;

    if (trimmed.isEmpty) {
      return KeyValidationResult.invalid(
        AppError(
          code: authErrorCode,
          diagnostic: 'EMPTY_KEY · MISSING_CREDENTIAL',
          detail: 'Enter a valid Gemini API key before continuing.',
        ),
      );
    }

    try {
      final response = await _client
          .get(
            _modelEndpoint,
            headers: {
              'x-goog-api-key': trimmed,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return const KeyValidationResult.valid();
      }

      final reason = _extractApiReason(response.body);
      final diagnostic = switch (response.statusCode) {
        400 => 'HTTP 400 · ${reason ?? 'API_KEY_INVALID'}',
        401 => 'HTTP 401 · ${reason ?? 'API_KEY_INVALID'}',
        403 => 'HTTP 403 · ${reason ?? 'PERMISSION_DENIED'}',
        429 => 'HTTP 429 · ${reason ?? 'RESOURCE_EXHAUSTED'}',
        _ => 'HTTP ${response.statusCode} · ${reason ?? 'VALIDATION_FAILED'}',
      };

      return KeyValidationResult.invalid(
        AppError(
          code: authErrorCode,
          diagnostic: diagnostic,
          detail: response.statusCode == 429
              ? 'This Gemini API key has exceeded its quota. Check your billing or quota limits.'
              : 'This key appears invalid, revoked, or lacks access to Gemini 3.5 Transcribe.',
        ),
      );
    } on TimeoutException {
      return KeyValidationResult.invalid(
        AppError(
          code: authErrorCode,
          diagnostic: 'TIMEOUT · CONNECTION_FAILED',
          detail: 'Could not reach the Gemini API in time. Check your network and try again.',
        ),
      );
    } on SocketException {
      return KeyValidationResult.invalid(
        AppError(
          code: authErrorCode,
          diagnostic: 'OFFLINE · NETWORK_UNREACHABLE',
          detail: 'No internet connection detected while verifying your Gemini API key.',
        ),
      );
    } catch (e) {
      return KeyValidationResult.invalid(
        AppError(
          code: authErrorCode,
          diagnostic: 'CLIENT_ERROR · ${e.runtimeType}',
          detail: 'Could not verify the Gemini API key. Please try again.',
        ),
      );
    }
  }

  String? _extractApiReason(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final status = error['status'];
          if (status is String && status.isNotEmpty) return status;
          final details = error['details'];
          if (details is List && details.isNotEmpty) {
            final first = details.first;
            if (first is Map<String, dynamic> && first['reason'] is String) {
              return first['reason'] as String;
            }
          }
        }
      }
    } catch (_) {
      // Ignore malformed error payloads.
    }
    return null;
  }
}
