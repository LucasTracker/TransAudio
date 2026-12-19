import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';

/// Abstraction over encrypted device-local key storage for testability.
abstract interface class KeyStorage {
  Future<String?> readApiKey();
  Future<void> writeApiKey(String apiKey);
  Future<void> deleteApiKey();
}

class FlutterSecureKeyStore implements KeyStorage {
  FlutterSecureKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _apiKeyField = 'transaudio_gemini_api_key';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readApiKey() => _storage.read(key: _apiKeyField);

  @override
  Future<void> writeApiKey(String apiKey) =>
      _storage.write(key: _apiKeyField, value: apiKey.trim());

  @override
  Future<void> deleteApiKey() => _storage.delete(key: _apiKeyField);
}

class InMemoryKeyStore implements KeyStorage {
  InMemoryKeyStore({String? initialKey}) : _apiKey = initialKey;

  String? _apiKey;

  @override
  Future<String?> readApiKey() async => _apiKey;

  @override
  Future<void> writeApiKey(String apiKey) async {
    _apiKey = apiKey.trim();
  }

  @override
  Future<void> deleteApiKey() async {
    _apiKey = null;
  }
}

/// Non-sensitive local preferences persisted via SharedPreferences.
class LocalPrefsStore {
  LocalPrefsStore(this._prefs);

  static const _kFullName = 'transaudio_profile_name';
  static const _kAvatarPath = 'transaudio_profile_avatar';
  static const _kOnboardingComplete = 'transaudio_onboarding_complete';
  static const _kDemoMode = 'transaudio_demo_mode';
  static const _kKeyRemoved = 'transaudio_key_removed';
  static const _kMode = 'transaudio_transcription_mode';

  final SharedPreferences _prefs;

  UserProfile? readProfile() {
    final name = _prefs.getString(_kFullName);
    if (name == null || name.trim().isEmpty) return null;
    return UserProfile(
      fullName: name,
      avatarPath: _prefs.getString(_kAvatarPath),
    );
  }

  Future<void> writeProfile(UserProfile profile) async {
    await _prefs.setString(_kFullName, profile.fullName.trim());
    if (profile.avatarPath != null && profile.avatarPath!.isNotEmpty) {
      await _prefs.setString(_kAvatarPath, profile.avatarPath!);
    } else {
      await _prefs.remove(_kAvatarPath);
    }
  }

  bool readOnboardingComplete() =>
      _prefs.getBool(_kOnboardingComplete) ?? false;

  Future<void> writeOnboardingComplete(bool value) =>
      _prefs.setBool(_kOnboardingComplete, value);

  bool readDemoMode() => _prefs.getBool(_kDemoMode) ?? false;

  Future<void> writeDemoMode(bool value) => _prefs.setBool(_kDemoMode, value);

  bool readKeyRemoved() => _prefs.getBool(_kKeyRemoved) ?? false;

  Future<void> writeKeyRemoved(bool value) =>
      _prefs.setBool(_kKeyRemoved, value);

  TranscriptionMode readTranscriptionMode() =>
      TranscriptionMode.fromStorage(_prefs.getString(_kMode));

  Future<void> writeTranscriptionMode(TranscriptionMode mode) =>
      _prefs.setString(_kMode, mode.name);
}
