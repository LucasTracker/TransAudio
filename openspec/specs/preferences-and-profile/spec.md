# preferences-and-profile Specification

## Purpose

Defines local user profile editing, BYOK Gemini API key lifecycle management (view, update, remove, restore), and Gemini 3.5 Transcribe mode configuration within the Split Sheet Preferences flow.

## Requirements

### Requirement: Split Sheet Preferences overview and mode selection
The system SHALL display the user's local avatar and display name, current API key status (`Active`, `Removed`, or `Demo Mode`), masked Gemini API key field with visibility toggle, and a Gemini 3.5 Transcribe mode selector offering `Verbatim (Timestamps)` and `Smart Clean`.

#### Scenario: Saving updated transcription mode shows confirmation
- **GIVEN** the user is on the Split Sheet Preferences screen
- **WHEN** the user changes the transcription mode from `Verbatim (Timestamps)` to `Smart Clean` and taps Save Changes
- **THEN** the system persists the selected mode locally and displays the Preferences Saved confirmation screen (`5b`)

#### Scenario: Demo Mode status is shown when no key is configured
- **GIVEN** Demo Mode is active with no stored Gemini API key
- **WHEN** the user opens Preferences
- **THEN** Key Status indicates `Demo Mode` and provides a direct path to add a personal Gemini API key

### Requirement: BYOK Gemini API key removal and restoration lifecycle
The system SHALL allow users to delete their stored Gemini API key, add a new validated key, and view confirmation states for key removal (`5c`), new key entry (`5d`), and key restoration (`5e`).

#### Scenario: Deleting an active API key wipes local credential
- **GIVEN** a Gemini API key is currently stored on the device
- **WHEN** the user taps Delete Key on Preferences and confirms
- **THEN** the system removes the key from encrypted local storage and routes to the API Key Removed screen (`5c`), offering both Add New Key (`5d`) and Try Demo without a key

#### Scenario: Adding a valid replacement API key restores live access
- **GIVEN** the user is on the Add New Key screen (`5d`) or updating the key in Preferences
- **WHEN** the user enters a valid Gemini API key and saves
- **THEN** the system validates the key against the Gemini API, stores it securely, disables Demo Mode, and displays the API Key Restored confirmation screen (`5e`)

#### Scenario: Saving an invalid replacement key routes to Invalid API Key error
- **GIVEN** the user submits a new or edited Gemini API key in Preferences or Add New Key (`5d`)
- **WHEN** Gemini API validation rejects the key
- **THEN** the system preserves any previously valid state or leaves the key unsaved and routes to the Invalid Gemini API Key error screen (`E1`)

### Requirement: Local profile editing
The system SHALL allow users to edit their display name and change their local avatar photo via the Edit Profile screen (`6`), showing a confirmation screen (`6b`) on success.

#### Scenario: Updating display name and avatar succeeds
- **GIVEN** the user navigates from Preferences to Edit Profile (`6`)
- **WHEN** the user enters a non-empty display name or picks a new local image and saves
- **THEN** the system persists the updated profile locally, refreshes the Preferences header, and displays the Profile Saved confirmation screen (`6b`)

#### Scenario: Invalid profile edit triggers Profile Update Failed error
- **GIVEN** the user is on Edit Profile (`6`)
- **WHEN** the user submits a blank display name or local profile persistence fails
- **THEN** the system does not overwrite valid profile data and routes to the Profile Update Failed error screen (`E6`)
