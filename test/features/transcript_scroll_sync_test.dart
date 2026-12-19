import 'package:flutter_test/flutter_test.dart';
import 'package:transaudio/features/reader/transcript_scroll_sync.dart';

void main() {
  group('resolveCueDirection', () {
    test('returns above when segment sits completely above viewport', () {
      expect(
        resolveCueDirection(
          itemTop: 120,
          itemBottom: 220,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.above,
      );
      // Touching the top edge exactly is still completely above the visible area.
      expect(
        resolveCueDirection(
          itemTop: 120,
          itemBottom: 300,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.above,
      );
    });

    test('returns below when segment sits completely below viewport', () {
      expect(
        resolveCueDirection(
          itemTop: 900,
          itemBottom: 980,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.below,
      );
      // Touching the bottom edge exactly is still completely below the visible area.
      expect(
        resolveCueDirection(
          itemTop: 800,
          itemBottom: 890,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.below,
      );
    });

    test('returns inView when segment overlaps viewport partially or fully', () {
      // Fully inside viewport
      expect(
        resolveCueDirection(
          itemTop: 400,
          itemBottom: 520,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.inView,
      );
      // Partially overlapping top edge
      expect(
        resolveCueDirection(
          itemTop: 250,
          itemBottom: 340,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.inView,
      );
      // Partially overlapping bottom edge
      expect(
        resolveCueDirection(
          itemTop: 760,
          itemBottom: 860,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.inView,
      );
      // Taller than viewport spanning both edges
      expect(
        resolveCueDirection(
          itemTop: 200,
          itemBottom: 950,
          viewportTop: 300,
          viewportBottom: 800,
        ),
        TranscriptCueDirection.inView,
      );
    });
  });

  group('computeTargetScrollOffset', () {
    test('aligns normal paragraphs to upper-third focal band', () {
      final target = computeTargetScrollOffset(
        itemTop: 600,
        itemHeight: 100,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      // 600 - (0.22 * 500) = 490
      expect(target, closeTo(490.0, 0.001));
    });

    test('supports upward scroll targets to earlier segments', () {
      final earlierTarget = computeTargetScrollOffset(
        itemTop: 220,
        itemHeight: 80,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      // 220 - 110 = 110
      expect(earlierTarget, closeTo(110.0, 0.001));
    });

    test('clamps to 0.0 near top of transcript', () {
      final target = computeTargetScrollOffset(
        itemTop: 16,
        itemHeight: 90,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      expect(target, 0.0);
    });

    test('clamps to maxScrollExtent near bottom of transcript', () {
      final target = computeTargetScrollOffset(
        itemTop: 1850,
        itemHeight: 90,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      expect(target, 1500.0);
    });

    test('falls back to top-alignment for paragraphs taller than viewport', () {
      final target = computeTargetScrollOffset(
        itemTop: 600,
        itemHeight: 560,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      // Top-aligned so timestamp badge and opening lines are not clipped
      expect(target, closeTo(600.0, 0.001));

      // Exact viewport height also falls back to top alignment
      final exactHeightTarget = computeTargetScrollOffset(
        itemTop: 600,
        itemHeight: 500,
        viewportHeight: 500,
        maxScrollExtent: 1500,
      );
      expect(exactHeightTarget, closeTo(600.0, 0.001));

      // Preserves editorial topPadding breathing room for tall paragraphs
      final paddedTallTarget = computeTargetScrollOffset(
        itemTop: 16,
        itemHeight: 560,
        viewportHeight: 500,
        maxScrollExtent: 1500,
        topPadding: 16,
      );
      expect(paddedTallTarget, 0.0);
    });

    test('returns 0.0 when list cannot scroll or viewport has zero height', () {
      expect(
        computeTargetScrollOffset(
          itemTop: 120,
          itemHeight: 80,
          viewportHeight: 500,
          maxScrollExtent: 0,
        ),
        0.0,
      );
      expect(
        computeTargetScrollOffset(
          itemTop: 120,
          itemHeight: 80,
          viewportHeight: 0,
          maxScrollExtent: 1000,
        ),
        0.0,
      );
    });
  });
}
