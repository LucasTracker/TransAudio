# Spec Delta: transcript-reader

## MODIFIED Requirements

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

## ADDED Requirements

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
