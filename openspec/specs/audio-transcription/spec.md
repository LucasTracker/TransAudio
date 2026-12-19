# audio-transcription Specification

## Purpose

Defines live microphone streaming transcription, imported audio staging and unary file transcription using Gemini 3.5 Transcribe models, and Demo Mode sample transcription and playback behavior.

## Requirements

### Requirement: Voice Canvas dual-entry workspace
The system SHALL present the Voice Canvas as the primary workspace offering two actions: Capture live microphone recording and Import file from device storage, along with access to Preferences and a Demo Mode badge when Demo Mode is active.

#### Scenario: Starting Voice Canvas with an active key
- **GIVEN** the user has a valid stored Gemini API key
- **WHEN** the Voice Canvas opens
- **THEN** the system displays the Capture live action, the Import file action, and the Settings trigger without a Demo Mode badge

#### Scenario: Starting Voice Canvas in Demo Mode
- **GIVEN** Demo Mode is active and no Gemini API key is configured
- **WHEN** the Voice Canvas opens
- **THEN** the system displays a visible Demo Mode badge alongside the Capture live and Import file actions

### Requirement: Live microphone streaming transcription with local audio capture
The system SHALL stream 16-bit 16 kHz mono PCM microphone audio in real time to the live transcription model (`gemini-3.5-transcribe-live`) while simultaneously writing the captured audio to a local file so the completed recording can be played back and scrubbed.

#### Scenario: Live recording captures interim captions, finalized segments, and local audio
- **GIVEN** microphone permission is granted and a valid Gemini API key is configured
- **WHEN** the user starts Capture live, speaks, and stops recording
- **THEN** the system displays the live listening indicator with an elapsed `MM:SS` timer, updates interim captions while speaking, records finalized transcript segments with their start `MM:SS` timestamps, closes the audio stream cleanly, saves the local audio recording, and opens the Transcript Reader

#### Scenario: Live capture in Smart Clean mode
- **GIVEN** the user has selected Smart Clean mode in Preferences
- **WHEN** the user completes a live microphone recording
- **THEN** the system requests Smart mode transcription on the live session, updates the transcript text with cleaned formatted prose, and opens the Transcript Reader with playable local audio

#### Scenario: Live capture without microphone permission
- **GIVEN** microphone permission is denied or permanently denied
- **WHEN** the user taps Capture live
- **THEN** the system does not start recording and routes to the Microphone Access Denied error screen

### Requirement: Imported audio validation and staging
The system SHALL allow the user to pick a local audio file, validate that its format is supported (`WAV`, `MP3`, `M4A`, `AAC`, `OGG`, `FLAC`, `AIFF`, `MPEG`) and within model limits (up to 60 minutes, or 30 minutes in Verbatim mode with timestamps), and stage it with filename, duration, file size, static waveform preview, and Replace/Cancel/Transcribe actions.

#### Scenario: Supported audio file opens staging screen
- **GIVEN** the user taps Import file on the Voice Canvas
- **WHEN** the user selects a supported audio file within duration limits
- **THEN** the system navigates to the Imported Audio Staging screen showing the file name, duration, file size, waveform preview, Replace option, and Transcribe Audio action

#### Scenario: Replacing a staged file updates staging metadata
- **GIVEN** an audio file is staged on the Imported Audio Staging screen
- **WHEN** the user taps Replace and selects another supported audio file
- **THEN** the staging card updates immediately to show the newly selected file's metadata and duration

#### Scenario: Unsupported audio file routes to error screen
- **GIVEN** the user selects a file from the device picker
- **WHEN** the file format is unsupported or exceeds duration limits
- **THEN** the system rejects the file and routes to the Unsupported Audio File error screen

### Requirement: Unary file transcription via Gemini 3.5 Transcribe
The system SHALL upload staged audio files via the Gemini Files API, transcribe them with `gemini-3.5-transcribe` according to the active transcription mode, remove the temporary remote file URI after completion, and open the Transcript Reader with the resulting transcript and local audio file.

#### Scenario: File transcription in Verbatim mode produces timestamped paragraphs
- **GIVEN** an audio file is staged and Preferences is set to Verbatim (Timestamps) mode
- **WHEN** the user taps Transcribe Audio
- **THEN** the system uploads the file, requests `gemini-3.5-transcribe` in verbatim mode with word-level timestamps, groups words into readable paragraphs anchored to their `MM:SS` start timestamps, deletes the temporary uploaded file URI, and opens the Transcript Reader

#### Scenario: File transcription in Smart Clean mode produces formatted prose
- **GIVEN** an audio file is staged and Preferences is set to Smart Clean mode
- **WHEN** the user taps Transcribe Audio
- **THEN** the system uploads the file, requests `gemini-3.5-transcribe` in smart mode without word-level timestamps, deletes the temporary uploaded file URI, and opens the Transcript Reader showing cleaned prose

#### Scenario: Empty transcript triggers No Speech Detected error
- **GIVEN** a live recording or imported file transcription completes successfully at the API level
- **WHEN** the returned transcript contains no spoken text
- **THEN** the system routes to the No Speech Detected error screen instead of opening an empty Transcript Reader

### Requirement: Demo Mode transcription experience
The system SHALL allow users in Demo Mode to complete both the imported audio staging flow and a simulated live recording flow using a bundled sample audio clip and pre-computed timestamped transcript without making external Gemini API calls.

#### Scenario: Demo Mode file import plays real bundled audio
- **GIVEN** Demo Mode is active
- **WHEN** the user taps Import file and confirms Transcribe Audio on the staging screen
- **THEN** the system stages the bundled sample audio file, simulates transcription progress without network calls, and opens the Transcript Reader with the playable sample audio and tappable `MM:SS` timestamps

#### Scenario: Demo Mode live capture simulates real-time captions
- **GIVEN** Demo Mode is active
- **WHEN** the user taps Capture live and stops after the simulated stream begins
- **THEN** the system streams simulated live interim/final captions with elapsed `MM:SS` timing and opens the Transcript Reader backed by the bundled sample audio
