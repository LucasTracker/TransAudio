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
The system SHALL provide a Saved Transcriptions screen accessible from the Voice Canvas with live search across titles and transcript text, `All (N)`, `Songs`, and `Voice` filter pills, a per-card delete action button alongside the reopen action, and swipe-to-delete that opens the removal confirmation modal.

#### Scenario: Filtering and searching saved transcriptions
- **GIVEN** the Saved Transcriptions library contains both `SONG` and `VOICE` entries
- **WHEN** the user selects the `Songs` or `Voice` filter pill or types a search query
- **THEN** the list updates immediately to show only matching entries, or displays an empty-state message when none match

#### Scenario: Each saved transcription card exposes both reopen and delete actions
- **GIVEN** the Saved Transcriptions library contains at least one saved entry
- **WHEN** the Saved Transcriptions screen renders
- **THEN** each saved transcription card displays its category icon, title, metadata (`SONG`/`VOICE`, `MM:SS` duration, date), a trash icon button to initiate removal, and a forward arrow to reopen the entry in the Transcript Reader

### Requirement: Saved transcription removal confirmation modal
The system SHALL display a confirmation modal (`3e. Remove Saved Transcription`) over the Saved Transcriptions list whenever the user taps a card's trash icon button or swipes a card to delete, previewing the target transcription and requiring explicit confirmation before removing it.

#### Scenario: Tapping a card's trash icon opens the removal confirmation modal
- **GIVEN** the Saved Transcriptions screen lists a saved transcription
- **WHEN** the user taps the trash icon button on that transcription card
- **THEN** the system displays the removal confirmation modal over a dimmed backdrop showing the target item's category icon, title, and metadata along with `Remove from Saved`, `Cancel`, and close controls, without navigating to the Transcript Reader

#### Scenario: Swiping a card to delete opens the same removal confirmation modal
- **GIVEN** the Saved Transcriptions screen lists a saved transcription
- **WHEN** the user performs an end-to-start swipe gesture on that transcription card
- **THEN** the system opens the removal confirmation modal for that entry and keeps the card intact unless the user confirms removal

#### Scenario: Canceling or closing the confirmation modal preserves the transcription
- **GIVEN** the removal confirmation modal is open for a saved transcription
- **WHEN** the user taps `Cancel`, taps the modal close (`×`) button, or dismisses the backdrop
- **THEN** the modal closes and the transcription remains saved and visible in the library

#### Scenario: Confirming removal deletes the saved transcription and stops active playback
- **GIVEN** the removal confirmation modal is open for a saved transcription
- **WHEN** the user taps `Remove from Saved`
- **THEN** the system stops background audio playback and clears the active session if the deleted entry is currently loaded, removes the entry from local storage, and transitions to the removal feedback screen

### Requirement: Animated removal feedback and auto-return
The system SHALL display an animated removal confirmation screen (`3e-b. Removing Transcription`) immediately after a saved transcription is removed, showing the cleared item's title, animated completion visuals, and automatic return to Saved Transcriptions once the animation completes.

#### Scenario: Removal feedback animates and returns automatically to Saved Transcriptions
- **GIVEN** the user confirmed removal of a saved transcription
- **WHEN** the `Removing Transcription` screen opens
- **THEN** the screen displays the `LIBRARY UPDATED · 1 ITEM CLEARED` status, the `Transcription removed.` heading, the cleared item's title card with an animated completion checkmark ring and progress bar (without a prototype Replay control), and automatically navigates back to Saved Transcriptions after the animation completes

#### Scenario: Back button returns early from removal feedback
- **GIVEN** the `Removing Transcription` screen is visible while its completion animation or auto-return timer is active
- **WHEN** the user taps the top-left Back button
- **THEN** the system cancels the pending auto-return timer and navigates immediately to Saved Transcriptions

#### Scenario: Removing the final saved transcription returns to the empty library state
- **GIVEN** the Saved Transcriptions library contains only one saved entry
- **WHEN** the user confirms removal of that entry and returns from the removal feedback screen
- **THEN** the Saved Transcriptions screen renders the empty library state (`0 SAVED ITEMS`)

### Requirement: Saved Transcriptions empty library state
The system SHALL render a dedicated empty library state (`3f. Saved Transcriptions (Empty)`) on the Saved Transcriptions screen whenever zero transcriptions are stored, disabling the search input and providing a direct shortcut to import an audio file alongside the bottom action button.

#### Scenario: Empty library renders disabled search, zero count, and editorial empty card
- **GIVEN** the Saved Transcriptions library contains zero entries
- **WHEN** the user opens or returns to the Saved Transcriptions screen
- **THEN** the search field is disabled, the filter pill displays `All (0)`, and the screen displays an empty-state card with `0 SAVED ITEMS`, `Your library is empty`, explanatory copy, an `Import an audio file` action, and the bottom `New Recording or Import` button

#### Scenario: Importing an audio file directly from the empty library state
- **GIVEN** the Saved Transcriptions screen is showing the empty library state
- **WHEN** the user taps `Import an audio file`
- **THEN** the system initiates the audio file import flow (staging the bundled demo sample in Demo Mode, or opening the audio file picker and validating the chosen file before navigating to Audio Staging or the E3 error screen)

#### Scenario: Empty search results remain distinct from an empty library
- **GIVEN** the Saved Transcriptions library contains at least one entry
- **WHEN** the user enters a search query or selects a category filter with zero matching items
- **THEN** the search field remains enabled and the screen shows `"No saved transcriptions match your search."` instead of the `0 SAVED ITEMS` empty-library card

### Requirement: Offline reopen and playback from Saved Transcriptions
The system SHALL reopen any tapped saved transcription directly in the Editorial Transcript Reader with its stored local audio loaded for immediate playback and `MM:SS` scrubbing without uploading audio or making external Gemini API calls.

#### Scenario: Tapping a saved song replays locally without Gemini calls
- **GIVEN** a previously transcribed song is listed on Saved Transcriptions
- **WHEN** the user taps the saved song card
- **THEN** the system opens the Editorial Transcript Reader with the saved segments and local audio ready to play and scrub offline
