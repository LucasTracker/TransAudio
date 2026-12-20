import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/saved/remove_saved_transcription_dialog.dart';
import 'package:transaudio/features/voice_canvas/audio_import_helper.dart';
import 'package:transaudio/services/service_providers.dart';

enum _SavedFilter { all, song, voice }

/// 3d. Saved Transcriptions & 3f. Saved Transcriptions (Empty) (`/saved`).
class SavedTranscriptionsScreen extends ConsumerStatefulWidget {
  const SavedTranscriptionsScreen({super.key});

  @override
  ConsumerState<SavedTranscriptionsScreen> createState() =>
      _SavedTranscriptionsScreenState();
}

class _SavedTranscriptionsScreenState
    extends ConsumerState<SavedTranscriptionsScreen> {
  final _searchController = TextEditingController();
  _SavedFilter _filter = _SavedFilter.all;
  bool _isConfirmingDelete = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TranscriptSession> _applyFilters(List<TranscriptSession> all) {
    final query = _searchController.text.trim().toLowerCase();
    return all.where((item) {
      final matchesKind = switch (_filter) {
        _SavedFilter.all => true,
        _SavedFilter.song => item.sourceKind == TranscriptSourceKind.song,
        _SavedFilter.voice => item.sourceKind == TranscriptSourceKind.voice,
      };
      if (!matchesKind) return false;
      if (query.isEmpty) return true;
      final inTitle = item.title.toLowerCase().contains(query);
      final inBody = item.segments.any(
        (seg) => seg.text.toLowerCase().contains(query),
      );
      return inTitle || inBody;
    }).toList();
  }

  void _openSession(TranscriptSession session) {
    ref.read(activeSessionProvider.notifier).setSession(session);
    context.go(AppRoutes.reader);
  }

  Future<void> _requestDeleteSession(TranscriptSession session) async {
    if (_isConfirmingDelete) return;
    _isConfirmingDelete = true;
    bool? confirmed;
    try {
      confirmed = await showRemoveSavedTranscriptionDialog(context, session);
    } finally {
      _isConfirmingDelete = false;
    }

    if (confirmed != true || !mounted) return;

    final player = ref.read(audioPlayerProvider);
    if (player.currentState.loadedSessionId == session.id) {
      await player.stop();
    }
    if (ref.read(activeSessionProvider)?.id == session.id) {
      ref.read(activeSessionProvider.notifier).clear();
    }

    ref.read(lastRemovedSessionProvider.notifier).setRemoved(session);
    await ref.read(savedTranscriptsProvider.notifier).deleteById(session.id);

    if (ref.read(savedTranscriptsProvider).isEmpty) {
      _searchController.clear();
      _filter = _SavedFilter.all;
    }

    if (!mounted) return;
    context.go(AppRoutes.removingSaved);
  }

  @override
  Widget build(BuildContext context) {
    final allSaved = ref.watch(savedTranscriptsProvider);
    final isLibraryEmpty = allSaved.isEmpty;
    final filtered = isLibraryEmpty
        ? const <TranscriptSession>[]
        : _applyFilters(allSaved);
    final hasQuery = !isLibraryEmpty && _searchController.text.trim().isNotEmpty;

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Editorial Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                key: const Key('saved_back_btn'),
                icon: Icons.arrow_back,
                tooltip: 'Back to voice canvas',
                onPressed: () => context.go(AppRoutes.canvas),
              ),
              EditorialCircleIconButton(
                key: const Key('saved_settings_btn'),
                icon: Icons.settings_outlined,
                tooltip: 'Open settings',
                onPressed: () => context.push(AppRoutes.preferences),
              ),
            ],
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Saved ',
            accent: 'transcriptions',
            suffix: '.',
          ),
          const SizedBox(height: TransAudioSpacing.xs),
          Text(
            'Reopen any saved song or recording without importing or recording again.',
            style: TransAudioTypography.bodyMd(),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          // Editorial Bottom-Border Search Input (disabled in 3f Empty state)
          TextField(
            key: const Key('saved_search_field'),
            controller: _searchController,
            enabled: !isLibraryEmpty,
            onChanged: (_) => setState(() {}),
            style: TransAudioTypography.bodyMd(
              color: isLibraryEmpty
                  ? TransAudioColors.outline
                  : TransAudioColors.onSurface,
            ),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.only(bottom: 10, top: 4),
              hintText: 'Search saved songs & recordings...',
              hintStyle: TransAudioTypography.bodyMd(
                color: TransAudioColors.outline,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 24,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: Icon(
                  Icons.search,
                  size: 18,
                  color: isLibraryEmpty
                      ? TransAudioColors.outline
                      : TransAudioColors.onSurfaceVariant,
                ),
              ),
              suffixIcon: hasQuery
                  ? IconButton(
                      tooltip: 'Clear search',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close, size: 18),
                    )
                  : null,
              border: const UnderlineInputBorder(
                borderSide: BorderSide(color: TransAudioColors.onSurface),
              ),
              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: TransAudioColors.onSurface),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(
                  color: TransAudioColors.primary,
                  width: 1.5,
                ),
              ),
              disabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: TransAudioColors.outlineVariant),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Category Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  key: const Key('saved_filter_all'),
                  label: 'All (${allSaved.length})',
                  selected: isLibraryEmpty || _filter == _SavedFilter.all,
                  onTap: isLibraryEmpty
                      ? null
                      : () => setState(() => _filter = _SavedFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  key: const Key('saved_filter_song'),
                  label: 'Songs',
                  selected: !isLibraryEmpty && _filter == _SavedFilter.song,
                  onTap: isLibraryEmpty
                      ? null
                      : () => setState(() => _filter = _SavedFilter.song),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  key: const Key('saved_filter_voice'),
                  label: 'Voice',
                  selected: !isLibraryEmpty && _filter == _SavedFilter.voice,
                  onTap: isLibraryEmpty
                      ? null
                      : () => setState(() => _filter = _SavedFilter.voice),
                ),
              ],
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          // Library Body: 3f Empty Library | No Search Match | 3d Saved List
          Expanded(
            child: isLibraryEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 6, bottom: 12),
                    child: _EmptyLibraryCard(
                      onImportTap: () => importAudioFileToStaging(context, ref),
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'No saved transcriptions match your search.',
                        key: const Key('saved_empty_text'),
                        textAlign: TextAlign.center,
                        style: TransAudioTypography.bodyMd(),
                      ),
                    ),
                  )
                : ListView.separated(
                    key: const Key('saved_list'),
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _SavedTranscriptionCard(
                        session: item,
                        onOpen: () => _openSession(item),
                        onRequestDelete: () => _requestDeleteSession(item),
                      );
                    },
                  ),
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          // Bottom Action
          CobaltPrimaryButton(
            key: const Key('saved_new_recording_btn'),
            label: 'New Recording or Import',
            leadingIcon: Icons.add,
            onPressed: () => context.go(AppRoutes.canvas),
          ),
        ],
      ),
    );
  }
}

