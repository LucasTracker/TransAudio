import 'package:flutter/foundation.dart';
import 'package:transaudio/core/models/transaudio_models.dart';

/// Snapshot of the transcription cue synchronized to the active playback time.
@immutable
class ResolvedTranscriptCue {
  const ResolvedTranscriptCue({
    required this.segmentIndex,
    required this.text,
    required this.notificationLine,
    this.formattedTimestamp,
  });

  final int segmentIndex;
  final String text;
  final String notificationLine;
  final String? formattedTimestamp;

  @override
  bool operator ==(Object other) =>
      other is ResolvedTranscriptCue &&
      other.segmentIndex == segmentIndex &&
      other.text == text &&
      other.notificationLine == notificationLine &&
      other.formattedTimestamp == formattedTimestamp;

  @override
  int get hashCode =>
      Object.hash(segmentIndex, text, notificationLine, formattedTimestamp);
}

/// Pure resolver mapping a [TranscriptSession] and playback position to the
/// active transcription snippet for OS media notifications and the mini-player.
class TranscriptCueResolver {
  const TranscriptCueResolver._();

  static const int defaultMaxNotificationChars = 110;

  static String buildSubtitle(
    TranscriptSession session, {
    String? ownerName,
  }) {
    final kindLabel = session.sourceKind == TranscriptSourceKind.song
        ? 'Saved Song'
        : 'Voice Recording';
    final trimmedOwner = ownerName?.trim() ?? '';
    if (trimmedOwner.isEmpty) return kindLabel;
    return '$kindLabel · $trimmedOwner';
  }

  static ResolvedTranscriptCue resolve(
    TranscriptSession session,
    Duration position, {
    int maxNotificationChars = defaultMaxNotificationChars,
  }) {
    final fallback = session.sourceKind == TranscriptSourceKind.song
        ? 'Saved Song'
        : 'Voice Recording';

    if (session.segments.isEmpty) {
      return ResolvedTranscriptCue(
        segmentIndex: -1,
        text: fallback,
        notificationLine: fallback,
      );
    }

    if (!session.hasTimestamps) {
      for (var i = 0; i < session.segments.length; i++) {
        final normalized = _normalize(session.segments[i].text);
        if (normalized.isNotEmpty) {
          return ResolvedTranscriptCue(
            segmentIndex: i,
            text: normalized,
            notificationLine: _truncate(normalized, maxNotificationChars),
          );
        }
      }
      return ResolvedTranscriptCue(
        segmentIndex: -1,
        text: fallback,
        notificationLine: fallback,
      );
    }

    var activeIndex = 0;
    for (var i = 0; i < session.segments.length; i++) {
      if (position >= session.segments[i].startTime) {
        activeIndex = i;
      } else {
        break;
      }
    }

    var chosenIndex = activeIndex;
    var normalized = _normalize(session.segments[chosenIndex].text);
    if (normalized.isEmpty) {
      // Fall back to nearest non-empty segment if the active cue is blank.
      for (var i = activeIndex - 1; i >= 0; i--) {
        final candidate = _normalize(session.segments[i].text);
        if (candidate.isNotEmpty) {
          chosenIndex = i;
          normalized = candidate;
          break;
        }
      }
    }
    if (normalized.isEmpty) {
      for (var i = activeIndex + 1; i < session.segments.length; i++) {
        final candidate = _normalize(session.segments[i].text);
        if (candidate.isNotEmpty) {
          chosenIndex = i;
          normalized = candidate;
          break;
        }
      }
    }
    if (normalized.isEmpty) {
      return ResolvedTranscriptCue(
        segmentIndex: -1,
        text: fallback,
        notificationLine: fallback,
      );
    }

    final ts = session.segments[chosenIndex].formattedTimestamp;
    final truncated = _truncate(normalized, maxNotificationChars);
    return ResolvedTranscriptCue(
      segmentIndex: chosenIndex,
      text: normalized,
      notificationLine: '[$ts] $truncated',
      formattedTimestamp: ts,
    );
  }

  static String _normalize(String input) {
    return input.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _truncate(String input, int maxChars) {
    if (maxChars <= 1 || input.length <= maxChars) return input;
    final slice = input.substring(0, maxChars - 1).trimRight();
    return '$slice…';
  }
}
