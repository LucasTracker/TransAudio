# Tasks

## 1. Project Scaffold, Theme & Core Infrastructure

- [x] 1.1 Initialize the Flutter mobile project (`android`, `ios`) with `pubspec.yaml` dependencies (`flutter_riverpod`, `go_router`, `flutter_secure_storage`, `shared_preferences`, `record`, `just_audio`, `file_picker`, `image_picker`, `permission_handler`, `web_socket_channel`, `http`, `path_provider`, `google_fonts`) and platform permissions (`RECORD_AUDIO`, `INTERNET`, `READ_MEDIA_AUDIO`/`READ_EXTERNAL_STORAGE` in `AndroidManifest.xml`, `NSMicrophoneUsageDescription` and `NSPhotoLibraryUsageDescription` in `Info.plist`); verify `flutter pub get` and `flutter analyze` succeed cleanly
- [x] 1.2 Implement the unified Cobalt Minimalist `ThemeData`, color/spacing/radius/motion tokens, reusable editorial UI primitives (cobalt primary/secondary pill buttons, hairline cards, monospace pills, italic-accent editorial headings using `Instrument Serif`, `Plus Jakarta Sans`, `IBM Plex Mono`), and verify widget tests render expected color and font tokens
- [x] 1.3 Implement domain models (`UserProfile`, `TranscriptionMode`, `TranscriptSession`, `TranscriptSegment`, `StagedAudioFile`, `AppError`), `SecureKeyStore`, `LocalPrefsStore`, and Riverpod providers; verify unit tests cover secure key CRUD, profile/mode persistence, and Demo Mode flag toggling
- [x] 1.4 Configure `go_router` routes for all 25 screens (onboarding, canvas, staging, transcribing, reader, preferences/profile, and `/error/:code`) with startup redirect guards for incomplete onboarding, active key, and Demo Mode; verify router unit tests cover first-launch, returning-user, removed-key, and Demo Mode redirects

## 2. Gemini 3.5 Transcribe Services & Audio Pipeline

- [x] 2.1 Implement `GeminiKeyValidator` (`GET /v1beta/models/gemini-3.5-transcribe` with `x-goog-api-key`) mapping `200` to valid and `400`/`401`/`403`/`429`/network failures to typed `AppError` diagnostics; verify unit tests with mocked HTTP client pass for all status codes
- [x] 2.2 Implement `GeminiFilesClient` (resumable upload to `POST /upload/v1beta/files` and best-effort `DELETE /v1beta/{file.name}`) and `FileValidator` (MIME/extension allowlist and 30-min Verbatim / 60-min Smart duration checks); verify unit tests cover upload handshake, cleanup on success/failure, and unsupported-file rejections
- [x] 2.3 Implement `GeminiTranscribeClient` (`POST /v1beta/interactions` targeting `models/gemini-3.5-transcribe` in Verbatim word-timestamp mode and Smart Clean mode) plus `TranscriptParagraphGrouper` (grouping word annotations into `MM:SS` editorial paragraphs); verify unit tests with JSON fixtures cover verbatim grouping, smart prose, and empty-transcript detection
- [x] 2.4 Implement `GeminiLiveClient` (`WSS BidiGenerateContent` targeting `models/gemini-3.5-transcribe-live` with setup frame, base64 `audio/pcm;rate=16000` frames, `audioStreamEnd`, and `interimInputTranscription`/`inputTranscription` parsing); verify unit tests with a fake WebSocket stream cover interim updates, verbatim segment timestamping, smart buffer replacement, and disconnect handling
- [x] 2.5 Implement `LivePcmRecorder` (16-bit 16 kHz mono PCM streaming via `record` teed to a local temp file with 44-byte RIFF/WAV header finalization) and `AudioPlayerService` (`just_audio` wrapper with play/pause/seek/position/duration streams); verify unit tests validate generated WAV headers, byte counts, and playback state transitions
- [x] 2.6 Add bundled Demo Mode assets (`assets/demo/` short spoken sample audio clip + pre-computed timestamped transcript JSON) and `DemoTranscriptionService` (file staging playback and simulated live caption stream); verify unit tests confirm Demo Mode produces valid playable sessions without network calls

## 3. Onboarding & Access Flow (`1`, `1b`–`1e`)

