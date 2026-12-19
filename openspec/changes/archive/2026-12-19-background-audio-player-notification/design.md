# Design: Background Audio Player & Media Notification

## Context

See `proposal.md` for motivation and scope.

Currently in TransAudio:
- Audio playback is managed by `JustAudioPlayerService` implementing `AudioPlayerContract` (`lib/services/audio/audio_player_service.dart`), registered as a Riverpod `Provider` in `lib/services/service_providers.dart` and swapped with `FakeAudioPlayerService` in widget tests.
- `TranscriptReaderScreen` (`lib/features/reader/transcript_reader_screen.dart`) tracks `_loadedSessionId` in widget state, reloads audio from `00:00` whenever the screen mounts, and explicitly calls `await ref.read(audioPlayerProvider).pause()` when tapping Back (`reader_back_btn`).
- Native manifests (`android/app/src/main/AndroidManifest.xml`, `MainActivity.kt`, and `ios/Runner/Info.plist`) have no background audio service, media button receiver, foreground playback permissions, or iOS `UIBackgroundModes: audio`.
- No OS media notification or in-app mini-player exists.

Constraints:
- Preserve 100% deterministic widget testability (`FakeAudioPlayerService` must work without requiring platform channels or native `AudioService.init()`).
- Follow the Cobalt Minimalist design tokens (`TransAudioColors`, `TransAudioTypography`, `HairlineCard`) and Stitch screen `4b. Background Player Notification` visual language (without pitch-transpose controls).
- Support both local file paths (imported songs & saved live WAVs) and bundled Flutter assets (`assets/demo/...` in Demo Mode).

## Goals / Non-Goals

**Goals:**
- Seamless background audio playback on Android and iOS when the user switches apps, locks the screen, or navigates inside TransAudio.
- Native OS media notification (Android MediaStyle foreground service notification + iOS Lock Screen / Control Center Now Playing) showing song/recording title, live-updating transcription snippet synchronized to playback position, interactive scrub bar, and Rewind 10s / Play-Pause / Forward 10s controls.
- Tapping the OS media notification brings TransAudio to the foreground and routes directly to `/reader` for the active session.
- Persistent Cobalt Minimalist in-app mini-player bar across workspace routes outside `/reader` with synced live transcription cue, progress indicator, ±10s, Play/Pause, stop/dismiss, and tap-to-return.
- Clean audio focus handling (pause on headphone unplug, focus loss, or live microphone capture start) and session consistency (inline rename sync, delete-active-song stop, no reload on returning to `/reader`).

**Non-Goals:**
- Musical pitch transposition (`-6` to `+6` semitones) — explicitly excluded; only the playback transport bar is in scope.
- Playlist queuing / auto-advancing across multiple saved songs (single active session playback).
- Custom Android `RemoteViews` notification layout — standard Android `MediaStyle` / iOS `MPNowPlayingInfoCenter` is used so the OS provides a true interactive seek scrubber and native lock-screen/Bluetooth/headset integration.
- Background live microphone recording (only playback runs in the background).

## Decisions

### 1. Use `audio_service` + `audio_session` wrapping `just_audio` (instead of `just_audio_background`)
- **Decision**: Introduce `TransAudioHandler extends BaseAudioHandler with SeekHandler` backed by `just_audio.AudioPlayer` and `audio_session.AudioSession`, initialized once in `main.dart` via `AudioService.init(...)` and wrapped behind `AudioPlayerContract`.
- **Rationale**:
  - `just_audio_background` binds `MediaItem` metadata statically when loading a track and hides `BaseAudioHandler`, making it awkward to dynamically push live transcription snippet updates as playback crosses segment timestamps and to customize compact notification actions (`rewind`, `play/pause`, `fastForward`).
  - With a direct `BaseAudioHandler`, we control `mediaItem.add(...)` on every segment transition, wire `rewind`/`fastForward` (`±10s`) and `seek` cleanly, expose `AudioService.notificationClicked`, and configure `AudioSessionConfiguration.music()` to pause automatically on `becomingNoisyEventStream` and interruptions.
- **Alternatives considered**:
  - `just_audio_background`: Simpler setup, but does not cleanly support dynamic per-segment subtitle updates or custom handler lifecycle.
  - Custom Android `RemoteViews` notification: Matches Stitch `4b` pixels closer on Android, but cannot host an interactive draggable scrubber slider in `RemoteViews`, breaks Android 13+ MediaStyle UMO integration, and diverges completely from iOS.

### 2. Live Transcription Cue Resolver with Transition-Only Notification Updates
- **Decision**: Create a pure Dart helper `TranscriptCueResolver.resolve(TranscriptSession session, Duration position)` returning `(int segmentIndex, String text, String? formattedTimestamp)`.
  - For `TranscriptionMode.verbatim` (`hasTimestamps == true`): finds the last segment whose `startTime <= position` (defaulting to segment 0), normalizes whitespace, and produces a display snippet (truncated cleanly with `…` at ~120 chars for OS notification compatibility) plus `segment.formattedTimestamp`.
  - For `TranscriptionMode.smart` (`hasTimestamps == false`): returns index `0`, a clean excerpt from the first non-empty segment, and `null` timestamp.
  - Fallback when segments are empty: returns a friendly subtitle (`"Saved Song"` or `"Voice Recording"`).
