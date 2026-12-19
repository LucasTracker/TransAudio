# Proposal

## Why

TransAudio currently plays saved songs and voice recordings only while the user remains on the Editorial Transcript Reader screen, pausing audio when navigating back and suspending playback when the app moves to the background. Users want to listen to transcribed songs in the background like a music player while browsing other apps on their phone or navigating inside TransAudio, with a live media notification showing the song name, synchronized transcription line, and playback transport controls (aligned with Stitch screen `4b. Background Player Notification`).

## What Changes

- Enable true background audio playback on Android (foreground media service + `WAKE_LOCK` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK` / `POST_NOTIFICATIONS`) and iOS (`UIBackgroundModes: audio` + Lock Screen / Control Center Now Playing integration) backed by `audio_service` and `audio_session` wrapping the existing `just_audio` engine.
- Surface a native OS media notification (Android MediaStyle / system media controls and iOS `MPNowPlayingInfoCenter`) displaying the active song/recording title, live-updating transcription snippet synchronized to the current playback position, interactive seek scrubber bar, and Rewind 10s / Play-Pause / Forward 10s controls, with notification tap returning directly to the Transcript Reader.
- Preserve active audio playback when navigating away from the Transcript Reader inside the app, displaying a persistent Cobalt Minimalist in-app mini-player bar (inspired by Stitch screen `4b. Background Player Notification`) across primary workspace screens (`/canvas`, `/saved`, `/preferences`, etc.) showing song title, live synced transcription snippet with `MM:SS` cue, progress indicator, Rewind 10s / Play-Pause / Forward 10s controls, stop/dismiss action, and tap-to-return to `/reader`.
- Keep Transcript Reader state in sync when returning to an already-playing session (no reload or position reset to `00:00`), add Rewind 10s and Forward 10s controls to the reader transport dock for parity with the notification controls, and propagate inline title renames immediately to the mini-player and OS notification.
- Pause background playback automatically on OS audio focus interruptions (e.g., phone calls, headphones unplugged) and whenever the user begins live microphone recording on the Voice Canvas.
- Request Android 13+ notification permission (`POST_NOTIFICATIONS`) gracefully when starting background playback so system media controls appear without blocking audio playback if denied.
- Keep pitch transposition out of scope (only the playback transport bar—scrubber, `MM:SS` timestamps, Rewind 10s, Play/Pause, Forward 10s—is included, matching the visible Stitch `4b` layout).

## Capabilities

### New Capabilities
- `background-audio-player`: Background audio playback lifecycle, native OS media notification with live synchronized transcription snippets and transport controls (scrubber, ±10s, Play/Pause), notification-tap deep return to the Transcript Reader, audio focus/recording conflict handling, and persistent in-app mini-player bar across workspace routes.

### Modified Capabilities
- `transcript-reader`: Preserve active playback and position across navigation to/from `/reader`, add ±10s skip controls to the transport dock for parity with background controls, and propagate inline title renames to active background playback metadata.

## Impact

- **Dependencies (`pubspec.yaml`)**: Add `audio_service` and `audio_session` (compatible with existing `just_audio: ^0.10.6`).
- **Native Configuration**:
  - Android (`android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/transaudio/transaudio/MainActivity.kt`): Switch `MainActivity` to `AudioServiceActivity`, declare `AudioService` and `MediaButtonReceiver`, and add `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, and `POST_NOTIFICATIONS` permissions.
  - iOS (`ios/Runner/Info.plist`): Add `UIBackgroundModes` (`audio`).
- **Dart Services & State**:
  - Extend `AudioPlayerContract` and `AudioPlaybackState` in `lib/services/audio/audio_player_service.dart` (session-aware loading, `skipForward`/`skipBackward`, `stop`, metadata updates) and introduce `TransAudioHandler` (`BaseAudioHandler` with `SeekHandler`) + live transcript cue resolver.
  - Wire background playback state and notification-click navigation in `lib/main.dart`, `lib/services/service_providers.dart`, `lib/core/providers/app_providers.dart`, and `lib/app.dart` / `lib/core/router/app_router.dart`.
- **UI Screens**:
  - New `BackgroundMiniPlayerBar` widget (styled from Stitch `4b. Background Player Notification`) mounted in the app shell outside `/reader` and onboarding/error routes.
  - Update `lib/features/reader/transcript_reader_screen.dart` (preserve playback on Back, avoid reloading same active session, add ±10s controls) and `lib/features/voice_canvas/voice_canvas_screen.dart` (pause playback when live recording starts).
- **Tests**: Add unit and widget tests covering live cue resolution, `AudioHandler` metadata/transport sync, mini-player interaction and dismissal, reader resume without reset, and live-capture playback interruption.
