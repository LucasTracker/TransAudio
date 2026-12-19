# Design

## Context

TransAudio is a greenfield Flutter mobile application (Android and iOS) translating the 25-screen Google Stitch project `TransAudio UI Design` (`projects/17059196561697337516`) into a portfolio-ready BYOK + Demo Mode transcription app powered by Gemini 3.5 Transcribe. See [proposal.md](./proposal.md) for motivation and scope, and [specs/](./specs/) for normative behavior requirements.

Key constraints shaping this design:
- **Zero backend**: All Gemini API calls originate directly from the Flutter client using the user's locally stored API key (or offline Demo Mode assets).
- **Real-time PCM + local replay**: `gemini-3.5-transcribe-live` requires raw 16-bit little-endian mono PCM at 16 kHz over WebSockets, while the Editorial Transcript Reader requires local audio playback and instant `MM:SS` scrubbing after recording finishes.
- **Exact 25-screen Stitch fidelity**: No extra history database or account layer; all state is scoped to local profile/settings/key plus the active transcription session.

## Goals / Non-Goals

**Goals:**
- Deliver a clean, testable, feature-first Flutter architecture using `flutter_riverpod` and `go_router`.
- Implement direct, transparent Dart clients for Gemini Developer API `v1beta` (Files API, Interactions API for `gemini-3.5-transcribe`, and Live BidiGenerateContent WebSocket for `gemini-3.5-transcribe-live`).
- Unify all 25 Stitch screens onto a single Cobalt Minimalist theme and Editorial typography system.
- Make every error state (`E1`–`E8`) reachable through real failure handling and deterministic unit/widget tests, with lossless retry (`E4`) via local WAV/file preservation.
- Provide a zero-friction Demo Mode backed by real bundled audio playback and scrubbing.

**Non-Goals:**
- Supporting third-party Dart Gemini wrappers that lag behind `v1beta` Interactions / `gemini-3.5-transcribe`.
- Background recording when the OS terminates the app, or multi-session SQLite/Hive transcript libraries.
- Dark mode runtime switching in MVP (dark tokens from Stitch are reserved for future work).

## Decisions

### 1. Feature-First Flutter Architecture with Riverpod & GoRouter

Organize `lib/` by vertical feature boundaries backed by shared core primitives:

```text
lib/
  app.dart
  main.dart
  core/
    theme/        # Cobalt Minimalist ThemeData, tokens, Editorial text styles
    router/       # go_router routes, onboarding/key/demo redirect guards
    storage/      # SecureKeyStore (flutter_secure_storage), LocalPrefsStore (shared_preferences)
    models/       # UserProfile, TranscriptionMode, TranscriptSession, TranscriptSegment, AppError
  services/
    gemini/       # GeminiKeyValidator, GeminiFilesClient, GeminiTranscribeClient, GeminiLiveClient
    audio/        # LivePcmRecorder (record + WAV tee), AudioPlayerService (just_audio), FileValidator
    demo/         # DemoTranscriptionService (bundled audio asset + fixture + simulated live stream)
  features/
    onboarding/   # 1, 1b, 1c, 1d, 1e
    voice_canvas/ # Voice Canvas + live listening dock + 3b Imported Audio Staging + Transcribing progress
    reader/       # Editorial Transcript Reader + waveform painter + inline title edit + transport dock
    preferences/  # Split Sheet Preferences + 5b, 5c, 5d, 5e + 6, 6b Edit Profile
    errors/       # E1..E8 full-screen editorial error views
assets/
  demo/           # Bundled sample audio clip + pre-computed timestamped transcript JSON
  images/         # Cobalt acoustic wave ribbon & brand logo SVG/vector
```

- **Why `flutter_riverpod` + `go_router`**: Compile-safe dependency injection makes swapping `GeminiTranscribeClient`/`GeminiLiveClient` with `DemoTranscriptionService` or test fakes trivial, and `go_router` cleanly expresses route guards for first-launch onboarding, removed keys, and Demo Mode.
- **Alternatives considered**: `provider` (more manual DI wiring for async streaming states) and `flutter_bloc` (heavier boilerplate for a single-session portfolio app).

### 2. Unified Cobalt Minimalist Theme & Editorial Typography

Inspecting the Stitch project showed slight font drift between `design.md` (`Alata`/`Instrument Sans`/`Red Hat Mono`), `E1` (`Syne`/`DM Sans`), and the refined Editorial Concept screens (`Instrument Serif` + `Plus Jakarta Sans` + `IBM Plex Mono`).

- **Decision**: Standardize all 25 screens in `core/theme/` on the **Editorial trio** via `google_fonts`:
  - Display / headlines: `Instrument Serif` (with italic `#0047C1` accent spans matching Stitch copy)
  - UI labels / body prose: `Plus Jakarta Sans`
  - Timestamps / diagnostics / step pills: `IBM Plex Mono` (`FontFeature.tabularFigures()`)