- **Rate-limiting / Throttling**: `TransAudioHandler` caches `_lastNotifiedSegmentIndex` and `_lastNotifiedTitle`. On `positionStream` updates, it ONLY calls `mediaItem.add(...)` when the resolved `(sessionId, segmentIndex, title)` actually changes—never on every 200ms position tick. This prevents Android's `NotificationManager` rate limiter from dropping updates and avoids battery drain.
- **OS Notification Field Mapping**:
  - `MediaItem.title` ← `session.title` (song/recording name)
  - `MediaItem.artist` ← live transcription snippet (prefixed with `[MM:SS] ` in Verbatim mode, e.g. `[01:14] And the cobalt light spills across the floor…`, or plain excerpt in Smart Clean mode) so Android MediaStyle and iOS Lock Screen always display both the song name and the active transcription line prominently in the primary two text slots.
  - `MediaItem.album` ← `Saved Song · <Profile Name>` (or `Voice Recording · <Profile Name>`).
  - `MediaItem.duration` ← resolved audio duration.

### 3. Session-Aware `AudioPlayerContract` & `AudioPlaybackState`
- **Decision**: Extend `AudioPlaybackState` with session metadata and live cue fields:
  - `loadedSessionId: String?`
  - `sessionTitle: String?`
  - `sessionSubtitle: String?`
  - `sourceKind: TranscriptSourceKind?`
  - `activeSegmentIndex: int` (default `-1`)
  - `activeCueText: String?`
  - `activeCueTimestamp: String?`
- Extend `AudioPlayerContract` with:
  - `Future<Duration?> loadSession(TranscriptSession session, {String? ownerName})` (no-op returning current duration if `loadedSessionId == session.id && isLoaded`)
  - `Future<void> updateSessionMetadata(TranscriptSession session, {String? ownerName})`
  - `Future<void> skipForward([Duration delta = const Duration(seconds: 10)])`
  - `Future<void> skipBackward([Duration delta = const Duration(seconds: 10)])`
  - `Future<void> stop()` (stops playback, resets `isLoaded: false`, clears `loadedSessionId`, dismisses OS notification and hides mini-player)
  - Keep existing `loadFile` / `loadAsset` / `play` / `pause` / `seek` / `dispose` methods for backward compatibility.
- **Rationale**: Moving loaded-session identity from `TranscriptReaderScreen` widget state into `AudioPlaybackState` makes the playback service the single source of truth across `/reader`, the in-app mini-player, and the OS media notification. Returning to `/reader` for the same session instantly binds to the live stream at the exact current position.
- **Testability**: `FakeAudioPlayerService` implements the expanded `AudioPlayerContract` in pure Dart (including `TranscriptCueResolver` evaluation on `loadSession`, `seek`, `skipForward`, `skipBackward`, `simulatePosition`, `updateSessionMetadata`, and `stop`), keeping all widget tests fast and platform-independent.

