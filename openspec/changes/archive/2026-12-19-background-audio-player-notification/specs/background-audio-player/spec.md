# background-audio-player Specification

## Purpose

Defines background audio playback, native OS media player notification controls with live synchronized transcription snippets, audio focus/interruption handling, and the persistent in-app mini-player bar so users can listen to transcribed songs and recordings while navigating other phone apps or workspace screens.

## ADDED Requirements

### Requirement: Continuous background audio playback across app switching and lock screen
The system SHALL continue playing loaded song and voice transcription audio when the user backgrounds the application, switches to other apps, or locks the device screen, and SHALL allow pausing, resuming, seeking, and stopping playback from system media controls.

#### Scenario: Audio continues when user leaves TransAudio for another app
- **GIVEN** a saved song or recording is playing in the Transcript Reader
- **WHEN** the user navigates to the device home screen or opens another app
- **THEN** audio playback continues uninterrupted in the background and system media controls remain active

#### Scenario: Playback completes cleanly in the background
- **GIVEN** audio is playing in the background
- **WHEN** playback reaches the end of the audio track
- **THEN** playback transitions to a paused state reset to `00:00` and updates both the OS media notification and any visible in-app player UI to show paused state

### Requirement: Native OS media notification with song title, live transcription snippet, and transport bar
The system SHALL display a native OS media notification (Android media notification / iOS Lock Screen & Control Center Now Playing) whenever a session is actively playing or paused in the background, displaying the song/recording title, a live transcription snippet synchronized to the active playback timestamp, an interactive playback progress scrubber with `MM:SS` position/duration, and Rewind 10s, Play/Pause, and Forward 10s controls.

#### Scenario: OS notification updates transcription snippet as playback advances
- **GIVEN** a Verbatim song transcription with timestamped segments is playing in the background
- **WHEN** playback position crosses into a new timestamped segment (for example, `01:14`)
- **THEN** the OS media notification updates its displayed transcription snippet immediately to the text of the newly active segment without interrupting audio playback

#### Scenario: Smart Clean session displays lead transcript excerpt in notification
- **GIVEN** a Smart Clean transcription (without per-paragraph timestamps) is playing in the background
- **WHEN** the OS media notification renders
- **THEN** the notification displays the song/recording title alongside a readable excerpt of the transcript text and functional transport controls

#### Scenario: User controls playback from OS notification transport bar
- **GIVEN** the OS media notification is visible while the user is outside TransAudio
- **WHEN** the user activates Play/Pause, Rewind 10s, Forward 10s, or drags the notification progress scrubber
- **THEN** playback immediately pauses, resumes, or seeks (clamped between `00:00` and total duration), and the notification transcription snippet updates to match the new position

#### Scenario: Tapping the OS media notification returns to the Transcript Reader
- **GIVEN** a song or recording is playing or paused in the background and the user is in another app or on the lock screen
- **WHEN** the user taps the TransAudio media notification
- **THEN** the system brings TransAudio to the foreground and navigates directly to the Transcript Reader for that active session at its current playback position

### Requirement: Android notification permission graceful handling
The system SHALL request runtime notification permission when required by the OS (Android 13+) before or upon starting background playback, and SHALL degrade gracefully by continuing background audio playback even if notification permission is denied.

#### Scenario: Notification permission denied does not block playback
- **GIVEN** the user denies notification permission on Android 13+
- **WHEN** the user starts playing a song in TransAudio
- **THEN** audio playback still proceeds normally without crashing or showing an error screen

### Requirement: Audio focus, headphone disconnect, and live recording interruption handling
The system SHALL integrate with the platform audio session for media playback, pausing automatically when audio output becomes noisy (e.g., headphones disconnected) or when another app takes audio focus, and SHALL pause active background playback whenever the user initiates live microphone capture on the Voice Canvas.

#### Scenario: Starting live microphone capture pauses background playback
- **GIVEN** a saved song is playing in the background while the user navigates to the Voice Canvas
- **WHEN** the user starts Capture live microphone recording
- **THEN** active background playback pauses immediately before microphone capture begins

#### Scenario: Deleting the currently playing saved transcription stops background playback
- **GIVEN** a saved transcription is actively playing in the background
- **WHEN** the user deletes that entry from the Saved Transcriptions library
- **THEN** background playback stops and dismisses the media notification and in-app mini-player

### Requirement: Persistent in-app mini-player bar across workspace navigation
The system SHALL display a persistent in-app mini-player bar (aligned with Stitch `4b. Background Player Notification`) on primary workspace screens (such as Voice Canvas, Saved Transcriptions, and Preferences) whenever an audio session is loaded and active outside the Transcript Reader, showing the song/recording title, live synced transcription snippet with `MM:SS` cue, progress indicator, Play/Pause, Rewind 10s, Forward 10s, and Dismiss/Stop controls.

#### Scenario: Navigating away from Transcript Reader keeps audio playing with mini-player
- **GIVEN** a song is playing in the Transcript Reader
- **WHEN** the user navigates back to the Voice Canvas or opens Saved Transcriptions
- **THEN** audio playback continues seamlessly and the in-app mini-player appears at the bottom of the screen displaying the song title, current live transcription snippet, progress bar, and transport controls

#### Scenario: Tapping the mini-player returns to the full Transcript Reader
- **GIVEN** the in-app mini-player is visible on the Voice Canvas or Saved Transcriptions screen
- **WHEN** the user taps the mini-player card (outside transport buttons)
- **THEN** the system opens the Editorial Transcript Reader for the active session without interrupting playback or resetting the playback timestamp

#### Scenario: Dismissing the mini-player stops playback and clears the notification
- **GIVEN** the in-app mini-player is visible
- **WHEN** the user taps the Stop/Close button on the mini-player
- **THEN** audio playback stops, the OS media notification is dismissed, and the mini-player hides

#### Scenario: Mini-player is hidden during onboarding, splash, and Transcript Reader
- **GIVEN** the user is on the Splash screen, an Onboarding step, or already viewing the Transcript Reader
- **WHEN** the screen renders
- **THEN** the in-app mini-player is not shown (preventing duplicate transport bars on the Transcript Reader)
