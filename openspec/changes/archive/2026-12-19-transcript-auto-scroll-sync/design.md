# Design

## Context

See [proposal.md](proposal.md) for motivation and [specs/transcript-reader/spec.md](specs/transcript-reader/spec.md) for required behavior.

Currently, `TranscriptReaderScreen` (`lib/features/reader/transcript_reader_screen.dart`) renders `session.segments` inside a `ListView.separated` with no `ScrollController`. It already computes `activeIndex` from `_playback.position` (matching `TranscriptCueResolver`) and visually highlights the active row, but the viewport never follows playback downward or upward.

Key existing constraints:
- Verbatim mode (`session.hasTimestamps == true`) is capped at 30 minutes (`TranscriptionMode.verbatim.maxAudioDuration`) and grouped into paragraphs of ~35–60 words by `TranscriptParagraphGrouper` (typically 20–150 paragraphs per session).
- Smart Clean mode (`session.hasTimestamps == false`) renders plain paragraphs with `startTime == Duration.zero` and no active timestamp highlight.
- Playback state arrives via `AudioPlayerContract.stateStream`, including real-time ticks, slider seeks, Rewind/Forward 10s, OS media notification controls, and track completion resets to `Duration.zero`.
- No external scroll package is installed, and `pubspec.yaml` targets Dart `^3.14.3` with `material_ui: ^1.1.0`.

## Goals / Non-Goals

**Goals:**
- Keep the active timestamped paragraph smoothly aligned in the reading viewport as playback progresses downward, seeks backward/forward, resets to `00:00`, or resumes upon re-entering `/reader` mid-track.
- Never fight manual scrolling: detect user drag/wheel gestures cleanly, pause auto-scroll, and present a directional Cobalt Minimalist re-sync pill (`Sync to MM:SS`) indicating whether the playing timestamp is above or below the current viewport.
- Use only built-in Flutter layout and scrolling primitives so behavior is deterministic in both production and `flutter_test` widget tests.

**Non-Goals:**
- Word-level karaoke highlighting or intra-paragraph line scrolling (synchronization operates at the existing timestamped `TranscriptSegment` paragraph granularity).
- Proportional/estimated auto-scrolling for Smart Clean transcripts (which lack timestamps).
- Scroll-to-scrub (manually scrolling the transcript does not seek audio playback; tapping a paragraph timestamp remains the explicit scrub gesture).

## Decisions

### 1. Eager `SingleChildScrollView` + `Column` over lazy `ListView.separated`
- **Decision**: Render timestamped transcript paragraphs in a `SingleChildScrollView` (with a dedicated `ScrollController`) wrapping a `Column` of keyed segment items (`List<GlobalKey>` keyed per session).
- **Rationale**: In a lazy `ListView.separated`, segments outside Flutter's `cacheExtent` (~250px) are not mounted, so their `GlobalKey.currentContext` is `null`. Jumping from `00:00` to `03:30` via slider drag, re-entering mid-song from the background mini-player, or resetting on completion from end-to-start would fail or require fragile multi-pass height estimation. Because Verbatim transcripts are capped at 30 minutes (~20–150 text rows), eager `Column` layout is fast and guarantees every segment's exact variable-height `RenderBox` is available on the very first frame for single-pass scrolling in either direction.
- **Alternatives considered**:
  - *Lazy `ListView.separated` with estimated jump + `Scrollable.ensureVisible` refinement*: Variable-height paragraphs cause visible double-jump overshoot and brittle test timing.
  - *Third-party `scrollable_positioned_list`*: Adds an unmaintained external dependency and complicates direct `ScrollController` inspection and scroll-notification handling.

### 2. Direct offset computation via `RenderAbstractViewport.getOffsetToReveal` + pure sync helper
- **Decision**: Extract pure geometry and direction helpers into `lib/features/reader/transcript_scroll_sync.dart`:
  - `TranscriptCueDirection` (`above`, `inView`, `below`): Determines whether the active segment sits above, inside, or below the visible viewport bounds so the re-sync pill displays the right arrow (`Icons.arrow_upward_rounded` vs `Icons.arrow_downward_rounded`).
  - `computeTargetScrollOffset(...)`: Computes the clamped scroll offset placing the active paragraph in the upper-third focal band (`alignment = 0.22`), or at `alignment = 0.0` (top-aligned) if the paragraph itself is taller than the viewport so its `MM:SS` badge and opening lines are never clipped.
- In `TranscriptReaderScreen`, use `RenderAbstractViewport.of(renderObject).getOffsetToReveal(renderObject, 0.0)` (or item box transform relative to the viewport) together with `computeTargetScrollOffset`, then invoke:
  - `scrollController.jumpTo(target)` on initial entry / mid-session re-entry (instant positioning without an animation sweep from `00:00`).
  - `scrollController.animateTo(target, duration: TransAudioMotion.surfaceEnter, curve: TransAudioMotion.enterCurve)` on live playback progression, seeks, completion resets, and re-sync pill taps.
