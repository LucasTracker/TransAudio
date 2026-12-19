# onboarding-and-access Specification

## Purpose

Defines the first-launch onboarding experience, local user profile creation, Bring-Your-Own-Key (BYOK) Gemini API key verification, device permission requests, and Demo Mode entry that grant access to the TransAudio workspace.

## Requirements

### Requirement: Launch splash and route resolution
The system SHALL display an animated launch screen on startup and route the user to onboarding when setup is incomplete or directly to the Voice Canvas when an active Gemini API key or Demo Mode session is already configured.

#### Scenario: First launch routes to onboarding
- **GIVEN** no local profile, Gemini API key, or Demo Mode flag is stored on the device
- **WHEN** the user launches the application and the launch reveal completes
- **THEN** the system navigates to the Welcome & Profile Setup screen

#### Scenario: Returning user routes to Voice Canvas
- **GIVEN** onboarding is completed and either a Gemini API key is stored locally or Demo Mode is active
- **WHEN** the user launches the application and the launch reveal completes
- **THEN** the system navigates directly to the Voice Canvas screen

### Requirement: Onboarding profile setup
The system SHALL collect a non-empty full name and an optional local profile photo during step 1 of onboarding and persist them locally on the device.

#### Scenario: Valid profile submission advances to API key step
- **GIVEN** the user is on the Welcome & Profile Setup screen
- **WHEN** the user enters a non-empty full name, optionally selects a profile photo, and taps Next
- **THEN** the system saves the profile locally and advances to the Gemini API Key onboarding screen

#### Scenario: Empty full name triggers onboarding profile error
- **GIVEN** the user is on the Welcome & Profile Setup screen
- **WHEN** the user leaves the full name blank or whitespace-only and taps Next
- **THEN** the system rejects submission and displays the onboarding profile error state

### Requirement: Onboarding Gemini API key validation and local storage
The system SHALL allow the user to enter a Gemini API key with visibility toggle, validate the key against the Gemini API before accepting it, and store valid keys exclusively in encrypted device-local storage.

#### Scenario: Valid API key is stored and advances onboarding
- **GIVEN** the user is on the Gemini API Key onboarding screen
- **WHEN** the user enters a valid Gemini API key and taps Next
- **THEN** the system verifies the key against the Gemini API, stores it securely on the device, disables Demo Mode, and advances to the Permissions onboarding screen

#### Scenario: Invalid or rejected API key routes to onboarding key error
- **GIVEN** the user is on the Gemini API Key onboarding screen
- **WHEN** the user submits a malformed, revoked, or unauthorized key and validation fails
- **THEN** the system does not save the key and routes to the onboarding Gemini key error screen with diagnostic details

### Requirement: Demo Mode entry without an API key
The system SHALL provide a "Try Demo without a key" option on the Gemini API Key onboarding screen and the API Key Removed state so reviewers can explore the application without providing credentials.

#### Scenario: Entering Demo Mode from onboarding
- **GIVEN** the user is on the Gemini API Key onboarding screen
- **WHEN** the user activates "Try Demo without a key"
- **THEN** the system enables Demo Mode locally, completes onboarding access requirements, and unlocks the Voice Canvas with a visible Demo Mode indicator

### Requirement: Onboarding audio and file permissions
The system SHALL present Microphone, File Folder, and Notifications permission controls with live granted count (`X OF 3 PERMISSIONS GRANTED`) during step 3 of onboarding, allowing the user to grant permissions immediately or skip to onboarding completion.

#### Scenario: Granting permissions updates status and completes onboarding
- **GIVEN** the user is on the Onboarding Permissions screen
- **WHEN** the user taps Allow on Microphone, File Folder, and Notifications and grants the OS prompts
- **THEN** each permission control updates to an Allowed state, the counter displays `3 OF 3 PERMISSIONS GRANTED`, and tapping Finish Setup routes through Onboarding Complete to the Voice Canvas

#### Scenario: Skipping permissions still completes onboarding
- **GIVEN** the user is on the Onboarding Permissions screen
- **WHEN** the user taps Skip for now
- **THEN** the system routes through Onboarding Complete to the Voice Canvas and defers permission prompts until the user initiates live capture or file import
