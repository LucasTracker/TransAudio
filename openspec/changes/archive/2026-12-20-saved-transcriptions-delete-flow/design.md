# Design

## Context

See [proposal.md](file:///home/darknet/Documentos/TransAudio/openspec/changes/saved-transcriptions-delete-flow/proposal.md) for motivation and [spec.md](file:///home/darknet/Documentos/TransAudio/openspec/changes/saved-transcriptions-delete-flow/specs/saved-transcriptions/spec.md) for normative behavior.

Currently:
- [saved_transcriptions_screen.dart](file:///home/darknet/Documentos/TransAudio/lib/features/saved/saved_transcriptions_screen.dart) renders `3d. Saved Transcriptions` on `/saved` using `Dismissible` for immediate deletion with an Undo `SnackBar`, has no visible delete button on cards, and shows a single centered icon + text when either the library or search result set is empty.
- [app_providers.dart](file:///home/darknet/Documentos/TransAudio/lib/core/providers/app_providers.dart) manages `savedTranscriptsProvider` backed by `SavedTranscriptsStore` (`SharedPreferences` JSON). `deleteById(id)` removes metadata only; audio files copied into `<appDocs>/recordings/` during transcription remain on disk.
- [voice_canvas_screen.dart](file:///home/darknet/Documentos/TransAudio/lib/features/voice_canvas/voice_canvas_screen.dart) owns the `_importAudioFile()` workflow (Demo Mode staging vs `filePickerBridgeProvider` + `fileValidatorProvider` -> `/staging` or `/error/e3`).
- [background_mini_player_bar.dart](file:///home/darknet/Documentos/TransAudio/lib/features/player/background_mini_player_bar.dart) renders across workspace routes except those excluded in `shouldShowMiniPlayerForRoute`.

## Goals / Non-Goals

**Goals:**
- Unify both card trash-icon taps and swipe-to-delete gestures through a single confirmation modal (`3e. Remove Saved Transcription`) and animated feedback screen (`3e-b. Removing Transcription`).
- Preserve filter/search state on `3d` when a user cancels removal in `3e`.
- Ensure deterministic, testable animations and auto-return timing on `3e-b` while supporting immediate exit via the Back button.
- Reuse the exact same audio import/validation pipeline for `3f`'s `Import an audio file` action without duplicating logic from `VoiceCanvasScreen`.
- Clean up active playback state and app-managed local audio files safely when an entry is deleted.

**Non-Goals:**
- Multi-select / bulk deletion of saved transcriptions.
- Soft-delete trash bin or post-removal Undo/Restore controls (explicitly omitted per user direction; `3e-b` omits the Stitch prototype `Replay` button and auto-returns to `/saved`).
- Modifying the `SavedTranscriptsStore` JSON schema.

## Decisions

### 1. Present `3e. Remove Saved Transcription` as an overlay dialog rather than a GoRouter route
- **Decision**: Implement `showRemoveSavedTranscriptionDialog(BuildContext context, TranscriptSession session)` in a new file `lib/features/saved/remove_saved_transcription_dialog.dart` using `showGeneralDialog` with a dimmed/lightly blurred scrim (`TransAudioColors.onSurface.withValues(alpha: 0.35)` + `BackdropFilter(sigmaX: 2, sigmaY: 2)`), `barrierDismissible: true`, returning `Future<bool?>`.
- **Rationale**: Matches Stitch `3e` visually (the dimmed `3d` list remains visible underneath), preserves `SavedTranscriptionsScreen` local state (search text, active filter pill, scroll offset) on cancel, and integrates cleanly with `Dismissible.confirmDismiss`.
- **Alternative considered**: Adding a dedicated `/saved/confirm-remove` GoRouter route. Rejected because replacing `/saved` would hide the underlying list and discard transient search/filter state when canceled.

### 2. Route swipe-to-delete through `Dismissible.confirmDismiss` returning `false`
- **Decision**: Keep `Dismissible` (`DismissDirection.endToStart`) on each card in `SavedTranscriptionsScreen`, replacing `onDismissed` with `confirmDismiss` that invokes the same `_requestDeleteSession(item)` flow and always returns `false`.
- **Rationale**: When the user cancels in `3e`, returning `false` snaps the card cleanly back into place. When the user confirms in `3e`, deletion executes asynchronously and navigates immediately to `/saved/removing`; returning `false` prevents Flutter's `Dismissible` assertion (`A dismissed Dismissible widget is still part of the tree`) during the async handoff.
- **Alternative considered**: Returning `true` from `confirmDismiss` and deleting inside `onDismissed`. Rejected because navigating to `/saved/removing` before or during the dismiss animation races with widget disposal.

### 3. Dedicated GoRouter route `/saved/removing` + Riverpod handoff for `3e-b. Removing Transcription`
- **Decision**:
  - Add `AppRoutes.removingSaved = '/saved/removing'` to [app_routes.dart](file:///home/darknet/Documentos/TransAudio/lib/core/router/app_routes.dart) (included in `_workspaceRoutes`), add `removingSaved` builder to `TransAudioScreenRegistry` in [app_router.dart](file:///home/darknet/Documentos/TransAudio/lib/core/router/app_router.dart), and wire `RemovingTranscriptionScreen` in [app.dart](file:///home/darknet/Documentos/TransAudio/lib/app.dart).
  - Exclude `AppRoutes.removingSaved` in `shouldShowMiniPlayerForRoute` inside [background_mini_player_bar.dart](file:///home/darknet/Documentos/TransAudio/lib/features/player/background_mini_player_bar.dart), matching `/transcribing`.
  - Store the removed session in a small `lastRemovedSessionProvider` (`NotifierProvider<LastRemovedSessionNotifier, TranscriptSession?>`) in [app_providers.dart](file:///home/darknet/Documentos/TransAudio/lib/core/providers/app_providers.dart) right before calling `context.go(AppRoutes.removingSaved)`.
- **Rationale**: Keeps `3e-b` independently routable and testable like `/transcribing`, avoids passing non-serializable objects through `GoRouter` query parameters, and ensures the mini-player does not clutter the centered removal animation.
- **Animation & Auto-Return**:
  - `RemovingTranscriptionScreen` (`lib/features/saved/removing_transcription_screen.dart`) accepts `Duration autoReturnDelay = const Duration(milliseconds: 1500)` for deterministic widget testing.
  - Uses two `AnimationController`s: a repeating pulse controller (~1600ms) for the outer expanding ring, and a forward completion controller (~900ms) driving a `CustomPainter` for the Cobalt circle stroke draw + checkmark draw and an animated progress bar (scaling `0.15 -> 1.0`) in the cleared item status card.
  - Schedules a `Timer(widget.autoReturnDelay, _returnToSaved)` in `initState`. Tapping the top-left Back button cancels the timer and immediately calls `context.go(AppRoutes.saved)` (guarded by a `_navigated` boolean and `mounted` check).
  - Omits the Stitch prototype `Replay` button and uses accurate body copy (`"Cleared from your saved library. You can re-import the audio or record again anytime."`).
  - Fallback: if `lastRemovedSessionProvider` is `null` (e.g. deep link), renders `"Saved transcription"` as the card title and still auto-returns cleanly to `/saved`.

### 4. Card Action Layout & Visual Alignment on `3d`
- **Decision**:
  - Update saved item cards to match Stitch `3d`: `HairlineCard` with `backgroundColor: TransAudioColors.surfaceContainerLow`, circular white icon badge (`TransAudioColors.background`), and separate hit areas:
    - Main row (`Expanded` `InkWell` with `Key('saved_item_${item.id}')` covering icon badge, title/meta) + trailing forward arrow icon (`Icons.arrow_forward`) both open the Transcript Reader.
    - Dedicated trash icon button (`Key('saved_delete_btn_${item.id}')`, `Icons.delete_outline`, `36x36` or `32x32` circular touch target with tooltip `'Remove ${item.title}'`) placed immediately before the forward arrow to trigger `_requestDeleteSession(item)` without firing the card's `onTap`.
  - Match the clean bottom-bordered editorial search input styling from Stitch `3d`/`3f` while keeping `Key('saved_search_field')` and the clear (`×`) button when non-empty.

### 5. Empty Library State (`3f`) & Shared Audio Import Helper
- **Decision**:
  - Render `3f. Saved Transcriptions (Empty)` directly inside `SavedTranscriptionsScreen` when `allSaved.isEmpty` rather than creating a separate `/saved/empty` route.
  - When `allSaved.isEmpty`, set `enabled: false` on the search `TextField`, display `All (0)`, `Songs`, `Voice` pills, and render the `3f` editorial empty-state card (`library_music_outlined` circular badge, `0 SAVED ITEMS`, *Your library is empty*, body copy, and `Import an audio file` Cobalt action link with `Key('saved_empty_import_btn')`). Keep the bottom `New Recording or Import` CTA.
  - When `allSaved.isNotEmpty && filtered.isEmpty`, keep the search field enabled and render `"No saved transcriptions match your search."` (`Key('saved_empty_text')`).
  - Extract the file-import flow from `VoiceCanvasScreen._importAudioFile` into a shared function `importAudioFileToStaging(BuildContext context, WidgetRef ref)` in `lib/features/voice_canvas/audio_import_helper.dart` so both `VoiceCanvasScreen` and `SavedTranscriptionsScreen` (`3f`) share a single source of truth for Demo Mode staging, file picking, validation, and `/staging` vs `/error/e3` navigation.

### 6. Safe Local Audio File Cleanup on Deletion
- **Decision**: When `SavedTranscriptsNotifier.deleteById(id)` removes a session, perform best-effort deletion of the underlying local audio file only when:
  1. `!removed.isAssetAudio`
  2. `removed.audioFilePath != null && removed.audioFilePath!.isNotEmpty`
  3. The file path resides inside an app-managed `/recordings/` directory (avoiding deleting arbitrary external/user paths in tests or legacy references)
  4. No remaining saved session still references the same `audioFilePath`
  5. File I/O is wrapped in `try/catch` so missing files never fail deletion.
- **Rationale**: Prevents orphaned audio copies from accumulating in `<appDocs>/recordings/` while guaranteeing safety for bundled assets, shared paths, and widget tests with mock file paths like `/recordings/my_sacrifice.mp3`.

## Risks / Trade-offs

- **[Risk] Existing widget tests expect `Swipe-to-delete` or `saved_empty_text` behavior** → Mitigation: Audit [saved_transcriptions_test.dart](file:///home/darknet/Documentos/TransAudio/test/features/saved_transcriptions_test.dart) and [background_player_test.dart](file:///home/darknet/Documentos/TransAudio/test/features/background_player_test.dart) during implementation; preserve `Key('saved_item_<id>')`, `Key('saved_search_field')`, `Key('saved_empty_text')` (for no-match search), and update any playback-deletion test to confirm via `3e` if it previously triggered direct deletion.
- **[Risk] Auto-return `Timer` left pending after widget test finishes** → Mitigation: Cancel `_autoReturnTimer` in `RemovingTranscriptionScreen.dispose()` and expose `autoReturnDelay` for deterministic test control.
- **[Risk] Tapping trash icon accidentally bubbling to card reopen tap** → Mitigation: Place the trash icon button as a sibling outside the main item's `InkWell` inside the card `Row`, rather than nesting interactive widgets inside one `InkWell`.
- **[Risk] Search text remaining stale after deleting the last saved item** → Mitigation: When `allSaved.isEmpty`, ignore query filtering (rendering `3f` directly) and clear `_searchController` when confirming deletion if the library becomes empty.
