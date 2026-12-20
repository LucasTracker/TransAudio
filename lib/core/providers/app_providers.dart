import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/storage/app_storage.dart';
import 'package:transaudio/core/storage/saved_transcripts_store.dart';
import 'package:transaudio/services/service_providers.dart';

/// Overridden in `main.dart` and tests with the initialized SharedPreferences.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final keyStorageProvider = Provider<KeyStorage>((ref) {
  return FlutterSecureKeyStore();
});

final localPrefsStoreProvider = Provider<LocalPrefsStore>((ref) {
  return LocalPrefsStore(ref.watch(sharedPreferencesProvider));
});

final savedTranscriptsStoreProvider = Provider<SavedTranscriptsStore>((ref) {
  return SavedTranscriptsStore(ref.watch(sharedPreferencesProvider));
});

@immutable
class AppConfigState {
  const AppConfigState({
    this.isLoaded = false,
    this.profile,
    this.apiKey,
    this.onboardingComplete = false,
    this.isDemoMode = false,
    this.keyRemoved = false,
    this.transcriptionMode = TranscriptionMode.verbatim,
  });

  final bool isLoaded;
  final UserProfile? profile;
  final String? apiKey;
  final bool onboardingComplete;
  final bool isDemoMode;
  final bool keyRemoved;
  final TranscriptionMode transcriptionMode;

  bool get hasApiKey => apiKey != null && apiKey!.trim().isNotEmpty;

  bool get hasWorkspaceAccess =>
      onboardingComplete && (hasApiKey || isDemoMode);

  KeyStatus get keyStatus {
    if (hasApiKey) return KeyStatus.active;
    if (isDemoMode) return KeyStatus.demoMode;
    return KeyStatus.removed;
  }

  AppConfigState copyWith({
    bool? isLoaded,
    UserProfile? profile,
    String? apiKey,
    bool clearApiKey = false,
    bool? onboardingComplete,
    bool? isDemoMode,
    bool? keyRemoved,
    TranscriptionMode? transcriptionMode,
  }) {
    return AppConfigState(
      isLoaded: isLoaded ?? this.isLoaded,
      profile: profile ?? this.profile,
      apiKey: clearApiKey ? null : (apiKey ?? this.apiKey),
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      keyRemoved: keyRemoved ?? this.keyRemoved,
      transcriptionMode: transcriptionMode ?? this.transcriptionMode,
    );
  }
}

class AppConfigNotifier extends Notifier<AppConfigState> {
  @override
  AppConfigState build() {
    final prefs = ref.watch(localPrefsStoreProvider);
    return AppConfigState(
      isLoaded: false,
      profile: prefs.readProfile(),
      onboardingComplete: prefs.readOnboardingComplete(),
      isDemoMode: prefs.readDemoMode(),
      keyRemoved: prefs.readKeyRemoved(),
      transcriptionMode: prefs.readTranscriptionMode(),
    );
  }

  /// Hydrates encrypted API key from secure storage at startup.
  Future<void> hydrate() async {
    final keyStorage = ref.read(keyStorageProvider);
    final prefs = ref.read(localPrefsStoreProvider);
    final key = await keyStorage.readApiKey();
    state = AppConfigState(
      isLoaded: true,
      profile: prefs.readProfile(),
      apiKey: (key != null && key.trim().isNotEmpty) ? key.trim() : null,
      onboardingComplete: prefs.readOnboardingComplete(),
      isDemoMode: prefs.readDemoMode(),
      keyRemoved: prefs.readKeyRemoved(),
      transcriptionMode: prefs.readTranscriptionMode(),
    );
  }

  Future<void> saveProfile(UserProfile profile) async {
    final trimmed = profile.fullName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Display name cannot be empty');
    }
    final normalized = profile.copyWith(fullName: trimmed);
    await ref.read(localPrefsStoreProvider).writeProfile(normalized);
    state = state.copyWith(profile: normalized);
  }

  Future<void> saveApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('API key cannot be empty');
    }
    final keyStorage = ref.read(keyStorageProvider);
    final prefs = ref.read(localPrefsStoreProvider);
    await keyStorage.writeApiKey(trimmed);
    await prefs.writeDemoMode(false);
    await prefs.writeKeyRemoved(false);
    state = state.copyWith(
      apiKey: trimmed,
      isDemoMode: false,
      keyRemoved: false,
    );
  }

  Future<void> deleteApiKey() async {
    final keyStorage = ref.read(keyStorageProvider);
    final prefs = ref.read(localPrefsStoreProvider);
    await keyStorage.deleteApiKey();
    await prefs.writeDemoMode(false);
    await prefs.writeKeyRemoved(true);
    state = state.copyWith(
      clearApiKey: true,
      isDemoMode: false,
      keyRemoved: true,
    );
  }

  Future<void> enableDemoMode({bool markOnboardingComplete = true}) async {
    final prefs = ref.read(localPrefsStoreProvider);
    await prefs.writeDemoMode(true);
    await prefs.writeKeyRemoved(false);
    if (markOnboardingComplete) {
      await prefs.writeOnboardingComplete(true);
    }
    if (state.profile == null) {
      const demoProfile = UserProfile(fullName: 'Portfolio Reviewer');
      await prefs.writeProfile(demoProfile);
      state = state.copyWith(profile: demoProfile);
    }
    state = state.copyWith(
      isDemoMode: true,
      keyRemoved: false,
      onboardingComplete: markOnboardingComplete
          ? true
          : state.onboardingComplete,
    );
  }

  Future<void> completeOnboarding() async {
    await ref.read(localPrefsStoreProvider).writeOnboardingComplete(true);
    state = state.copyWith(onboardingComplete: true);
  }

  Future<void> setTranscriptionMode(TranscriptionMode mode) async {
    await ref.read(localPrefsStoreProvider).writeTranscriptionMode(mode);
    state = state.copyWith(transcriptionMode: mode);
  }
}

