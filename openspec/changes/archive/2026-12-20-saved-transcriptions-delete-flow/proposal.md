# Proposal

## Why

The Saved Transcriptions screen (`3d. Saved Transcriptions`) currently relies solely on an unconfirmed swipe-to-delete gesture and displays a plain text placeholder when the library is empty. Updating the feature to match the newly added Google Stitch designs (`3d`, `3e`, `3e-b`, and `3f`) makes item deletion clearly discoverable via a visible trash icon on every card, prevents accidental removal through an explicit confirmation modal, provides clear animated removal feedback, and gives users a purposeful empty-library state with direct audio import entry.

## What Changes

- **Update `3d. Saved Transcriptions`**:
  - Add a visible trash icon button (`delete_outline`) alongside the forward arrow on each saved transcription card so users can delete individual items directly.
  - Align card surface styling (`surfaceContainerLow` cards with circular icon badges) and search bar styling with the updated Stitch `3d` design.
  - Route both the per-card trash icon tap and the existing swipe-to-delete gesture (`Dismissible`) through the new `3e. Remove Saved Transcription` confirmation modal instead of deleting immediately with an Undo snackbar.
- **Add `3e. Remove Saved Transcription` confirmation modal**:
  - Present a dimmed modal dialog over `3d` displaying a delete badge, close (`×`) button, editorial headline (*Remove saved transcription?*), explanatory copy, a preview card of the target item (icon, title, category/duration/date metadata), a primary `Remove from Saved` Cobalt CTA, and a secondary `Cancel` button.
- **Add `3e-b. Removing Transcription` animated feedback screen**:
  - After confirming removal, execute the deletion (stopping active background audio playback if the deleted session is loaded, removing it from local storage, and cleaning up its app-managed local audio copy if applicable) and display the `3e-b` animated removal confirmation screen (`LIBRARY UPDATED · 1 ITEM CLEARED`, animated checkmark ring and progress bar, cleared item title card).
  - Omit the Stitch prototype `Replay` button and auto-return to Saved Transcriptions (`3d` or `3f` when empty) after the removal animation completes (~1.5s), while allowing immediate return via the top-left Back button.
- **Add `3f. Saved Transcriptions (Empty)` state**:
  - When zero transcriptions are saved in the library, render the Stitch `3f` empty state on `/saved`: disabled search input, `All (0)` / `Songs` / `Voice` pills, an editorial empty-state card (`0 SAVED ITEMS`, *Your library is empty*, description, and a direct `Import an audio file` action), and the bottom `New Recording or Import` CTA.
  - Preserve the separate `"No saved transcriptions match your search."` feedback when the library is non-empty but search/filter criteria match zero items.

## Capabilities

### New Capabilities
- *(none — all new deletion confirmation, removal feedback, and empty-library behaviors extend the existing `saved-transcriptions` capability)*

### Modified Capabilities
- `saved-transcriptions`: Add per-card trash icon trigger, confirmed deletion modal (`3e`), animated removal feedback screen with auto-return (`3e-b`), swipe-to-delete confirmation alignment, and dedicated empty-library state (`3f`) with direct audio import shortcut.

## Impact

- **UI & Routing**:
  - [saved_transcriptions_screen.dart](file:///home/darknet/Documentos/TransAudio/lib/features/saved/saved_transcriptions_screen.dart): Card action cluster, confirmation modal integration, swipe `confirmDismiss`, and `3f` empty-library view + direct import trigger.
  - New files under `lib/features/saved/` for the `3e` confirmation modal dialog and `3e-b` animated removal confirmation screen.
  - [app_routes.dart](file:///home/darknet/Documentos/TransAudio/lib/core/router/app_routes.dart), [app_router.dart](file:///home/darknet/Documentos/TransAudio/lib/core/router/app_router.dart), and [app.dart](file:///home/darknet/Documentos/TransAudio/lib/app.dart): Register the `3e-b` route (`/saved/removing`) in `AppRoutes`, `TransAudioScreenRegistry`, and `buildProductionScreenRegistry()`.
  - [background_mini_player_bar.dart](file:///home/darknet/Documentos/TransAudio/lib/features/player/background_mini_player_bar.dart): Hide the persistent mini-player bar while the `3e-b` removal transition screen is displayed.
- **State & Storage**:
  - [app_providers.dart](file:///home/darknet/Documentos/TransAudio/lib/core/providers/app_providers.dart): Track the recently removed session metadata for `3e-b` and support safe local audio file cleanup on deletion.
  - Shared audio import helper (extracted or reused from [voice_canvas_screen.dart](file:///home/darknet/Documentos/TransAudio/lib/features/voice_canvas/voice_canvas_screen.dart)) so `3f`'s `Import an audio file` action follows the exact same Demo Mode / file picker / validation / staging flow.
- **Tests**:
  - Expand [saved_transcriptions_test.dart](file:///home/darknet/Documentos/TransAudio/test/features/saved_transcriptions_test.dart), [router_test.dart](file:///home/darknet/Documentos/TransAudio/test/core/router_test.dart), and [background_player_test.dart](file:///home/darknet/Documentos/TransAudio/test/features/background_player_test.dart) to cover the trash icon, `3e` modal cancel/confirm, swipe confirmation, `3e-b` animation & auto-return/early-back, `3f` empty state & direct import, and stopping active playback on confirmed deletion.
