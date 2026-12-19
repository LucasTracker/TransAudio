# Proposal

## Why

In the Editorial Transcript Reader (`/reader`), audio playback currently highlights the active timestamped paragraph, but the transcript list does not scroll automatically as playback progresses or seeks. On songs and longer recordings, the currently playing minute quickly moves off-screen, forcing the user to manually hunt up or down the transcript to follow along.

## What Changes

- Add automatic bidirectional scroll synchronization (scrolling down as playback advances and scrolling up when rewinding, seeking backward, or resetting to `00:00`) in the Editorial Transcript Reader so the active timestamped paragraph stays visible in sync with the playing audio position.
- Synchronize initial scroll position immediately when opening or re-entering the Transcript Reader mid-playback (for example, returning from the background mini-player or OS media notification at `02:14`) so the active paragraph is already in view.
- Pause automatic scrolling smoothly while the user manually drags or scrolls the transcript list to read elsewhere, surface a directional Cobalt Minimalist "Sync to MM:SS" floating pill for instant re-sync on tap, and automatically resume scroll synchronization after a brief idle pause (3 seconds) once the user stops scrolling during playback.
- Automatically re-engage scroll synchronization when the user explicitly seeks via the progress slider, Rewind 10s / Forward 10s buttons, or tapping a timestamped paragraph row, as well as when switching to a different transcript session.
- Preserve free-scrolling behavior without forced sync or sync controls for Smart Clean transcripts that have no per-paragraph timestamps.

## Capabilities

### New Capabilities

<!-- None: this extends the existing Editorial Transcript Reader capability. -->

### Modified Capabilities

- `transcript-reader`: Add requirements for bidirectional playback-synchronized auto-scrolling, initial mid-session scroll positioning on entry/return, manual scroll detachment with a directional re-sync control, and re-engagement on explicit seek actions.

## Impact

- **Affected UI**: `lib/features/reader/transcript_reader_screen.dart` (scroll controller, segment viewport measurement & alignment, manual-scroll detachment detection, floating directional re-sync pill, and active-segment sync orchestration).
- **Affected helpers / tests**: Pure scroll-sync state/direction helper (unit-tested) and widget tests in `test/features/transcript_reader_test.dart` covering long multi-segment transcripts, downward progression, upward rewind/scrub/completion reset, manual scroll override + re-sync pill, mid-session re-entry, and Smart Clean non-interference.
- **Dependencies & APIs**: Zero new third-party packages; uses built-in Flutter `ScrollController`, `RenderAbstractViewport.getOffsetToReveal`, and `NotificationListener<ScrollNotification>`. No changes to `AudioPlayerContract`, storage schemas, or routes.