- **Rationale**: Separating pure offset/direction math enables focused unit tests independent of widget rendering, while direct `ScrollController` control gives exact instant-vs-animated behavior and clean programmatic-scroll tracking.
- **Alternatives considered**:
  - *`Scrollable.ensureVisible` directly*: Less explicit control over tall-paragraph top clamping, instant vs animated scroll policies, and programmatic scroll epoch tracking.

### 3. Epoch-guarded programmatic scroll, manual scroll detachment & 3-second auto-resume
- **Decision**: Wrap the `SingleChildScrollView` in a `NotificationListener<ScrollNotification>` and maintain an incrementing `_programmaticScrollEpoch` counter, `_isProgrammaticScrolling` state, and a cancellable `_autoResumeSyncTimer`:
  - Before calling `jumpTo` or `animateTo`, increment `_programmaticScrollEpoch` and mark programmatic scrolling active; clear it in `whenComplete` only if the epoch still matches (so superseded rapid slider scrubs cannot prematurely clear the guard).
  - Treat any `ScrollStartNotification` with `dragDetails != null`, or any `UserScrollNotification` with `direction != ScrollDirection.idle` while not programmatically scrolling, as a manual user scroll that sets `_autoScrollEnabled = false` and cancels any pending `_autoResumeSyncTimer`.
  - On `ScrollEndNotification` while detached (`!_autoScrollEnabled`) and audio is actively playing (`_playback.isPlaying`), start a 3-second `_autoResumeSyncTimer` (`kManualScrollAutoResumeDelay`). When it fires, automatically re-enable `_autoScrollEnabled = true`, hide the pill, and smoothly scroll back to the active playing segment. If playback starts while detached, schedule the same auto-resume timer; if playback pauses, cancel the pending timer so reading while paused is undisturbed.
  - On every `ScrollUpdateNotification` while `_autoScrollEnabled == false`, recompute the active segment's `TranscriptCueDirection` so the pill arrow flips immediately if the user scrolls past the currently playing paragraph.
- **Rationale**: Prevents false detachment during smooth `animateTo` transitions or rapid slider scrubbing, never fights the user's finger during a drag, and automatically brings the transcript back into sync during active playback without requiring the user to tap a button—while still offering one-tap instant re-sync via the floating pill.
- **Alternatives considered**:
  - *Permanent detachment until manual pill tap*: Forces users to tap a button every time they briefly scroll up or down to check a line during playback.
  - *Never pausing auto-scroll on manual drag*: Fights touch gestures mid-drag and makes it impossible to peek at another paragraph.

### 4. Re-sync pill UI and sync lifecycle rules
- **Decision**: Wrap the transcript area (`Expanded`) in a `Stack` and overlay a compact Cobalt Minimalist floating pill (`Key('reader_sync_pill')`) anchored `12px` above the bottom of the transcript pane (just above the transport dock) using `AnimatedSlide` + `AnimatedOpacity`.
  - Visible only when `session.hasTimestamps && !_autoScrollEnabled && activeIndex >= 0`.
  - Displays the directional icon (up arrow when active cue is above, down arrow when below, or center/sync icon when already visible in-view) alongside `Sync to MM:SS` using `TransAudioTypography.labelSm` + `TransAudioTypography.mono`.
- **Lifecycle rules**:
  - **Active segment change** (playback tick, external OS notification seek, track completion to `00:00`): When `_autoScrollEnabled` is true, smoothly scroll to the newly active segment. When paused, update the pill's `MM:SS` label and directional arrow without moving the viewport.
  - **Explicit in-reader seek** (progress slider change, Rewind 10s, Forward 10s, tapping a `segment_row_i`): Set `_autoScrollEnabled = true` and scroll to the resolved active segment (even if the segment index didn't change, e.g., user had manually scrolled away from the active segment and then tapped Rewind 10s).
  - **Play / Pause button**: Preserves `_autoScrollEnabled` as-is so pausing while reading another section does not jump away.
  - **Session change** (`session.id` changes): Rebuilds `_segmentKeys`, resets `_autoScrollEnabled = true`, and positions to the new session's active segment.
  - **Smart Clean mode**: Keeps existing rendering with no auto-scroll hooks and no re-sync pill.

## Risks / Trade-offs

- **[Very long Verbatim transcripts with hundreds of short segments]** → Verbatim sessions are already bounded to 30 minutes and grouped into 35–60 word paragraphs by `TranscriptParagraphGrouper`. Even at 300+ rows, a `Column` of lightweight `InkWell` + `Text` rows lays out cleanly; if future changes lift the duration cap dramatically, we can migrate to two-pass `SliverList` height caching without changing the public UX contract.
- **[Rapid slider dragging firing dozens of `animateTo` calls per second]** → Use the epoch guard and short `TransAudioMotion.surfaceEnter` duration (or immediate `jumpTo` / throttled animation while actively dragging the slider) so each new seek cleanly supersedes the prior animation without queuing or falsely triggering manual detachment.
- **[First-frame layout timing when returning to `/reader` mid-playback]** → `ScrollController.hasClients` and `RenderBox` bounds are only available after the first layout pass. Performing the initial `jumpTo` inside `WidgetsBinding.instance.addPostFrameCallback` (after both initial build and `_loadAudioIfNeeded`) ensures valid geometry on first paint without throwing `RenderObject` errors.