- **Palette (Light Mode)**: `primary #0047C1`, `primaryContainer #155EEF`, `background #FFFFFF`, `surface #FAF8FF`, `surfaceContainerLow #F2F3FF`, `onSurface #191B24`, `onSurfaceVariant #434655`, `outlineVariant #DFE1F4`, `error #BA1A1A`.
- **Elevation & Motion**: Flat tonal surfaces with `1px` `outlineVariant` borders; `120ms` ease-out control states, `260ms` decelerating surface transitions, `700ms` launch logo reveal.

### 3. Direct Dart Clients for Gemini 3.5 Transcribe (`v1beta`)

Use `http` and `web_socket_channel` directly against the official `v1beta` endpoints:

1. **Key Validation (`GeminiKeyValidator`)**:
   - `GET https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-transcribe` with header `x-goog-api-key: <key>`.
   - `200 OK` confirms valid key and model availability at zero token cost; `400`/`401`/`403`/`429` map to structured `AppError` codes (`HTTP 401 · API_KEY_INVALID`, etc.) for `E1`/`E8`.

2. **Unary File Transcription (`GeminiFilesClient` + `GeminiTranscribeClient`)**:
   - **Upload**: Resumable upload to `POST https://generativelanguage.googleapis.com/upload/v1beta/files` (`X-Goog-Upload-Protocol: resumable`, `x-goog-api-key`) to obtain `file.uri` and `file.name`, polling `GET /v1beta/{file.name}` if `state == "PROCESSING"` until `ACTIVE`.
   - **Transcribe**: `POST https://generativelanguage.googleapis.com/v1beta/interactions` (with header `Api-Revision: 2026-05-20`) with:
     - `model`: `"gemini-3.5-transcribe"`
     - `input`: `[{"type": "audio", "uri": "<uri>", "mime_type": "<mime_type>"}]`
     - `generation_config.transcription_config`:
       - Verbatim mode: `{"language_codes": [], "mode": {"type": "verbatim", "timestamp_granularities": ["word"]}}`
       - Smart Clean mode: `{"language_codes": [], "mode": "smart"}`
   - **Cleanup**: Best-effort `DELETE https://generativelanguage.googleapis.com/v1beta/{file.name}` in a `finally` block so user audio does not linger on Gemini's 48-hour temp storage.

3. **Live Streaming (`GeminiLiveClient`)**:
   - **Connect**: `wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=<key>`
   - **Setup Frame**:
     ```json
     {
       "setup": {
         "model": "models/gemini-3.5-transcribe-live",
         "generationConfig": { "responseModalities": ["TEXT"] },
         "inputAudioTranscription": { "languageCodes": [] }
       }
     }
     ```
     *(Include `mode: "SMART"` inside `inputAudioTranscription` when Smart Clean mode is active; default verbatim otherwise.)*
   - **Audio Frames**: Stream ~100 ms chunks (~3,200 bytes for 16-bit 16 kHz mono PCM) base64-encoded as `{"realtimeInput": {"audio": {"data": "<b64>", "mimeType": "audio/pcm;rate=16000"}}}`.
   - **Completion**: Send `{"realtimeInput": {"audioStreamEnd": true}}`, wait briefly for the final `serverContent.inputTranscription`, then close the socket cleanly.
   - **Parsing**:
     - `serverContent.interimInputTranscription.text` updates the live caption preview (recording the utterance start elapsed time when an interim utterance begins).
     - `serverContent.inputTranscription.text` commits a finalized `TranscriptSegment(startTime, text)` in Verbatim mode, or replaces the active cumulative buffer in Smart Clean mode.

- **Alternatives considered**: Using a general multimodal model (`gemini-2.5-flash`) with a JSON prompt. Rejected because `gemini-3.5-transcribe` / `gemini-3.5-transcribe-live` provide purpose-built ASR accuracy, native word timestamps, smart formatting, and lower live latency.

### 4. Live PCM Tee to Local WAV + Lossless `E4` Retry

Using the `record` package (`RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1)`):
- Every incoming PCM byte chunk is simultaneously:
  1. Buffered into ~100 ms frames and sent over the Gemini Live WebSocket.
  2. Appended to a temporary PCM file in `getTemporaryDirectory()`, alongside peak amplitude samples for the waveform preview.
- On stop (or on unexpected WebSocket drop), the recorder writes a standard 44-byte RIFF/WAV header for the recorded PCM data to produce a valid local `.wav` file.
- **Payoff**:
  - `just_audio` immediately plays and scrubs the live recording in the Transcript Reader.
  - If the WebSocket drops mid-recording (`E4. Transcription Interrupted`), tapping **Retry Transcription** submits the preserved local `.wav` file to unary `gemini-3.5-transcribe` — the user never loses what they just recorded!

### 5. Editorial Paragraph Grouping for Word-Level Timestamps

