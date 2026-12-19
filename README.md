# TransAudio

A Swiss Cobalt Minimalist audio transcription mobile app built with **Flutter**, designed in **Google Stitch** (`TransAudio UI Design` — 26 mobile screens), and powered by Google's dedicated **Gemini 3.5 Transcribe** models (`gemini-3.5-transcribe` and `gemini-3.5-transcribe-live`).

Built as a zero-backend, local-first portfolio app supporting both **Bring Your Own Key (BYOK)** and an instant offline **Demo Mode** so reviewers can explore the complete workflow immediately without credentials.

---

## Features

- **Real-Time Live Capture (`gemini-3.5-transcribe-live`)**: Streams 16-bit 16 kHz mono PCM microphone audio over WebSockets (`v1beta` `BidiGenerateContent`) for low-latency interim captions and finalized `MM:SS` segments while teeing raw PCM into a persistent local `.wav` file.
- **Imported Audio & Song Transcription (`gemini-3.5-transcribe`)**: Supports `WAV`, `MP3`, `M4A`, `AAC`, `OGG`, `FLAC`, `AIFF`, and `MPEG` via Gemini Files API resumable upload (with `PROCESSING -> ACTIVE` polling) and `v1beta/interactions`, automatically deleting temporary remote files after completion.
- **Saved Transcriptions Library (`3d. Saved Transcriptions`)**: Automatically saves every transcribed song and live voice note locally alongside a persistent copy of its audio file — search by title or lyrics/transcript, filter by `All` / `Songs` / `Voice`, swipe to delete with Undo, and tap any saved item to **listen and scrub offline without re-importing or calling Gemini again**.
- **Verbatim vs. Smart Clean Modes**:
  - **Verbatim (Timestamps)** *(default)*: Word-level timestamps (`word_info`) grouped into clean editorial paragraphs with tappable `MM:SS` margin markers that scrub local audio playback.
  - **Smart Clean**: Automatic disfluency removal, punctuation, and structured prose formatting.
- **Editorial Transcript Reader**: Inline title rename (synced back to Saved Transcriptions), animated spoken waveform visualizer, one-tap full transcript clipboard copy, and a floating play/pause/seek transport dock.
- **Offline Demo Mode**: Tap *"Try Demo without a key"* on onboarding (or after removing a key) to walk through audio staging, simulated live captions, and real bundled `.wav` playback + `MM:SS` scrubbing with zero network calls.
- **Complete Runtime Error Recovery (`E1`–`E8`)**: Every Stitch error screen is wired to real failure conditions including lossless `E4` retry using locally preserved audio.

---

## Design System (Google Stitch — Cobalt Minimalist)

- **Palette (Light Mode)**: Deep Cobalt `#0047C1`, Electric Cobalt `#155EEF`, Pure White `#FFFFFF`, Cool White `#FAF8FF`, Tinted Surface `#F2F3FF`, Hairline Outline `#DFE1F4`, Deep Ink `#191B24`, Slate `#434655`.
- **Editorial Typography Trio**: `Instrument Serif` (italic Cobalt accent display headings), `Plus Jakarta Sans` (body prose & UI controls), and `IBM Plex Mono` (tabular `MM:SS` timestamps, step pills, and diagnostics).
- **Brand Mark**: Custom 10-bar Cobalt soundwave sliced diagonally by a thunderbolt — implemented across Android 8–15 Adaptive Icons, Android legacy mipmaps, iOS `AppIcon`, and in-app splash/loading views.

---

## Google Stitch Screen Catalog (All 26 Screens)

Project: **TransAudio UI Design** (`projects/17059196561697337516`, mobile `390×884` / `390×1028`)

### Onboarding & Access

| # | Stitch Screen | Viewport | Flutter Route | Implementation |
| :-: | :--- | :-: | :--- | :--- |
| 1 | `1. Launch & Logo Animation` | `390×884` | `/splash` | `lib/features/onboarding/splash_screen.dart` |
| 2 | `1b. Welcome & Profile Setup` | `390×884` | `/onboarding/profile` | `lib/features/onboarding/onboarding_profile_screen.dart` |
| 3 | `1c. Onboarding: Gemini API Key` | `390×884` | `/onboarding/key` | `lib/features/onboarding/onboarding_key_screen.dart` |
| 4 | `Concept: Editorial Keycard` | `390×884` | `/onboarding/key` | Editorial keycard layout integrated into `onboarding_key_screen.dart` |
| 5 | `1d. Onboarding: Permissions` | `390×884` | `/onboarding/permissions` | `lib/features/onboarding/onboarding_permissions_screen.dart` |
| 6 | `1d. Onboarding: Permissions (Allowed)` | `390×884` | `/onboarding/permissions` | Granted permission state (`2 OF 2 PERMISSIONS GRANTED`) in `onboarding_permissions_screen.dart` |
| 7 | `1e. Onboarding Complete` | `390×884` | `/onboarding/complete` | `lib/features/onboarding/onboarding_permissions_screen.dart` |

### Core Workspace: Voice Canvas, Staging, Saved Library & Reader

| # | Stitch Screen | Viewport | Flutter Route | Implementation |
| :-: | :--- | :-: | :--- | :--- |
| 8 | `Concept: Editorial Voice Canvas` | `390×884` | `/canvas` | `lib/features/voice_canvas/voice_canvas_screen.dart` |
| 9 | `3b. Imported Audio Staging` | `390×884` | `/staging` | `lib/features/voice_canvas/audio_staging_screen.dart` *(transitions through `/transcribing`)* |
| 10 | `3d. Saved Transcriptions` | `390×884` | `/saved` | `lib/features/saved/saved_transcriptions_screen.dart` |
| 11 | `Concept: Editorial Transcript Reader` | `390×1028` | `/reader` | `lib/features/reader/transcript_reader_screen.dart` |

