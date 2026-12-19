# saved-transcriptions Specification

## Purpose

Defines the Saved Transcriptions library (`3d. Saved Transcriptions`) for browsing, searching, filtering, deleting, and reopening previously completed song and live voice transcriptions with offline local audio playback and `MM:SS` scrubbing.

## Requirements

### Requirement: Automatic local saving of completed transcriptions and audio
The system SHALL persist every completed live voice capture and imported audio transcription locally alongside a persistent local copy of its audio file so saved transcriptions remain playable across app restarts without re-importing or calling the Gemini API again.

#### Scenario: Completed song transcription is saved automatically
- **GIVEN** the user finishes transcribing an imported audio file
- **WHEN** the Transcript Reader opens
- **THEN** the system stores the transcript segments, metadata, and persistent local audio file path in the Saved Transcriptions library under the `SONG` category

#### Scenario: Inline title rename updates the saved transcription
- **GIVEN** the user renames an active session title in the Transcript Reader
- **WHEN** the rename is confirmed
- **THEN** the updated title is persisted immediately in the Saved Transcriptions library

### Requirement: Saved Transcriptions browsing, search, and category filtering
The system SHALL provide a Saved Transcriptions screen accessible from the Voice Canvas with live search across titles and transcript text, `All (N)`, `Songs`, and `Voice` filter pills, and swipe-to-delete with Undo.

#### Scenario: Filtering and searching saved transcriptions
- **GIVEN** the Saved Transcriptions library contains both `SONG` and `VOICE` entries
- **WHEN** the user selects the `Songs` or `Voice` filter pill or types a search query
- **THEN** the list updates immediately to show only matching entries, or displays an empty-state message when none match

### Requirement: Offline reopen and playback from Saved Transcriptions
The system SHALL reopen any tapped saved transcription directly in the Editorial Transcript Reader with its stored local audio loaded for immediate playback and `MM:SS` scrubbing without uploading audio or making external Gemini API calls.

#### Scenario: Tapping a saved song replays locally without Gemini calls
- **GIVEN** a previously transcribed song is listed on Saved Transcriptions
- **WHEN** the user taps the saved song card
- **THEN** the system opens the Editorial Transcript Reader with the saved segments and local audio ready to play and scrub offline