- [x] 3.1 Build `1. Launch & Logo Animation` (`/splash`) with the 700ms soundwave-and-thunder reveal and automatic route transition; verify widget tests confirm animation completes and triggers navigation
- [x] 3.2 Build `1b. Welcome & Profile Setup` (`/onboarding/profile`) with `STEP 1 OF 3` pill, local avatar upload via `image_picker`, full name validation, and `E7` routing on invalid/failed save; verify widget tests cover valid submit and blank-name rejection
- [x] 3.3 Build `1c. Onboarding: Gemini API Key` (`/onboarding/key`) with profile confirmation pill, masked key input + visibility toggle, live validation via `GeminiKeyValidator`, `E8` routing on failure, and the "Try Demo without a key" action; verify widget tests cover valid key, rejected key -> `E8`, and Demo Mode bypass
- [x] 3.4 Build `1d. Onboarding: Permissions` (`/onboarding/permissions`) with Microphone and File Folder cards, live `X OF 2 PERMISSIONS GRANTED` counter, OS permission triggers, Skip for now, and `1e. Onboarding Complete` (`/onboarding/complete`); verify widget tests cover toggling granted states and completing/skipping to `/canvas`

## 4. Voice Canvas & Imported Audio Staging (`Voice Canvas`, `3b`, Transcribing)

- [x] 4.1 Build `Editorial Voice Canvas` (`/canvas`) with Cobalt acoustic wave ribbon visual, Settings button, optional Demo Mode badge, live listening pill (`Listening live...` + `MM:SS` timer + interim caption preview), Capture live toggle, and Import file picker; verify widget tests cover idle, live recording, Demo Mode, and denied-mic -> `E2` routing
- [x] 4.2 Build `3b. Imported Audio Staging` (`/staging`) displaying filename, duration, size, static Cobalt waveform preview, Replace file, Cancel, and Transcribe Audio CTA, plus the `/transcribing` progress screen wired to unary upload/transcription and Demo Mode; verify widget tests cover staging updates, unsupported file -> `E3`, interruption -> `E4`, and empty output -> `E5`

## 5. Editorial Transcript Reader (`Transcript Reader`)

- [x] 5.1 Build `Editorial Transcript Reader` (`/reader`) with top navigation, Copy full transcript button (with brief checkmark confirmation), date/duration metadata, inline title rename, and animated spoken waveform visualizer synced to playback state; verify widget tests cover inline rename and clipboard copy formatting
- [x] 5.2 Implement the timestamped paragraph list (`MM:SS` tabular margin markers with active-passage highlight and tap-to-scrub via `AudioPlayerService`, hiding markers in Smart Clean mode) and floating bottom play/pause/seek transport dock; verify widget tests cover tapping a timestamp to seek playback, Smart Clean layout, and play/pause state sync

## 6. Preferences, API Key Lifecycle & Profile Management (`5`, `5b`–`5e`, `6`, `6b`)

- [x] 6.1 Build `Split Sheet Preferences` (`/preferences`) with full-bleed tinted profile band, avatar quick-change, Key Status (`Active`/`Removed`/`Demo Mode`), masked Gemini API key input with visibility toggle, Gemini 3.5 Transcribe mode selector (`Verbatim (Timestamps)` / `Smart Clean`), Delete Key, and Save Changes -> `5b. Preferences Saved`; verify widget tests cover mode persistence and key status states
- [x] 6.2 Build the API key lifecycle screens (`5c. API Key Removed` with Add New Key + Try Demo options, `5d. Add New Key` with live validation and `E1` failure routing, `5e. API Key Restored`); verify widget tests cover full delete -> add -> restore and invalid-key error flows
- [x] 6.3 Build `6. Edit Profile` (`/profile/edit`) and `6b. Profile Saved` (`/profile/saved`) with display name validation, local avatar update, and `E6` routing on error; verify widget tests cover successful edit and invalid-name -> `E6` routing

## 7. Runtime-Mapped Error Recovery (`E1`–`E8`)

- [x] 7.1 Implement the unified editorial error screen framework and all eight error views (`E1. Invalid Gemini API Key`, `E2. Microphone Access Denied`, `E3. Unsupported Audio File`, `E4. Transcription Interrupted`, `E5. No Speech Detected`, `E6. Profile Update Failed`, `E7. Onboarding Profile Error`, `E8. Onboarding Gemini Key Error`) with diagnostic details and contextual recovery routes; verify widget tests cover rendering and every recovery CTA across `E1`–`E8`
- [x] 7.2 Wire `E4` lossless retry so interrupted file uploads re-submit the staged file and interrupted live streams submit the locally captured `.wav` file to unary `gemini-3.5-transcribe`; verify unit/widget tests confirm retry succeeds without losing captured audio

## 8. Integration Verification & Portfolio Polish

- [x] 8.1 Run full `flutter analyze` and `flutter test` across all unit and widget tests, fixing any warnings or failures until green
- [x] 8.2 Verify end-to-end flows on an Android device/emulator via `adb` (Demo Mode onboarding -> staging -> real audio playback & `MM:SS` scrubbing; BYOK live mic streaming -> local WAV replay; imported file Verbatim vs Smart Clean; `E1`–`E8` recovery paths) and confirm README documents setup, architecture, and BYOK/Demo usage

## Workflow follow-up

- Archive the change with `/openspec-archive-change` once implementation and review are complete.
