import 'package:flutter_test/flutter_test.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';

void main() {
  group('AudioPlayerContract & FakeAudioPlayerService', () {
    final songA = TranscriptSession(
      id: 'song-a',
      title: 'Midnight Echoes (Acoustic)',
      createdAt: DateTime(2026, 12, 19),
      duration: const Duration(minutes: 3, seconds: 42),
      mode: TranscriptionMode.verbatim,
      sourceKind: TranscriptSourceKind.song,
      audioFilePath: '/tmp/midnight.mp3',
      segments: const [
        TranscriptSegment(
          startTime: Duration.zero,
          text: 'Soft acoustic strings open.',
        ),
        TranscriptSegment(
          startTime: Duration(minutes: 1, seconds: 14),
          text: 'Cobalt light spills across the floor.',
        ),
      ],
    );

    final songB = TranscriptSession(
      id: 'song-b',
      title: 'Morning Harbor',
      createdAt: DateTime(2026, 12, 19),
      duration: const Duration(minutes: 2),
      mode: TranscriptionMode.smart,
      sourceKind: TranscriptSourceKind.voice,
      audioFilePath: '/tmp/harbor.wav',
      segments: const [
        TranscriptSegment(
          startTime: Duration.zero,
          text: 'Morning harbor reflection without timestamps.',
        ),
      ],
    );

    test('loadSession reuses active session without resetting position', () async {
      final player = FakeAudioPlayerService();
      addTearDown(player.dispose);

      await player.loadSession(songA, ownerName: 'Maya Lin');
      expect(player.loadSessionCalls, 1);
      expect(player.currentState.loadedSessionId, 'song-a');
      expect(player.currentState.sessionTitle, 'Midnight Echoes (Acoustic)');
      expect(player.currentState.sessionSubtitle, 'Saved Song · Maya Lin');
      expect(player.currentState.activeCueText, 'Soft acoustic strings open.');
      expect(player.currentState.activeCueTimestamp, '00:00');

      await player.play();
      await player.seek(const Duration(minutes: 1, seconds: 14));
      expect(player.currentState.activeSegmentIndex, 1);
      expect(
        player.currentState.activeCueText,
        'Cobalt light spills across the floor.',
      );
      expect(player.currentState.activeCueTimestamp, '01:14');

      // Reloading the same session preserves position and playing state.
      await player.loadSession(songA, ownerName: 'Maya Lin');
      expect(player.loadSessionCalls, 1);
      expect(player.currentState.isPlaying, isTrue);
      expect(
        player.currentState.position,
        const Duration(minutes: 1, seconds: 14),
      );

      // Switching to song B loads fresh at 00:00 and clears Verbatim timestamp.
      await player.loadSession(songB, ownerName: 'Maya Lin');
      expect(player.loadSessionCalls, 2);
      expect(player.currentState.loadedSessionId, 'song-b');
      expect(player.currentState.position, Duration.zero);
      expect(player.currentState.activeCueTimestamp, isNull);
    });

    test('skipForward and skipBackward clamp within track bounds', () async {
      final player = FakeAudioPlayerService();
      addTearDown(player.dispose);

      await player.loadSession(songA);
      await player.skipBackward();
      expect(player.currentState.position, Duration.zero);

      await player.seek(const Duration(minutes: 1, seconds: 14));
      await player.skipForward();
      expect(
        player.currentState.position,
        const Duration(minutes: 1, seconds: 24),
      );
      await player.skipBackward();
      expect(
        player.currentState.position,
        const Duration(minutes: 1, seconds: 14),
      );

      await player.seek(const Duration(minutes: 3, seconds: 38));
      await player.skipForward();
      expect(
        player.currentState.position,
        const Duration(minutes: 3, seconds: 42),
      );
    });

    test('updateSessionMetadata syncs renamed title and stop clears session', () async {
      final player = FakeAudioPlayerService();
      addTearDown(player.dispose);

      await player.loadSession(songA, ownerName: 'Maya Lin');
      await player.play();

      final renamed = songA.copyWith(title: 'Midnight Echoes (Live)');
      await player.updateSessionMetadata(renamed);
      expect(player.currentState.sessionTitle, 'Midnight Echoes (Live)');
      expect(player.currentState.isPlaying, isTrue);

      await player.stop();
      expect(player.stopCalls, 1);
      expect(player.currentState.isLoaded, isFalse);
      expect(player.currentState.isPlaying, isFalse);
      expect(player.currentState.loadedSessionId, isNull);
    });
  });
}
