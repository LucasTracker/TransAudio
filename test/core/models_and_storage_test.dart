import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/storage/app_storage.dart';

void main() {
  group('Domain models', () {
    test('formats durations as MM:SS and derives clean default titles', () {
      expect(const Duration(seconds: 0).toMmSs(), '00:00');
      expect(const Duration(minutes: 4, seconds: 18).toMmSs(), '04:18');

      const staged = StagedAudioFile(
        filePath: '/tmp/product-sync-q3.m4a',
        fileName: 'product-sync-q3.m4a',
        mimeType: 'audio/mp4',
        sizeBytes: 6710886,
        duration: Duration(minutes: 4, seconds: 18),
      );
      expect(staged.defaultTitle, 'Product Sync Q3');
      expect(staged.formattedSize, '6.4 MB');
      expect(staged.formattedDuration, '04:18');
    });

    test('formats fullCopyText differently for verbatim vs smart mode', () {
      final verbatim = TranscriptSession(
        id: '1',
        title: 'Sync',
        createdAt: DateTime(2026, 12, 18),
        duration: const Duration(minutes: 2),
        mode: TranscriptionMode.verbatim,
        segments: const [
          TranscriptSegment(
            startTime: Duration.zero,
            text: 'Good morning everyone.',
          ),
          TranscriptSegment(
            startTime: Duration(seconds: 48),
            text: 'Chunks settle quickly.',
          ),
        ],
      );
      expect(
        verbatim.fullCopyText,
        '[00:00] Good morning everyone.\n\n[00:48] Chunks settle quickly.',
      );

      final smart = TranscriptSession(
        id: '2',
        title: 'Sync',
        createdAt: DateTime(2026, 12, 18),
        duration: const Duration(minutes: 2),
        mode: TranscriptionMode.smart,
        segments: const [
          TranscriptSegment(
            startTime: Duration.zero,
            text: 'Clean prose paragraph.',
          ),
        ],
      );
      expect(smart.fullCopyText, 'Clean prose paragraph.');
    });
  });

  group('Storage and AppConfigNotifier', () {
    test('handles secure key CRUD, profile, mode, and Demo Mode toggle',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final keyStore = InMemoryKeyStore();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          keyStorageProvider.overrideWithValue(keyStore),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appConfigProvider.notifier);
      await notifier.hydrate();

      expect(container.read(appConfigProvider).isLoaded, isTrue);
      expect(container.read(appConfigProvider).hasWorkspaceAccess, isFalse);

      // Save profile
      await notifier.saveProfile(
        const UserProfile(fullName: 'Maya Lin', avatarPath: '/tmp/maya.jpg'),
      );
      expect(container.read(appConfigProvider).profile?.fullName, 'Maya Lin');
      expect(prefs.getString('transaudio_profile_name'), 'Maya Lin');

      // Enable Demo Mode
      await notifier.enableDemoMode();
      var state = container.read(appConfigProvider);
      expect(state.isDemoMode, isTrue);
      expect(state.keyStatus, KeyStatus.demoMode);
      expect(state.hasWorkspaceAccess, isTrue);

      // Save real API key -> disables Demo Mode
      await notifier.saveApiKey('AIzaSyTestKey123');
      state = container.read(appConfigProvider);
      expect(state.hasApiKey, isTrue);
      expect(state.isDemoMode, isFalse);
      expect(state.keyStatus, KeyStatus.active);
      expect(await keyStore.readApiKey(), 'AIzaSyTestKey123');

      // Switch transcription mode
      await notifier.setTranscriptionMode(TranscriptionMode.smart);
      expect(
        container.read(appConfigProvider).transcriptionMode,
        TranscriptionMode.smart,
      );

      // Delete API key
      await notifier.deleteApiKey();
      state = container.read(appConfigProvider);
      expect(state.hasApiKey, isFalse);
      expect(state.keyRemoved, isTrue);
      expect(state.keyStatus, KeyStatus.removed);
      expect(await keyStore.readApiKey(), isNull);
    });
  });
}
