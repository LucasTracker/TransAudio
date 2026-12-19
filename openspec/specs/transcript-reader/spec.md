# transcript-reader Specification

## Purpose

Defines the Editorial Transcript Reader interface for reading transcripts, renaming the session title inline, copying transcript text, viewing the animated waveform, and scrubbing local audio playback via tappable `MM:SS` timestamps.

## Requirements

### Requirement: Editorial metadata header and inline title rename
The system SHALL display the recording date, total `MM:SS` duration, and a default title derived from the imported filename or recording timestamp, SHALL allow the user to rename the title inline for the active session, and SHALL immediately synchronize the updated title with any active background player notification and mini-player metadata.

#### Scenario: Default title derived for imported file
- **GIVEN** an imported file named `product-sync-q3.m4a` finishes transcribing
- **WHEN** the Transcript Reader opens
- **THEN** the header displays the date, total `MM:SS` duration, and a cleaned default title derived from `product-sync-q3`

#### Scenario: User renames transcript title inline
- **GIVEN** the Transcript Reader is displaying an active transcript
- **WHEN** the user taps the title, edits the text to a non-empty value, and confirms
- **THEN** the displayed title updates immediately without interrupting audio playback and propagates immediately to active background media notification metadata

### Requirement: Tappable MM:SS paragraph timestamps and playback scrubbing
The system SHALL render timestamped transcripts as editorial prose paragraphs with tabular `MM:SS` margin markers in Verbatim mode, highlight the paragraph matching the current playback position, and seek audio playback to a paragraph's exact timestamp when tapped.

#### Scenario: Tapping a timestamp marker scrubs playback
- **GIVEN** the Transcript Reader is open for a Verbatim transcript with local audio playback loaded
- **WHEN** the user taps the `01:42` paragraph block
- **THEN** the audio player seeks immediately to `01:42`, updates the transport progress bar and elapsed `MM:SS` readout, and marks that paragraph as active

#### Scenario: Smart Clean transcript renders prose without timestamp markers
- **GIVEN** the Transcript Reader is open for a transcript generated in Smart Clean mode
- **WHEN** the screen renders
- **THEN** the system displays the cleaned formatted prose without per-paragraph `MM:SS` scrub markers while keeping the bottom audio playback transport bar functional

### Requirement: Audio transport dock and animated waveform visualizer
The system SHALL provide a floating bottom transport bar with Rewind 10s, Play/Pause toggle, Forward 10s, scrubbable progress bar, and current/total `MM:SS` time readouts synchronized with an animated spoken waveform visualizer.

#### Scenario: Playing audio animates the waveform and advances progress
- **GIVEN** the Transcript Reader has loaded the active recording audio
- **WHEN** the user taps Play on the bottom transport bar
- **THEN** audio playback begins, the play icon switches to pause, the waveform visualizer animates continuously, and the progress bar and active `MM:SS` readout advance in real time

#### Scenario: Pausing audio halts waveform animation and preserves position
- **GIVEN** audio playback is actively playing in the Transcript Reader
- **WHEN** the user taps Pause
- **THEN** playback pauses at the current timestamp, the waveform animation settles smoothly, and the transport bar retains the exact paused position

#### Scenario: Rewind 10s and Forward 10s seek relative to current playback position
- **GIVEN** the Transcript Reader has loaded audio currently at `01:14` of `03:42`
- **WHEN** the user taps Rewind 10s or Forward 10s on the transport dock
- **THEN** playback seeks immediately to `01:04` or `01:24` respectively (clamped to `[00:00, totalDuration]`), updating the progress bar, `MM:SS` readout, highlighted transcript paragraph, and background notification cue

### Requirement: Full transcript clipboard copy
The system SHALL provide a header copy action that copies the full transcript text to the system clipboard and displays brief confirmation feedback.

#### Scenario: Copying transcript provides visual confirmation
- **GIVEN** the Transcript Reader displays a non-empty transcript
- **WHEN** the user taps the Copy button in the top header
- **THEN** the system copies the complete transcript text (including `MM:SS` prefixes for Verbatim transcripts) to the clipboard and briefly displays a checkmark confirmation state

### Requirement: Seamless playback continuity across Transcript Reader navigation
The system SHALL preserve active audio playback when navigating away from the Transcript Reader and SHALL re-attach to the already-loaded playback session without resetting position when returning to the Transcript Reader for the same session.

#### Scenario: Tapping Back in Transcript Reader preserves active playback
- **GIVEN** audio is actively playing in the Transcript Reader
- **WHEN** the user taps the Back button to return to the Voice Canvas
- **THEN** audio playback continues uninterrupted in the background instead of pausing

#### Scenario: Returning to Transcript Reader for the same active session preserves playback position
- **GIVEN** a song is currently playing at `01:14` in the background while the user is on another screen
- **WHEN** the user returns to the Transcript Reader for that same session
- **THEN** the Transcript Reader displays the playing state at `01:14` with the matching paragraph highlighted and does not reload or reset audio to `00:00`

