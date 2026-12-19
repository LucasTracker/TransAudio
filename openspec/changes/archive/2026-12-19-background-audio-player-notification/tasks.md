# Tasks

## 1. Dependencies & Native Background Audio Configuration

- [x] 1.1 Add `audio_service` and `audio_session` to `pubspec.yaml`, run `flutter pub get`, and verify dependency resolution succeeds without version conflicts against `just_audio: ^0.10.6`.
- [x] 1.2 Configure Android background playback in `android/app/src/main/AndroidManifest.xml` (`WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `AudioService` with `android:foregroundServiceType="mediaPlayback"`, and `MediaButtonReceiver`) and update `android/app/src/main/kotlin/com/transaudio/transaudio/MainActivity.kt` to extend `AudioServiceActivity`; verify with a manifest inspection and Android Kotlin compilation check.
- [x] 1.3 Configure iOS background audio mode in `ios/Runner/Info.plist` (`UIBackgroundModes` containing `audio`) and verify the plist remains valid XML.

## 2. Live Cue Resolver & Session-Aware Audio Player Contract

- [x] 2.1 Create `lib/services/audio/transcript_cue_resolver.dart` to resolve the active transcription snippet and `MM:SS` timestamp for Verbatim and Smart Clean sessions (including whitespace normalization, notification-safe truncation, and empty-segment fallbacks), and verify with unit tests in `test/services/transcript_cue_resolver_test.dart`.
- [x] 2.2 Extend `AudioPlaybackState` and `AudioPlayerContract` in `lib/services/audio/audio_player_service.dart` with session identity and live cue fields (`loadedSessionId`, `sessionTitle`, `sessionSubtitle`, `sourceKind`, `activeSegmentIndex`, `activeCueText`, `activeCueTimestamp`) plus `loadSession`, `updateSessionMetadata`, `skipForward`, `skipBackward`, and `stop` methods; update `JustAudioPlayerService` and `FakeAudioPlayerService` and verify unit tests pass for session reuse, clamping ±10s seeks, metadata updates, and stop resets.
- [x] 2.3 Add `requestNotifications()` to `PermissionBridge` / `DevicePermissionBridge` in `lib/features/onboarding/onboarding_permissions_screen.dart` (requesting `Permission.notification` on Android and returning `true` elsewhere) and verify existing onboarding tests still pass with the updated bridge interface.

## 3. Native OS Media Notification Handler & App Wiring

- [x] 3.1 Implement `TransAudioHandler` (`BaseAudioHandler` with `SeekHandler`) in `lib/services/audio/transaudio_background_handler.dart` wrapping `just_audio.AudioPlayer` and `audio_session` (`AudioSessionConfiguration.music()`), emitting Rewind 10s / Play-Pause / Forward 10s / Seek / Stop controls, pushing transition-only `MediaItem` updates (song title + live transcription snippet) when `(sessionId, segmentIndex, title)` changes, and pausing automatically on becoming-noisy and audio-focus interruption events; verify with unit tests using a mocked/faked player stream.
- [x] 3.2 Implement `BackgroundAudioPlayerService` adapting `TransAudioHandler` to `AudioPlayerContract`, initialize `AudioService.init` in `lib/main.dart`, and wire `audioPlayerProvider`, `audioPlaybackStateProvider`, and `notificationClickStreamProvider` in `lib/services/service_providers.dart` (with test-safe defaults so widget tests never touch platform channels); verify `flutter test` passes across all existing test suites.
- [x] 3.3 Subscribe to `notificationClickStreamProvider` in `lib/app.dart` so tapping the OS media notification brings TransAudio to `AppRoutes.reader` when a session is active and workspace access is granted; verify with a widget test emitting a notification click event.

## 4. Transcript Reader Continuity, Controls & Interruption Sync

- [x] 4.1 Update `lib/features/reader/transcript_reader_screen.dart` to load audio via `loadSession(...)` (skipping reload when the same session is already loaded), preserve playback on Back (`reader_back_btn` no longer pauses audio), request Android notification permission gracefully on first Play, and add Rewind 10s (`reader_rewind_btn`) and Forward 10s (`reader_forward_btn`) controls to the floating transport dock while keeping all existing widget keys intact; update and add widget tests in `test/features/transcript_reader_test.dart` covering ±10s seeks, Back navigation preserving playback, and re-entering `/reader` at the preserved position.
- [x] 4.2 Propagate inline title renames in `ActiveSessionNotifier.renameTitle` (`lib/core/providers/app_providers.dart`) to `audioPlayerProvider.updateSessionMetadata(...)`, pause active playback before starting live/demo microphone capture in `lib/features/voice_canvas/voice_canvas_screen.dart`, and stop playback + clear active session when deleting the currently playing item in `lib/features/saved/saved_transcriptions_screen.dart`; verify each interaction with targeted widget tests.

## 5. Persistent In-App Mini-Player Bar (Stitch 4b)

- [x] 5.1 Build `BackgroundMiniPlayerBar` in `lib/features/player/background_mini_player_bar.dart` styled after Stitch `4b. Background Player Notification` (Cobalt Minimalist hairline card, animated equalizer bars, song title, `#F2F3FF` live transcription snippet with `MM:SS` cue, linear progress indicator, Rewind 10s / Play-Pause / Forward 10s buttons, Stop/Close dismissal button, and tap-to-return to `/reader`).
- [x] 5.2 Mount `BackgroundMiniPlayerBar` in `lib/app.dart` (`MaterialApp.router` `builder`) with route-aware visibility (visible on workspace routes like `/canvas`, `/saved`, `/preferences`, hidden on `/reader`, `/splash`, `/onboarding/*`, `/transcribing`, and `/error/*`), and add comprehensive widget tests in `test/features/background_player_test.dart` verifying visibility rules, live cue updates, transport buttons, tap-to-return, and stop dismissal.

## 6. Integration Verification & Documentation

- [x] 6.1 Run `flutter analyze` and `flutter test` across the full test suite and verify zero analyzer errors and 100% passing tests.
- [x] 6.2 Run an Android debug APK build (`flutter build apk --debug`) to verify native Kotlin (`AudioServiceActivity`) and `AndroidManifest.xml` merge cleanly with zero build errors.
- [x] 6.3 Update `README.md` features section to document background audio playback, live-transcription OS media notifications, and the persistent in-app mini-player bar (aligned with Stitch `4b. Background Player Notification`).