class _SavedTranscriptionCard extends StatelessWidget {
  const _SavedTranscriptionCard({
    required this.session,
    required this.onOpen,
    required this.onRequestDelete,
  });

  final TranscriptSession session;
  final VoidCallback onOpen;
  final Future<void> Function() onRequestDelete;

  @override
  Widget build(BuildContext context) {
    final isSong = session.sourceKind == TranscriptSourceKind.song;
    final meta =
        '${session.sourceKind.badgeLabel} · ${session.duration.toMmSs()} · ${formatSavedDateUpper(session.createdAt)}';

    return Dismissible(
      key: ValueKey('dismiss_${session.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await onRequestDelete();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: TransAudioColors.errorContainer,
          borderRadius: BorderRadius.circular(TransAudioRadius.lg),
        ),
        child: const Icon(
          Icons.delete_outline,
          color: TransAudioColors.onErrorContainer,
        ),
      ),
      child: HairlineCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        backgroundColor: TransAudioColors.surfaceContainerLow,
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                key: Key('saved_item_${session.id}'),
                onTap: onOpen,
                borderRadius: BorderRadius.circular(TransAudioRadius.md),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: TransAudioColors.background,
                        border: Border.all(
                          color: TransAudioColors.outlineVariant,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        isSong
                            ? Icons.music_note_outlined
                            : Icons.mic_none_outlined,
                        color: TransAudioColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TransAudioTypography.title(fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TransAudioTypography.mono(
                              fontSize: 11,
                              color: TransAudioColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  label: 'Remove ${session.title}',
                  child: Tooltip(
                    message: 'Remove ${session.title}',
                    child: InkWell(
                      key: Key('saved_delete_btn_${session.id}'),
                      onTap: onRequestDelete,
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 34,
                        height: 34,
                        child: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: TransAudioColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  label: 'Open ${session.title}',
                  child: InkWell(
                    key: Key('saved_open_arrow_${session.id}'),
                    onTap: onOpen,
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: TransAudioColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 3f. Saved Transcriptions (Empty) editorial card.
class _EmptyLibraryCard extends StatelessWidget {
  const _EmptyLibraryCard({required this.onImportTap});

  final VoidCallback onImportTap;

  @override
  Widget build(BuildContext context) {
    return HairlineCard(
      key: const Key('saved_empty_library_card'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      backgroundColor: TransAudioColors.surfaceContainerLow,
      radius: TransAudioRadius.xl,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: TransAudioColors.background,
              border: Border.all(color: TransAudioColors.outlineVariant),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.library_music_outlined,
              size: 26,
              color: TransAudioColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '0 SAVED ITEMS',
            key: const Key('saved_empty_count_badge'),
            style: TransAudioTypography.mono(
              fontSize: 11,
              color: TransAudioColors.primary,
            ).copyWith(letterSpacing: 1.4),
          ),
          const SizedBox(height: 8),
          const EditorialHeading(
            prefix: 'Your library is ',
            accent: 'empty',
            fontSize: 26,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Record live audio or import a song file to save its transcript here for instant replay.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const SizedBox(height: 16),
          InkWell(
            key: const Key('saved_empty_import_btn'),
            onTap: onImportTap,
            borderRadius: BorderRadius.circular(TransAudioRadius.full),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.upload_file_outlined,
                    size: 16,
                    color: TransAudioColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Import an audio file',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TransAudioTypography.labelSm(
                        color: TransAudioColors.primary,
                      ).copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TransAudioRadius.full),
      child: AnimatedContainer(
        duration: TransAudioMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? TransAudioColors.primary
              : TransAudioColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(TransAudioRadius.full),
          border: Border.all(
            color: selected
                ? TransAudioColors.primary
                : TransAudioColors.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TransAudioTypography.labelSm(
            color: selected
                ? TransAudioColors.onPrimary
                : TransAudioColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
