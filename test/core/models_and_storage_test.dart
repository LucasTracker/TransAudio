import 'dart:io';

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

  group('SavedTranscriptsNotifier deletion and cleanup', () {
    test(
      'persists deletion, cleans up orphaned /recordings/ files, and preserves shared, asset, and external files',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        final tempRoot = Directory.systemTemp.createTempSync(
          'transaudio_cleanup_test_',
        );
        addTearDown(() {
          if (tempRoot.existsSync()) {
            tempRoot.deleteSync(recursive: true);
          }
        });

        final recordingsDir = Directory('${tempRoot.path}/recordings')
          ..createSync(recursive: true);
        final orphanedFile = File('${recordingsDir.path}/orphan.wav')
          ..writeAsStringSync('audio-1');
        final sharedFile = File('${recordingsDir.path}/shared.wav')
          ..writeAsStringSync('audio-shared');
        final assetLikeFile = File('${recordingsDir.path}/asset.mp3')
          ..writeAsStringSync('asset-audio');
        final externalFile = File('${tempRoot.path}/external.mp3')
          ..writeAsStringSync('external-audio');

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            keyStorageProvider.overrideWithValue(InMemoryKeyStore()),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(savedTranscriptsProvider.notifier);
        final orphanSession = TranscriptSession(
          id: 'orphan-1',
          title: 'Orphan Track',
          createdAt: DateTime(2026, 12, 18),
          duration: const Duration(minutes: 2),
          mode: TranscriptionMode.verbatim,
          audioFilePath: orphanedFile.path,
          segments: const [],
        );
        final sharedA = TranscriptSession(
          id: 'shared-a',
          title: 'Shared A',
          createdAt: DateTime(2026, 12, 18, 1),
          duration: const Duration(minutes: 2),
          mode: TranscriptionMode.verbatim,
          audioFilePath: sharedFile.path,
          segments: const [],
        );
        final sharedB = TranscriptSession(
          id: 'shared-b',
          title: 'Shared B',
          createdAt: DateTime(2026, 12, 18, 2),
          duration: const Duration(minutes: 2),
          mode: TranscriptionMode.verbatim,
          audioFilePath: sharedFile.path,
          segments: const [],
        );
        final assetSession = TranscriptSession(
          id: 'asset-1',
          title: 'Bundled Demo',
          createdAt: DateTime(2026, 12, 18, 3),
          duration: const Duration(minutes: 2),
          mode: TranscriptionMode.verbatim,
          audioFilePath: assetLikeFile.path,
          isAssetAudio: true,
          segments: const [],
        );
        final externalSession = TranscriptSession(
          id: 'external-1',
          title: 'External Track',
          createdAt: DateTime(2026, 12, 18, 4),
          duration: const Duration(minutes: 2),
          mode: TranscriptionMode.verbatim,
          audioFilePath: externalFile.path,
          segments: const [],
        );

        for (final s in [
          orphanSession,
          sharedA,
          sharedB,
          assetSession,
          externalSession,
        ]) {
          await notifier.saveOrUpdate(s);
        }

        // LastRemovedSessionNotifier stores and clears removed metadata
        container.read(lastRemovedSessionProvider.notifier).setRemoved(orphanSession);
        expect(container.read(lastRemovedSessionProvider)?.id, 'orphan-1');
        container.read(lastRemovedSessionProvider.notifier).clear();
        expect(container.read(lastRemovedSessionProvider), isNull);

        // Orphaned app-managed recording file is deleted
        await notifier.deleteById('orphan-1');
        expect(orphanedFile.existsSync(), isFalse);
        expect(
          container.read(savedTranscriptsProvider).any((s) => s.id == 'orphan-1'),
          isFalse,
        );

        // Shared path is preserved while another session references it, then deleted when last reference goes
        await notifier.deleteById('shared-a');
        expect(sharedFile.existsSync(), isTrue);
        await notifier.deleteById('shared-b');
        expect(sharedFile.existsSync(), isFalse);

        // Asset audio and non-/recordings/ external files are never deleted
        await notifier.deleteById('asset-1');
        expect(assetLikeFile.existsSync(), isTrue);
        await notifier.deleteById('external-1');
        expect(externalFile.existsSync(), isTrue);

        // Verify persistence in SharedPreferences
        expect(container.read(savedTranscriptsStoreProvider).readAll(), isEmpty);
      },
    );
  });
}