#### Scenario: Opening a different saved transcription switches the active playback session
- **GIVEN** song A is playing in the background
- **WHEN** the user opens song B from Saved Transcriptions
- **THEN** the player loads song B, updates the active session and OS media notification metadata to song B, and resets playback position to `00:00`

### Requirement: Bidirectional playback-synchronized transcript auto-scrolling
The system SHALL automatically scroll the Verbatim transcript list downward as playback advances to later timestamped paragraphs and upward when playback rewinds, seeks backward, or resets to `00:00`, keeping the currently playing paragraph visible within the viewport.

#### Scenario: Transcript scrolls down automatically as playback advances
- **GIVEN** the Transcript Reader is displaying a multi-paragraph Verbatim transcript longer than the viewport with auto-scroll active
- **WHEN** audio playback crosses into a later timestamped paragraph located below the visible viewport
- **THEN** the transcript list smoothly scrolls downward so the newly active paragraph and its `MM:SS` timestamp badge are brought into the visible reading area

#### Scenario: Transcript scrolls up automatically on rewind, backward seek, or completion reset
- **GIVEN** the Transcript Reader is scrolled to a later paragraph (for example, `02:45`) with auto-scroll active
- **WHEN** playback moves to an earlier timestamp via Rewind 10s, dragging the progress slider backward, external OS media controls, or track completion resetting to `00:00`
- **THEN** the transcript list smoothly scrolls upward so the earlier active paragraph is brought into the visible reading area

#### Scenario: Opening or returning to Transcript Reader mid-playback positions the active paragraph in view
- **GIVEN** a Verbatim session is currently playing or paused at a mid-track timestamp (for example, `02:14`) whose paragraph lies below the top of the transcript
- **WHEN** the user opens or returns to the Transcript Reader for that active session
- **THEN** the transcript immediately positions the viewport so the paragraph matching `02:14` is visible without resetting playback position

#### Scenario: Smart Clean transcripts remain free-scrolling without forced sync
- **GIVEN** the Transcript Reader is open for a Smart Clean transcript without per-paragraph timestamps
- **WHEN** audio plays, advances, or seeks
- **THEN** the transcript list does not force-scroll the prose and does not display a timestamp re-sync control

### Requirement: Manual scroll pause and directional re-sync control
The system SHALL pause automatic scrolling while the user manually scrolls the Verbatim transcript list, SHALL display a directional re-sync control showing the currently playing timestamp while paused, and SHALL resume automatic scrolling automatically after a brief idle delay during active playback or immediately when the user activates the re-sync control or performs an explicit seek.

#### Scenario: Manual user scrolling pauses automatic scroll without fighting the gesture
- **GIVEN** a Verbatim transcript is playing with auto-scroll active
- **WHEN** the user manually drags the transcript list up or down to inspect another section
- **THEN** automatic scrolling pauses immediately so subsequent playback timestamp transitions do not yank the viewport back while the user is actively scrolling

#### Scenario: Auto-scroll automatically resumes after brief idle delay during playback
- **GIVEN** a Verbatim transcript is playing and the user has manually scrolled away from the currently playing paragraph
- **WHEN** the user releases the list and does not scroll again for the idle auto-resume delay (3 seconds)
- **THEN** automatic scroll synchronization resumes automatically, smoothly scrolling up or down back to the currently playing paragraph and hiding the re-sync pill

#### Scenario: Continued scrolling resets the auto-resume countdown
- **GIVEN** a Verbatim transcript is playing and the user recently finished a manual scroll gesture so the idle auto-resume countdown is pending
- **WHEN** the user starts another manual scroll gesture before the 3-second delay expires
- **THEN** the pending auto-resume countdown is cancelled and restarts only after the new scroll gesture finishes

#### Scenario: Directional re-sync pill reflects whether the playing moment is above or below
- **GIVEN** the user has manually scrolled away from the currently playing paragraph so auto-scroll is paused
- **WHEN** the active playing paragraph is located above or below the current viewport
- **THEN** the Transcript Reader displays a floating re-sync pill showing the active `MM:SS` timestamp with an upward indicator when the playing paragraph is above and a downward indicator when it is below

#### Scenario: Tapping the re-sync control jumps back to the playing paragraph and resumes auto-scroll
- **GIVEN** auto-scroll is paused after a manual scroll and the floating re-sync pill is visible
- **WHEN** the user taps the re-sync pill
- **THEN** the transcript list smoothly scrolls up or down to bring the currently playing paragraph back into view, hides the re-sync pill, and resumes automatic scrolling for future timestamp transitions

#### Scenario: Explicit seek actions re-engage automatic scroll synchronization
- **GIVEN** auto-scroll is paused after a manual scroll in a Verbatim transcript
- **WHEN** the user drags the progress slider, taps Rewind 10s or Forward 10s, taps a timestamped paragraph row, or opens a different transcript session
- **THEN** automatic scroll synchronization re-engages, hides the re-sync pill, and scrolls the transcript to the active paragraph for the target position
