import 'package:flutter/foundation.dart';
import 'package:transaudio/core/models/transaudio_models.dart';

@immutable
class WordTimestamp {
  const WordTimestamp({
    required this.word,
    required this.startTime,
    required this.endTime,
  });

  final String word;
  final Duration startTime;
  final Duration endTime;
}

/// Groups word-level timestamps from `gemini-3.5-transcribe` into clean
/// editorial paragraphs anchored to each paragraph's starting `MM:SS` marker.
class TranscriptParagraphGrouper {
  const TranscriptParagraphGrouper({
    this.pauseSplitThreshold = const Duration(milliseconds: 1500),
    this.softWordTarget = 35,
    this.hardWordCap = 60,
  });

  final Duration pauseSplitThreshold;
  final int softWordTarget;
  final int hardWordCap;

  static final RegExp _sentenceEnd = RegExp(r'[.!?]["\)\]]?$');

  List<TranscriptSegment> groupWords(List<WordTimestamp> words) {
    final filtered = words.where((w) => w.word.trim().isNotEmpty).toList();
    if (filtered.isEmpty) return const [];

    final segments = <TranscriptSegment>[];
    final currentWords = <WordTimestamp>[];

    void flush() {
      if (currentWords.isEmpty) return;
      final text = _joinWords(currentWords.map((w) => w.word.trim()));
      if (text.isNotEmpty) {
        segments.add(
          TranscriptSegment(
            startTime: currentWords.first.startTime,
            endTime: currentWords.last.endTime,
            text: text,
          ),
        );
      }
      currentWords.clear();
    }

    for (var i = 0; i < filtered.length; i++) {
      final word = filtered[i];
      if (currentWords.isNotEmpty) {
        final prev = currentWords.last;
        final gap = word.startTime - prev.endTime;
        final reachedPause = gap >= pauseSplitThreshold;
        final reachedSentenceTarget =
            currentWords.length >= softWordTarget &&
            _sentenceEnd.hasMatch(prev.word.trim());
        final reachedHardCap = currentWords.length >= hardWordCap;

        if (reachedPause || reachedSentenceTarget || reachedHardCap) {
          flush();
        }
      }
      currentWords.add(word);
    }

    flush();
    return segments;
  }

  String _joinWords(Iterable<String> words) {
    final buffer = StringBuffer();
    for (final raw in words) {
      if (raw.isEmpty) continue;
      final isLeadingPunct = RegExp(r'^[,.;:!?)\]]$').hasMatch(raw);
      if (buffer.isNotEmpty && !isLeadingPunct) {
        buffer.write(' ');
      }
      buffer.write(raw);
    }
    return buffer.toString().trim();
  }
}
