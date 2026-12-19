/// Relative vertical position of the currently playing transcript segment
/// compared to the visible scroll viewport.
enum TranscriptCueDirection {
  /// The active segment lies completely above the visible viewport.
  above,

  /// At least part of the active segment intersects the visible viewport.
  inView,

  /// The active segment lies completely below the visible viewport.
  below,
}

/// Default vertical alignment ratio (22% from top of viewport) placing the
/// active paragraph comfortably in the upper-third editorial reading band.
const double kTranscriptFocalAlignment = 0.22;

/// Idle duration after a manual scroll gesture ends during active playback
/// before automatic transcript scroll synchronization resumes.
const Duration kManualScrollAutoResumeDelay = Duration(seconds: 3);

/// Determines whether a segment spanning `[itemTop, itemBottom]` in scroll
/// content coordinates lies above, inside, or below `[viewportTop, viewportBottom]`.
TranscriptCueDirection resolveCueDirection({
  required double itemTop,
  required double itemBottom,
  required double viewportTop,
  required double viewportBottom,
}) {
  if (itemBottom <= viewportTop) {
    return TranscriptCueDirection.above;
  }
  if (itemTop >= viewportBottom) {
    return TranscriptCueDirection.below;
  }
  return TranscriptCueDirection.inView;
}

/// Computes the clamped target scroll offset to bring a transcript segment
/// into the editorial reading focal band.
///
/// When [itemHeight] is greater than or equal to [viewportHeight], alignment
/// falls back to top-alignment with [topPadding] breathing room so the
/// segment's `MM:SS` timestamp badge and opening lines remain visible at the
/// top of the viewport.
double computeTargetScrollOffset({
  required double itemTop,
  required double itemHeight,
  required double viewportHeight,
  required double maxScrollExtent,
  double alignment = kTranscriptFocalAlignment,
  double topPadding = 0.0,
}) {
  if (maxScrollExtent <= 0 || viewportHeight <= 0) {
    return 0.0;
  }

  final clampedAlignment = alignment.clamp(0.0, 1.0);
  final rawOffset = itemHeight >= viewportHeight
      ? itemTop - topPadding
      : itemTop - (clampedAlignment * viewportHeight);
  return rawOffset.clamp(0.0, maxScrollExtent);
}
