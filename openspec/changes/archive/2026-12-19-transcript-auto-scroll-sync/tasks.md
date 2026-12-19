# Tasks

## 1. Pure Scroll-Sync Geometry & Direction Helper

- [x] 1.1 Create `lib/features/reader/transcript_scroll_sync.dart` implementing `TranscriptCueDirection` (`above`, `inView`, `below`), `resolveCueDirection(...)`, and `computeTargetScrollOffset(...)` (including upper-third focal alignment clamping to `[0, maxScrollExtent]` and top-alignment fallback for paragraphs taller than the viewport), and verify `dart analyze lib/features/reader/transcript_scroll_sync.dart` passes with zero issues.
- [x] 1.2 Add unit tests in `test/features/transcript_scroll_sync_test.dart` covering downward/upward target offsets, viewport clamping at top and bottom bounds, tall-paragraph top-alignment fallback, and `above`/`inView`/`below` cue direction detection, and verify `flutter test test/features/transcript_scroll_sync_test.dart` passes.

## 2. Bidirectional Auto-Scroll & Mid-Session Positioning in Transcript Reader

- [x] 2.1 Refactor the transcript list in `lib/features/reader/transcript_reader_screen.dart` from an unkeyed `ListView.separated` to a `SingleChildScrollView` (with a managed `ScrollController`) wrapping a `Column` of keyed segment widgets per active session, while keeping Smart Clean rendering clean and unaffected, and verify existing reader tests pass via `flutter test test/features/transcript_reader_test.dart`.
- [x] 2.2 Wire playback-synchronized scrolling in `lib/features/reader/transcript_reader_screen.dart` using `RenderAbstractViewport.getOffsetToReveal` and `computeTargetScrollOffset` so active segment transitions scroll smoothly down on forward playback, smoothly up on rewind/backward seek/track completion reset (`00:00`), and jump immediately to the active paragraph when opening or re-entering `/reader` mid-playback (and when switching sessions), and verify with new widget tests in `test/features/transcript_reader_test.dart` via `flutter test test/features/transcript_reader_test.dart`.

## 3. Manual Scroll Detachment & Directional Re-Sync Pill

- [x] 3.1 Wrap the transcript scroll view in `NotificationListener<ScrollNotification>` with an epoch-guarded programmatic-scroll flag in `lib/features/reader/transcript_reader_screen.dart` so manual user drags/scrolls pause auto-scroll without false detachment during programmatic animations, while explicit seek actions (progress slider, Rewind 10s, Forward 10s, tapping a timestamped paragraph row) and session switches re-engage sync, and verify no regression via `flutter test test/features/transcript_reader_test.dart`.
- [x] 3.2 Add the floating Cobalt Minimalist directional re-sync pill (`Key('reader_sync_pill')`) inside a `Stack` over the transcript viewport in `lib/features/reader/transcript_reader_screen.dart`, displaying `Sync to MM:SS` with an upward or downward arrow matching `resolveCueDirection`, hiding cleanly when synced or in Smart Clean mode, and re-enabling auto-scroll + scrolling smoothly back to the playing paragraph on tap; add widget tests in `test/features/transcript_reader_test.dart` covering manual scroll pause, directional arrow updates (above vs below), pill tap re-sync, explicit seek re-engagement, and Smart Clean non-interference, and verify via `flutter test test/features/transcript_reader_test.dart`.
- [x] 3.3 Add a cancellable 3-second idle auto-resume timer (`kManualScrollAutoResumeDelay`) in `lib/features/reader/transcript_reader_screen.dart` that starts on `ScrollEndNotification` when detached during active playback (and when playback resumes while detached), cancels on new drags/pauses/explicit seeks/dispose, and smoothly returns to the playing paragraph without requiring a tap; add widget tests in `test/features/transcript_reader_test.dart` verifying automatic re-sync after 3 seconds and timer reset on continued scrolling, and verify via `flutter test test/features/transcript_reader_test.dart`.

## 4. Integration & Regression Verification

- [x] 4.1 Run full static analysis (`flutter analyze`) and the entire Flutter test suite (`flutter test`) to verify zero analyzer warnings and all existing and new tests pass cleanly across reader and background player flows.
