# Proposal

## Why

TransAudio has a complete 25-screen mobile UI design (`TransAudio UI Design` in Google Stitch) built around a Swiss Cobalt Minimalist aesthetic, but no working application yet. Building a cross-platform Flutter portfolio app backed by Google's dedicated Gemini 3.5 Transcribe models (`gemini-3.5-transcribe` and `gemini-3.5-transcribe-live`) brings the design to life with low-latency live transcription, file transcription with tappable `MM:SS` timestamps, and a zero-backend BYOK + Demo Mode experience that recruiters and reviewers can immediately try.

## What Changes

- Initialize a greenfield **Flutter (Dart)** mobile application targeting Android and iOS using `flutter_riverpod` for state management and `go_router` for declarative routing and onboarding/access guards.
- Implement all **25 Stitch screens** unified under the **Cobalt Minimalist** light theme (`#0047C1` primary on `#FFFFFF`/`#FAF8FF` surfaces) and the **Editorial typography trio** (`Instrument Serif`, `Plus Jakarta Sans`, `IBM Plex Mono`).
- Implement **Onboarding & BYOK Access** (`1`, `1b`–`1e`): launch logo reveal, local profile setup (full name + avatar), Gemini API key setup with live zero-cost validation (`GET /v1beta/models/gemini-3.5-transcribe`), microphone & file folder permissions, plus a subtle **"Try Demo without a key"** path backed by a bundled sample audio clip and pre-computed timestamped transcript.
- Implement **Dual Gemini 3.5 Transcribe Pipelines** directly from Dart (HTTPS + WSS, `v1beta`):
  - **Live Capture** (`Editorial Voice Canvas`): stream 16-bit 16 kHz mono PCM microphone audio to `gemini-3.5-transcribe-live` over WebSockets while teeing raw audio to a local `.wav` file so the finished session is immediately replayable and scrubbable.
  - **File Import** (`3b. Imported Audio Staging`): select WAV/MP3/M4A/AAC/OGG/FLAC/AIFF files, upload via Gemini Files API resumable upload, transcribe with `gemini-3.5-transcribe` (`v1beta/interactions`), and clean up the temporary remote file URI afterward.
- Implement the **Editorial Transcript Reader** with recording date/duration metadata, inline title rename (defaulting to filename/date), animated spoken soundwave visualizer, tappable `MM:SS` margin timestamps that seek local audio playback, full transcript copy, and floating play/pause transport controls.
- Implement **Split Sheet Preferences & Profile Management** (`5b`–`5e`, `6`, `6b`): edit display name and avatar, manage/remove/restore the securely stored BYOK Gemini API key, and switch the Gemini 3.5 Transcribe mode between **Verbatim (Timestamps)** (default) and **Smart Clean** (formatted prose without per-paragraph timestamps).
- Implement **Saved Transcriptions (`3d. Saved Transcriptions`)**: automatically persist every transcribed song and live voice capture locally alongside a persistent copy of its audio file so users can search, filter (`All`, `Songs`, `Voice`), delete, and reopen any transcript with offline playback and `MM:SS` scrubbing without re-importing or calling Gemini again.
- Implement **Runtime-Mapped Error Recovery (`E1`–`E8`)**: wire every Stitch error screen to real API, permission, validation, network, and empty-transcript failure modes, preserving staged/recorded audio on interruption (`E4`) for one-tap retry.

### Out of Scope

- Backend servers, cloud accounts, authentication, or cross-device sync.
- Dark mode toggle (light mode Cobalt Minimalist is the sole MVP theme; dark tokens may be added later).
- Speaker diarization UI, custom vocabulary management UI, or AI-generated editorial titles.

## Capabilities

### New Capabilities

- `onboarding-and-access`: Launch animation, local profile setup, BYOK Gemini API key storage and validation, OS audio/file permissions onboarding, and zero-key Demo Mode access.
- `audio-transcription`: Real-time streaming live microphone transcription (`gemini-3.5-transcribe-live`) with local WAV teeing, imported audio staging and unary file transcription (`gemini-3.5-transcribe`) in Verbatim or Smart Clean mode, and Demo Mode sample transcription/playback.
- `transcript-reader`: Editorial reading and playback experience with inline title editing, animated waveform visualizer, tappable `MM:SS` timestamp-to-audio scrubbing, copy-to-clipboard, and floating transport bar.
- `saved-transcriptions`: Local Saved Transcriptions library (`3d. Saved Transcriptions`) with automatic persistence of transcripts and audio copies, search, `All`/`Songs`/`Voice` filtering, swipe-to-delete, and offline tap-to-reopen playback without re-uploading to Gemini.
- `preferences-and-profile`: Local profile management (name and avatar), secure BYOK Gemini API key lifecycle (view, replace, remove, restore), and Gemini 3.5 Transcribe mode selection.
- `error-recovery`: Dedicated full-screen error states (`E1`–`E8`) mapped to real authentication, permission, file format, network interruption, silence/no-speech, and profile persistence failures with contextual recovery actions.

### Modified Capabilities

<!-- None — greenfield project with no existing specs. -->

## Impact

- **Repository / Codebase**: New Flutter project scaffold (`lib/`, `assets/demo/`, `android/`, `ios/`, `test/`, `pubspec.yaml`) in `/home/darknet/Documentos/TransAudio`.
- **External APIs**: Direct client integration with Google Gemini Developer API `v1beta` endpoints:
  - `GET /v1beta/models/gemini-3.5-transcribe` (API key validation)
  - `POST /upload/v1beta/files` & `DELETE /v1beta/files/{id}` (resumable audio upload and cleanup)
  - `POST /v1beta/interactions` (`models/gemini-3.5-transcribe`, unary transcription)
  - `WSS /ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent` (`models/gemini-3.5-transcribe-live`, real-time streaming)
- **Key Flutter Dependencies**: `flutter_riverpod`, `go_router`, `flutter_secure_storage`, `shared_preferences`, `record`, `just_audio`, `file_picker`, `image_picker`, `permission_handler`, `web_socket_channel`, `http`, `path_provider`, `google_fonts`.
- **Platform Permissions**: Android (`RECORD_AUDIO`, `INTERNET`, `READ_MEDIA_AUDIO` / legacy `READ_EXTERNAL_STORAGE`) and iOS (`NSMicrophoneUsageDescription`, `NSPhotoLibraryUsageDescription`).