### 4. Native Android & iOS Setup + Runtime Notification Permission
- **Android**:
  - `MainActivity.kt` extends `com.ryanheise.audioservice.AudioServiceActivity` so the Flutter engine binds to the `AudioService` foreground service lifecycle cleanly.
  - `AndroidManifest.xml` declares:
    - `<uses-permission android:name="android.permission.WAKE_LOCK" />`
    - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />`
    - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />`
    - `<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />`
    - `<service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:exported="true">` with `android.media.browse.MediaBrowserService` intent filter.
    - `<receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">` with `android.intent.action.MEDIA_BUTTON` intent filter.
  - Android 13+ notification permission: add `requestNotifications()` to `PermissionBridge` (`permission_handler`'s `Permission.notification.request()` on Android, returning `true` on iOS/other). Call it lazily once when playback is first started; ignore denial gracefully so playback never fails.
- **iOS**:
  - `ios/Runner/Info.plist` adds `<key>UIBackgroundModes</key><array><string>audio</string></array>`.

### 5. Persistent In-App Mini-Player Architecture (`BackgroundMiniPlayerBar`)
- **Decision**: Mount `BackgroundMiniPlayerBar` inside `MaterialApp.router`'s `builder` in `lib/app.dart` as a bottom dock below `Expanded(child: child)` (wrapped in `SafeArea(top: false)`), subscribing to `audioPlaybackStateProvider` (a `StreamProvider` over `audioPlayerProvider.stateStream` seeded with `currentState`) and the router's current location.
- **Visibility Rule**: Render the mini-player when:
  1. `playback.isLoaded == true` and `playback.loadedSessionId != null` and `activeSessionProvider != null`, AND
  2. Current route is a workspace route other than `/reader` (specifically hidden on `/reader`, `/splash`, `/onboarding/*`, `/transcribing`, `/error/*`).
- **Layout (aligned with Stitch `4b. Background Player Notification`)**:
  - White (`#FFFFFF`) card with `1px` `#DFE1F4` hairline border and subtle top elevation.
  - Top row: Cobalt `graphic_eq` badge / animated 4-bar mini equalizer (animating while `isPlaying`), song title (`maxLines: 1`, ellipsis), and Dismiss/Stop (`close`) icon button.
  - Live transcription pill (`#F2F3FF` surface with `#DFE1F4` border): live transcription snippet (`maxLines: 2`, ellipsis) + right-aligned tabular `IBM Plex Mono` `MM:SS` cue timestamp (when Verbatim).
  - Compact linear progress indicator (`playback.progress`) + transport row: `MM:SS` current/total readouts alongside Rewind 10s, Cobalt Play/Pause circle, and Forward 10s buttons.
  - Tapping the card header or transcript pill navigates directly to `AppRoutes.reader` (`router.go(AppRoutes.reader)`).
- **Rationale**: Using `MaterialApp.router`'s `builder` with a `Column` layout ensures the mini-player never floats over or obscures primary bottom CTAs (such as "New Recording or Import" on `/saved` or the Capture button on `/canvas`), and avoids restructuring all existing `GoRouter` routes into a `ShellRoute`.

### 6. Notification Tap Navigation & Interruption Coordination
- **Notification Tap**: In `main.dart` / `TransAudioApp`, subscribe to `AudioService.notificationClicked` (guarded so tests without native `AudioService` don't touch platform channels). When `true` is emitted and `appConfigProvider.hasWorkspaceAccess && activeSessionProvider != null`, navigate via `appRouterProvider.go(AppRoutes.reader)`.
- **Live Capture Interruption**: In `VoiceCanvasScreen._startLiveCapture()` and `_startDemoLiveCapture()`, call `await ref.read(audioPlayerProvider).pause()` before starting the microphone or demo capture so playback never leaks into the mic stream.
- **Deleted Saved Item**: In `SavedTranscriptionsScreen._deleteSession()`, if `audioPlayerProvider.currentState.loadedSessionId == session.id`, call `await ref.read(audioPlayerProvider).stop()` and `ref.read(activeSessionProvider.notifier).clear()`.
- **Inline Title Rename**: In `ActiveSessionNotifier.renameTitle()`, after updating state and `SavedTranscriptsNotifier`, call `ref.read(audioPlayerProvider).updateSessionMetadata(renamed, ownerName: ref.read(appConfigProvider).profile?.fullName)` so both the OS notification and mini-player update instantaneously.

## Risks / Trade-offs

- **[Android OS notification text truncation]** Android's MediaStyle notification displays `artist` on 1–2 lines depending on OEM and lock-screen density; long transcript paragraphs will ellipsize. → **Mitigation**: Truncate and normalize cues cleanly in `TranscriptCueResolver` (prefixing `[MM:SS] ` in Verbatim mode) so the active phrase is always legible, and provide the full multi-line snippet inside the in-app mini-player and Transcript Reader.
- **[Android 13+ notification rate-limiting / battery overhead]** Updating `MediaItem` on every `positionStream` tick (~200ms) can trigger Android notification throttling or UI flicker. → **Mitigation**: Only emit `mediaItem.add(...)` when `(sessionId, segmentIndex, title)` changes; let `PlaybackState` carry continuous position/buffered updates natively via Android's `PlaybackStateCompat` speed interpolation.
- **[`AudioService.init()` in Flutter widget tests]** Calling `AudioService.init()` inside a widget test throws `MissingPluginException`. → **Mitigation**: Initialize `TransAudioHandler` only in `main.dart` and inject it via Riverpod `audioPlayerProvider` override (with a lazy fallback to plain `JustAudioPlayerService` or `FakeAudioPlayerService` in tests), and guard `AudioService.notificationClicked` behind a `notificationClickStreamProvider` that defaults to `const Stream.empty()` in tests.
- **[Bundled demo asset playback in `just_audio` via `audio_service`]** `just_audio` supports `AudioSource.asset(...)` inside `BaseAudioHandler`, which works smoothly in Demo Mode; verify asset loading and duration metadata emission when `session.isAssetAudio == true`.
- **[Existing `TranscriptReaderScreen` widget tests]** Updating the transport dock to add `-10s` / `+10s` buttons and removing `player.pause()` on Back must preserve all existing `Key(...)` selectors (`reader_play_pause_btn`, `reader_progress_slider`, `reader_active_time`, `reader_total_time`, `reader_back_btn`, etc.). → **Mitigation**: Preserve all existing widget keys and extend test suites with dedicated background-continuity and mini-player tests.

## Migration Plan

- Purely additive feature; no stored user data schema changes are required (`SavedTranscriptsStore` JSON format remains unchanged).
- After adding `audio_service` and `audio_session` to `pubspec.yaml` and updating Android/iOS native configs, run a full native rebuild (`flutter clean && flutter pub get`) on Android/iOS targets so `AudioServiceActivity` and manifest service entries are compiled cleanly.
- Rollback: revert `pubspec.yaml`, native manifest/plist changes, and `TransAudioHandler` wiring; `JustAudioPlayerService` remains self-contained.
