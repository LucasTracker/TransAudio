# error-recovery Specification

## Purpose

Defines the eight dedicated full-screen error states (`E1`–`E8`) mapped to real runtime failures across authentication, OS permissions, audio validation, network interruption, empty speech output, and profile persistence, each with a clear recovery path.

## Requirements

### Requirement: API key authentication and quota error screens (E1 and E8)
The system SHALL route authentication, revocation, or quota failures (`HTTP 401`, `HTTP 403`, `HTTP 429`, or WebSocket auth close) during onboarding to `E8` (Onboarding Gemini Key Error) and during post-onboarding settings or transcription to `E1` (Invalid Gemini API Key), displaying the diagnostic status code and recovery actions.

#### Scenario: Post-onboarding transcription receives HTTP 401
- **GIVEN** the user initiates transcription with a stored Gemini API key that has been revoked
- **WHEN** the Gemini API responds with HTTP 401 or `API_KEY_INVALID`
- **THEN** the system navigates to `E1` (Invalid Gemini API Key), displays the diagnostic code, and provides Update API Key (`5d`) and Back to Setup actions

#### Scenario: Onboarding key verification fails
- **GIVEN** the user is completing step 2 of onboarding (`1c`)
- **WHEN** Gemini API key validation fails with an authentication or format error
- **THEN** the system navigates to `E8` (Onboarding Gemini Key Error) and provides a retry path back to `1c`

### Requirement: Microphone permission denied error screen (E2)
The system SHALL display `E2` (Microphone Access Denied) whenever live capture is attempted without microphone permission and provide a direct action to open the device's OS app settings.

#### Scenario: User denies microphone access and taps Capture live
- **GIVEN** the OS microphone permission is denied or permanently denied
- **WHEN** the user triggers Capture live on the Voice Canvas
- **THEN** the system navigates to `E2` (Microphone Access Denied) with an Open Settings action that launches OS app settings and a back action to the Voice Canvas

### Requirement: Unsupported audio file error screen (E3)
The system SHALL display `E3` (Unsupported Audio File) whenever a selected file fails MIME/extension validation or exceeds Gemini 3.5 Transcribe duration limits, allowing the user to immediately choose another file.

#### Scenario: User picks an unsupported video or text file
- **GIVEN** the user opens the file picker from Voice Canvas or Audio Staging
- **WHEN** the user selects a file whose format is not in the supported audio set or exceeds the maximum duration
- **THEN** the system navigates to `E3` (Unsupported Audio File), names the validation reason, and offers Choose Another File and Back to Voice Canvas actions

### Requirement: Transcription interrupted error screen with audio preservation (E4)
The system SHALL preserve the staged imported file or locally captured recording on any network drop, timeout, or WebSocket disconnect during transcription and display `E4` (Transcription Interrupted) with a one-tap Retry Transcription action.

#### Scenario: Network disconnects mid-transcription
- **GIVEN** an imported file upload or live stream is actively transcribing
- **WHEN** the network connection drops or the Gemini endpoint returns a transient 5xx/timeout error
- **THEN** the system preserves the local audio file and progress state, navigates to `E4` (Transcription Interrupted), and provides Retry Transcription and Check API & Engine Settings actions

#### Scenario: Retrying from E4 resumes transcription of preserved audio
- **GIVEN** the user is on `E4` (Transcription Interrupted) with a preserved audio file
- **WHEN** the user taps Retry Transcription
- **THEN** the system re-submits the preserved audio file to `gemini-3.5-transcribe` without forcing the user to re-pick or re-record

### Requirement: No speech detected error screen (E5)
The system SHALL display `E5` (No Speech Detected) when a completed live or file transcription yields an empty or whitespace-only transcript.

#### Scenario: Silent recording completes transcription
- **GIVEN** the user records or imports an audio clip containing only silence or non-speech noise
- **WHEN** Gemini 3.5 Transcribe completes with empty transcript output
- **THEN** the system navigates to `E5` (No Speech Detected) with actions to return to the Voice Canvas to try again

### Requirement: Profile and onboarding profile failure error screens (E6 and E7)
The system SHALL display `E7` (Onboarding Profile Error) when profile validation or storage fails during onboarding (`1b`), and `E6` (Profile Update Failed) when saving profile edits fails from Edit Profile (`6`).

#### Scenario: Profile update fails after onboarding
- **GIVEN** the user is editing their profile on screen `6`
- **WHEN** the submitted name is invalid or local avatar/profile storage fails
- **THEN** the system navigates to `E6` (Profile Update Failed) and lets the user return to Edit Profile to retry without losing their previous saved profile

#### Scenario: Profile setup fails during onboarding
- **GIVEN** the user is on Welcome & Profile Setup (`1b`)
- **WHEN** the submitted name is blank or local storage fails
- **THEN** the system navigates to `E7` (Onboarding Profile Error) and lets the user return to `1b` to fix and resubmit
