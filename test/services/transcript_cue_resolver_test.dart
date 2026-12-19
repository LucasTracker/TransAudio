import 'package:flutter_test/flutter_test.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/services/audio/transcript_cue_resolver.dart';

void main() {
  group('TranscriptCueResolver', () {
    final verbatimSong = TranscriptSession(
      id: 'song-1',
      title: 'Midnight Echoes (Acoustic)',
      createdAt: DateTime(2026, 12, 19),
      duration: const Duration(minutes: 3, seconds: 42),
      mode: TranscriptionMode.verbatim,
      sourceKind: TranscriptSourceKind.song,
      segments: const [
        TranscriptSegment(
          startTime: Duration.zero,
          text: 'Soft acoustic strings open in the quiet room.',
        ),
        TranscriptSegment(
          startTime: Duration(seconds: 45),
          text: 'Paper lanterns sway   above\nthe street.',
        ),
        TranscriptSegment(
          startTime: Duration(minutes: 1, seconds: 14),
          text:
              'And the cobalt light spills across the floor while the quiet hum carries softly through the doorway into the morning air beyond the hill.',
        ),
      ],
    );

    test('resolves active timestamped cue and normalizes whitespace', () {
      final cue0 = TranscriptCueResolver.resolve(
        verbatimSong,
        const Duration(seconds: 10),
      );
      expect(cue0.segmentIndex, 0);
      expect(cue0.formattedTimestamp, '00:00');
      expect(
        cue0.notificationLine,
        '[00:00] Soft acoustic strings open in the quiet room.',
      );

      final cue1 = TranscriptCueResolver.resolve(
        verbatimSong,
        const Duration(seconds: 50),
      );
      expect(cue1.segmentIndex, 1);
      expect(cue1.formattedTimestamp, '00:45');
      expect(cue1.text, 'Paper lanterns sway above the street.');
      expect(cue1.notificationLine, '[00:45] Paper lanterns sway above the street.');
    });

    test('truncates long notification cues cleanly with ellipsis', () {
      final cue2 = TranscriptCueResolver.resolve(
        verbatimSong,
        const Duration(minutes: 1, seconds: 20),
        maxNotificationChars: 60,
      );
      expect(cue2.segmentIndex, 2);
      expect(cue2.formattedTimestamp, '01:14');
      expect(cue2.notificationLine, startsWith('[01:14] '));
      expect(cue2.notificationLine, endsWith('…'));
      expect(cue2.notificationLine.length, lessThanOrEqualTo(60 + '[01:14] '.length));
    });

    test('returns clean excerpt without timestamp badge in Smart Clean mode', () {
      final smartSession = TranscriptSession(
        id: 'smart-1',
        title: 'Clean Notes',
        createdAt: DateTime(2026, 12, 19),
        duration: const Duration(minutes: 2),
        mode: TranscriptionMode.smart,
        sourceKind: TranscriptSourceKind.voice,
        segments: const [
          TranscriptSegment(
            startTime: Duration.zero,
            text: 'Cleaned prose paragraph summarizing the meeting notes.',
          ),
        ],
      );

      final cue = TranscriptCueResolver.resolve(
        smartSession,
        const Duration(seconds: 40),
      );
      expect(cue.segmentIndex, 0);
      expect(cue.formattedTimestamp, isNull);
      expect(
        cue.notificationLine,
        'Cleaned prose paragraph summarizing the meeting notes.',
      );
    });

    test('falls back cleanly when session has empty segments', () {
      final emptySession = TranscriptSession(
        id: 'empty-1',
        title: 'Instrumental Track',
        createdAt: DateTime(2026, 12, 19),
        duration: const Duration(minutes: 1),
        mode: TranscriptionMode.verbatim,
        sourceKind: TranscriptSourceKind.song,
        segments: const [],
      );

      final cue = TranscriptCueResolver.resolve(emptySession, Duration.zero);
      expect(cue.segmentIndex, -1);
      expect(cue.text, 'Saved Song');
      expect(cue.notificationLine, 'Saved Song');
      expect(cue.formattedTimestamp, isNull);
    });

    test('formats subtitle with optional owner name', () {
      expect(
        TranscriptCueResolver.buildSubtitle(verbatimSong, ownerName: 'Maya Lin'),
        'Saved Song · Maya Lin',
      );
      expect(
        TranscriptCueResolver.buildSubtitle(verbatimSong),
        'Saved Song',
      );
    });
  });
}