final appConfigProvider = NotifierProvider<AppConfigNotifier, AppConfigState>(
  AppConfigNotifier.new,
);

class StagedAudioNotifier extends Notifier<StagedAudioFile?> {
  @override
  StagedAudioFile? build() => null;

  void stage(StagedAudioFile file) => state = file;
  void clear() => state = null;
}

final stagedAudioProvider =
    NotifierProvider<StagedAudioNotifier, StagedAudioFile?>(
      StagedAudioNotifier.new,
    );

class SavedTranscriptsNotifier extends Notifier<List<TranscriptSession>> {
  @override
  List<TranscriptSession> build() {
    return ref.watch(savedTranscriptsStoreProvider).readAll();
  }

  Future<void> saveOrUpdate(TranscriptSession session) async {
    final updated = [
      session,
      ...state.where((item) => item.id != session.id),
    ];
    updated.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = updated;
    await ref.read(savedTranscriptsStoreProvider).writeAll(updated);
  }

  Future<void> deleteById(String id) async {
    TranscriptSession? removed;
    for (final item in state) {
      if (item.id == id) {
        removed = item;
        break;
      }
    }
    final updated = state.where((item) => item.id != id).toList();
    state = updated;
    await ref.read(savedTranscriptsStoreProvider).writeAll(updated);

    if (removed != null) {
      _cleanupOrphanedRecordingFile(removed, remaining: updated);
    }
  }

  void _cleanupOrphanedRecordingFile(
    TranscriptSession removed, {
    required List<TranscriptSession> remaining,
  }) {
    if (removed.isAssetAudio) return;
    final audioPath = removed.audioFilePath;
    if (audioPath == null || audioPath.trim().isEmpty) return;

    final normalized = audioPath.replaceAll('\\', '/');
    final isManagedRecording =
        normalized.contains('/recordings/') &&
        !normalized.endsWith('/recordings/');
    if (!isManagedRecording) return;

    final stillReferenced = remaining.any((s) => s.audioFilePath == audioPath);
    if (stillReferenced) return;

    try {
      final file = File(audioPath);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Best-effort cleanup; ignore missing or inaccessible files.
    }
  }
}

final savedTranscriptsProvider =
    NotifierProvider<SavedTranscriptsNotifier, List<TranscriptSession>>(
      SavedTranscriptsNotifier.new,
    );

class LastRemovedSessionNotifier extends Notifier<TranscriptSession?> {
  @override
  TranscriptSession? build() => null;

  void setRemoved(TranscriptSession session) => state = session;
  void clear() => state = null;
}

final lastRemovedSessionProvider =
    NotifierProvider<LastRemovedSessionNotifier, TranscriptSession?>(
      LastRemovedSessionNotifier.new,
    );

class ActiveSessionNotifier extends Notifier<TranscriptSession?> {
  @override
  TranscriptSession? build() => null;

  void setSession(TranscriptSession session) => state = session;

  void renameTitle(String newTitle) {
    final trimmed = newTitle.trim();
    if (state == null || trimmed.isEmpty) return;
    final renamed = state!.copyWith(title: trimmed);
    state = renamed;
    ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(renamed);
    unawaited(
      ref.read(audioPlayerProvider).updateSessionMetadata(
        renamed,
        ownerName: ref.read(appConfigProvider).profile?.fullName,
      ),
    );
  }

  void clear() => state = null;
}

final activeSessionProvider =
    NotifierProvider<ActiveSessionNotifier, TranscriptSession?>(
      ActiveSessionNotifier.new,
    );

class LastErrorNotifier extends Notifier<AppError?> {
  @override
  AppError? build() => null;

  void setError(AppError error) => state = error;
  void clear() => state = null;
}

final lastErrorProvider = NotifierProvider<LastErrorNotifier, AppError?>(
  LastErrorNotifier.new,
);
