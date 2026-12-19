import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/services/service_providers.dart';

enum _SavedFilter { all, song, voice }

/// 3d. Saved Transcriptions (`/saved`).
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

  String _formatDateUpper(DateTime dt) {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${months[dt.month - 1]} ${dt.day}';
  }

  void _openSession(TranscriptSession session) {
    ref.read(activeSessionProvider.notifier).setSession(session);
    context.go(AppRoutes.reader);
  }

  Future<void> _deleteSession(TranscriptSession session) async {
    final player = ref.read(audioPlayerProvider);
    if (player.currentState.loadedSessionId == session.id) {
      await player.stop();
      if (ref.read(activeSessionProvider)?.id == session.id) {
        ref.read(activeSessionProvider.notifier).clear();
      }
    }
    await ref.read(savedTranscriptsProvider.notifier).deleteById(session.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${session.title}"'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: TransAudioColors.secondaryContainer,
          onPressed: () {
            ref.read(savedTranscriptsProvider.notifier).saveOrUpdate(session);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allSaved = ref.watch(savedTranscriptsProvider);
    final filtered = _applyFilters(allSaved);
    final hasQuery = _searchController.text.trim().isNotEmpty;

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
          // Search Input
          TextField(
            key: const Key('saved_search_field'),
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search saved songs & recordings...',
              prefixIcon: const Icon(
                Icons.search,
                size: 20,
                color: TransAudioColors.onSurfaceVariant,
              ),
              suffixIcon: hasQuery
                  ? IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close, size: 18),
                    )
                  : null,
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
                  selected: _filter == _SavedFilter.all,
                  onTap: () => setState(() => _filter = _SavedFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  key: const Key('saved_filter_song'),
                  label: 'Songs',
                  selected: _filter == _SavedFilter.song,
                  onTap: () => setState(() => _filter = _SavedFilter.song),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  key: const Key('saved_filter_voice'),
                  label: 'Voice',
                  selected: _filter == _SavedFilter.voice,
                  onTap: () => setState(() => _filter = _SavedFilter.voice),
                ),
              ],
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          // Saved Transcriptions List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: TransAudioColors.surfaceContainerLow,
                              border: Border.all(
                                color: TransAudioColors.outlineVariant,
                              ),
                            ),
                            child: const Icon(
                              Icons.bookmarks_outlined,
                              color: TransAudioColors.primary,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            allSaved.isEmpty
                                ? 'No saved transcriptions yet. Record or import audio to save it here.'
                                : 'No saved transcriptions match your search.',
                            key: const Key('saved_empty_text'),
                            textAlign: TextAlign.center,
                            style: TransAudioTypography.bodyMd(),
                          ),
                        ],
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
                      final isSong =
                          item.sourceKind == TranscriptSourceKind.song;
                      final meta =
                          '${item.sourceKind.badgeLabel} · ${item.duration.toMmSs()} · ${_formatDateUpper(item.createdAt)}';

                      return Dismissible(
                        key: ValueKey('dismiss_${item.id}'),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteSession(item),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: TransAudioColors.errorContainer,
                            borderRadius: BorderRadius.circular(
                              TransAudioRadius.lg,
                            ),
                          ),
                          child: const Icon(
                            Icons.delete_outline,
                            color: TransAudioColors.onErrorContainer,
                          ),
                        ),
                        child: InkWell(
                          key: Key('saved_item_${item.id}'),
                          onTap: () => _openSession(item),
                          borderRadius: BorderRadius.circular(
                            TransAudioRadius.lg,
                          ),
                          child: HairlineCard(
                            padding: const EdgeInsets.all(14),
                            backgroundColor:
                                TransAudioColors.surfaceContainerLowest,
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: TransAudioColors.surfaceContainerLow,
                                    border: Border.all(
                                      color: TransAudioColors.outlineVariant,
                                    ),
                                  ),
                                  child: Icon(
                                    isSong
                                        ? Icons.music_note_outlined
                                        : Icons.mic_none_outlined,
                                    color: TransAudioColors.primary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TransAudioTypography.title(
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        meta,
                                        style: TransAudioTypography.mono(
                                          fontSize: 11,
                                          color:
                                              TransAudioColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward,
                                  size: 18,
                                  color: TransAudioColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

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
