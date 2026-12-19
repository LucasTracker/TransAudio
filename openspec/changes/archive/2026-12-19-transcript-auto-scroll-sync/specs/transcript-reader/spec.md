# Spec Delta

## ADDED Requirements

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