`gemini-3.5-transcribe` in Verbatim mode returns word-level start/end timestamps rather than editorial paragraphs. To match the Stitch Transcript Reader's clean margin timestamps (`00:00`, `00:48`, `01:42`):
- Implement a pure, unit-tested `TranscriptParagraphGrouper`:
  - Accumulates words into a `TranscriptSegment` anchored at the first word's `startTime`.
  - Starts a new paragraph when: (a) pause gap between consecutive words >= `1.5s`, OR (b) current paragraph reaches >= `35` words and ends on sentence punctuation (`.`, `?`, `!`), OR (c) hard cap of `60` words.
  - Falls back cleanly to a single `00:00` segment if word annotations are absent (e.g., Smart Clean mode or short single utterance).

### 6. Stitch 25-Screen to `go_router` Route Map

| Stitch Screen(s) | Route | Notes |
| :--- | :--- | :--- |
| `1. Launch & Logo Animation` | `/splash` | 700ms animated soundwave-thunder reveal -> guard redirect |
| `1b. Welcome & Profile Setup` | `/onboarding/profile` | Full name + avatar picker |
| `1c. Onboarding: Gemini API Key` (+ `Concept: Editorial Keycard` layout) | `/onboarding/key` | Key input, visibility toggle, validate + "Try Demo without a key" |
| `1d. Onboarding: Permissions` & `(Allowed)` | `/onboarding/permissions` | Mic + File Folder cards (`X OF 2 PERMISSIONS GRANTED`) + Skip |
| `1e. Onboarding Complete` | `/onboarding/complete` | Confirmation -> `/canvas` |
| `Concept: Editorial Voice Canvas` | `/canvas` | Capture live + Import file + Settings icon + Demo badge |
| `3b. Imported Audio Staging` | `/staging` | File metadata, static waveform, Replace / Cancel / Transcribe |
| Transcribing transition state | `/transcribing` | Animated progress view between staging/retry and reader |
| `Concept: Editorial Transcript Reader` | `/reader` | Inline title rename, animated waveform, `MM:SS` paragraphs, copy, transport dock |
| `Concept: Split Sheet Preferences` | `/preferences` | Profile header, Key Status, masked key, Transcribe Mode selector |
| `5b. Preferences Saved` | `/preferences/saved` | Confirmation state |
| `5c. API Key Removed` | `/preferences/key-removed` | Offers Add New Key (`5d`) or Try Demo |
| `5d. Add New Key` | `/preferences/add-key` | Key entry + validation |
| `5e. API Key Restored` | `/preferences/key-restored` | Confirmation state |
| `6. Edit Profile` & `6b. Profile Saved` | `/profile/edit`, `/profile/saved` | Display name + avatar edit & confirmation |
| `E1`–`E8` Error Screens | `/error/:code` | Typed error payload (`AppError`) drives diagnostic card + recovery routes |

*(Note: Stitch project node `node_1122722377557645255` had a duplicate keycard HTML; `1d. Onboarding: Permissions (Allowed)` node `node_9721359555304750594` is the canonical permissions layout for `/onboarding/permissions`.)*

### 7. Android & iOS Platform Permissions

- **Android (`AndroidManifest.xml`)**: `INTERNET`, `RECORD_AUDIO`, `READ_MEDIA_AUDIO` (API 33+), `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`). Note that `file_picker` uses Android Storage Access Framework (SAF) and works even if the user skipped the File Folder permission in onboarding.
- **iOS (`Info.plist`)**: `NSMicrophoneUsageDescription` (live recording) and `NSPhotoLibraryUsageDescription` (profile avatar selection).

## Risks / Trade-offs

- **Word-level timestamps may slightly reduce ASR accuracy** (documented Gemini 3.5 Transcribe caveat) -> Default to Verbatim + word timestamps so core tap-to-scrub UX works out of the box, while letting users switch to Smart Clean mode in Preferences whenever they prioritize polished prose over scrubbing.
- **30-minute limit in Verbatim mode with timestamps vs 60-minute limit in Smart mode** -> Validate file duration client-side before upload in `FileValidator` against the active mode's ceiling and route violations to `E3` with a clear explanation.
- **`v1beta` Interactions response shape nuances** -> Write defensive JSON parsing in `GeminiTranscribeClient` (handling both `outputs`/`steps` text extraction and word annotation arrays) backed by fixture-based unit tests, and verify against a real API call during integration testing.
- **Live WebSocket connection drops on flaky mobile networks** -> Tee PCM to local `.wav` continuously so `E4` preserves the recording and retries cleanly via unary `gemini-3.5-transcribe`.
- **Android 13+ permission behavior for File Folder** -> Request `Permission.audio` on Android 13+ / `Permission.storage` on Android <=12 for the onboarding card status, while relying on system document pickers (`file_picker`) so file import still succeeds smoothly on iOS and Android even if skipped.
- **Bundled Demo audio size** -> Keep `assets/demo/product_sync_demo.m4a` concise (~25–35 seconds, ~200–350 KB at 64 kbps AAC/M4A) so APK/IPA size stays minimal while still giving reviewers multiple tappable `MM:SS` paragraphs.