### Preferences, API Key Lifecycle & Profile

| # | Stitch Screen | Viewport | Flutter Route | Implementation |
| :-: | :--- | :-: | :--- | :--- |
| 12 | `Concept: Split Sheet Preferences` | `390×884` | `/preferences` | `lib/features/preferences/preferences_screen.dart` |
| 13 | `5b. Preferences Saved` | `390×884` | `/preferences/saved` | `lib/features/preferences/preferences_screen.dart` |
| 14 | `5c. API Key Removed` | `390×884` | `/preferences/key-removed` | `lib/features/preferences/key_lifecycle_screens.dart` |
| 15 | `5d. Add New Key` | `390×884` | `/preferences/add-key` | `lib/features/preferences/key_lifecycle_screens.dart` |
| 16 | `5e. API Key Restored` | `390×884` | `/preferences/key-restored` | `lib/features/preferences/key_lifecycle_screens.dart` |
| 17 | `6. Edit Profile` | `390×884` | `/profile/edit` | `lib/features/preferences/edit_profile_screens.dart` |
| 18 | `6b. Profile Saved` | `390×884` | `/profile/saved` | `lib/features/preferences/edit_profile_screens.dart` |

### Runtime-Mapped Error Recovery (`E1`–`E8`)

| # | Stitch Screen | Viewport | Flutter Route | Runtime Trigger & Recovery |
| :-: | :--- | :-: | :--- | :--- |
| 19 | `E1. Invalid Gemini API Key` | `390×884` | `/error/e1` | Post-onboarding `401`/`403`/`429` -> Update key (`5d`) |
| 20 | `E2. Microphone Access Denied` | `390×884` | `/error/e2` | OS mic permission denied -> Open Device Settings |
| 21 | `E3. Unsupported Audio File` | `390×884` | `/error/e3` | Invalid format or duration cap exceeded -> Choose Another File |
| 22 | `E4. Transcription Interrupted` | `390×884` | `/error/e4` | Network/API drop -> Preserves local file/WAV for lossless Retry |
| 23 | `E5. No Speech Detected` | `390×884` | `/error/e5` | Empty transcript output -> Return to Voice Canvas |
| 24 | `E6. Profile Update Failed` | `390×884` | `/error/e6` | Blank name or save error on `6` -> Retry Edit Profile |
| 25 | `E7. Onboarding Profile Error` | `390×884` | `/error/e7` | Blank name or save error on `1b` -> Back to Profile Setup |
| 26 | `E8. Onboarding Gemini Key Error` | `390×884` | `/error/e8` | Invalid key on `1c` -> Try Another Key or Demo Mode |

*(All 8 error screens are implemented in `lib/features/errors/error_screen.dart`.)*

---

## Architecture

```text
lib/
  app.dart                     # TransAudioApp + production 26-screen GoRouter registry
  main.dart                    # Bootstrap (SharedPreferences + ProviderScope)
  core/
    models/                    # UserProfile, TranscriptionMode, TranscriptSession, AppError
    providers/                 # Riverpod 3 notifiers (config, saved transcripts, active session)
    router/                    # GoRouter routes & onboarding/key/Demo Mode guards
    storage/                   # flutter_secure_storage, shared_preferences, SavedTranscriptsStore
    theme/                     # Cobalt Minimalist ThemeData & Editorial UI primitives
  services/
    gemini/                    # Direct v1beta REST & WebSocket clients + paragraph grouper
    audio/                     # 16kHz PCM recorder w/ WAV tee, file validator, just_audio wrapper
    demo/                      # Bundled sample WAV asset + pre-computed transcript service
  features/
    onboarding/                # 1, 1b, 1c, 1d, 1e
    voice_canvas/              # Voice Canvas, 3b. Audio Staging, Transcribing progress
    saved/                     # 3d. Saved Transcriptions (search, filter, swipe-delete, offline reopen)
    reader/                    # Editorial Transcript Reader + waveform + MM:SS scrubbing transport
    preferences/               # Split Sheet Preferences, 5b-5e key lifecycle, 6/6b Edit Profile
    errors/                    # E1-E8 editorial error recovery screens
```

## Getting Started

### Prerequisites

- Flutter SDK (tested on Flutter `3.50.3` / Dart `3.14.3`)
- Android SDK (`compileSdk = 37`, `minSdk = 23`) / `adb` or Xcode (iOS)
- Optional: A free [Google AI Studio](https://aistudio.google.com/) Gemini API key (or use built-in **Demo Mode** without a key)

### Run Locally

```bash
flutter pub get
flutter run
```

### Verification

```bash
flutter analyze
flutter test
flutter build apk --debug
```

## Privacy & BYOK Model

- Your Gemini API key is validated via a zero-token `GET /v1beta/models/gemini-3.5-transcribe` call and stored exclusively in encrypted device storage (`flutter_secure_storage` — Android Keystore / iOS Keychain).
- Audio uploaded to the Gemini Files API is removed via best-effort `DELETE /v1beta/files/{id}` as soon as transcription completes.
- Saved transcriptions, local audio recordings, profile details, and preferences remain strictly on-device.
