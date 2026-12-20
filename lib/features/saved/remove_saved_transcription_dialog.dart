import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// Formats a saved transcription date in uppercase editorial mono style (e.g. `DEC 18`).
String formatSavedDateUpper(DateTime dt) {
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

/// 3e. Remove Saved Transcription confirmation dialog overlaid on `3d`.
///
/// Returns `true` when the user confirms removal, or `false`/`null` when
/// canceled or dismissed.
Future<bool?> showRemoveSavedTranscriptionDialog(
  BuildContext context,
  TranscriptSession session,
) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss remove transcription dialog',
    barrierColor: TransAudioColors.onSurface.withValues(alpha: 0.35),
    transitionDuration: TransAudioMotion.stateChange,
    pageBuilder: (dialogContext, _, _) {
      return _RemoveSavedTranscriptionDialog(session: session);
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 2.0 * curved.value,
          sigmaY: 2.0 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

class _RemoveSavedTranscriptionDialog extends StatelessWidget {
  const _RemoveSavedTranscriptionDialog({required this.session});

  final TranscriptSession session;

  @override
  Widget build(BuildContext context) {
    final isSong = session.sourceKind == TranscriptSourceKind.song;
    final meta =
        '${session.sourceKind.badgeLabel} · ${session.duration.toMmSs()} · ${formatSavedDateUpper(session.createdAt)}';

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 342),
            child: Material(
              key: const Key('remove_saved_dialog'),
              color: TransAudioColors.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TransAudioRadius.xl),
                side: const BorderSide(color: TransAudioColors.outlineVariant),
              ),
              elevation: 16,
              shadowColor: TransAudioColors.onSurface.withValues(alpha: 0.16),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: TransAudioColors.surfaceContainerLow,
                            border: Border.all(
                              color: TransAudioColors.outlineVariant,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.delete_outline,
                            size: 22,
                            color: TransAudioColors.primary,
                          ),
                        ),
                        EditorialCircleIconButton(
                          key: const Key('remove_modal_close_btn'),
                          icon: Icons.close,
                          tooltip: 'Close confirmation modal',
                          iconColor: TransAudioColors.onSurfaceVariant,
                          size: 32,
                          onPressed: () => Navigator.of(context).pop(false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const EditorialHeading(
                      prefix: 'Remove saved ',
                      accent: 'transcription',
                      suffix: '?',
                      fontSize: 28,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Removing this item clears it from your saved library. You will need to import the file or record again to transcribe it.',
                      style: TransAudioTypography.bodyMd(),
                    ),
                    const SizedBox(height: 20),
                    // Target Item Preview
                    HairlineCard(
                      key: const Key('remove_modal_preview_card'),
                      padding: const EdgeInsets.all(14),
                      backgroundColor: TransAudioColors.surfaceContainerLow,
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
                              size: 20,
                              color: TransAudioColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  session.title,
                                  key: const Key('remove_modal_preview_title'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TransAudioTypography.title(
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  meta,
                                  key: const Key('remove_modal_preview_meta'),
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
                    const SizedBox(height: 20),
                    CobaltPrimaryButton(
                      key: const Key('remove_modal_confirm_btn'),
                      label: 'Remove from Saved',
                      leadingIcon: Icons.delete,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                    const SizedBox(height: 10),
                    CobaltSecondaryButton(
                      key: const Key('remove_modal_cancel_btn'),
                      label: 'Cancel',
                      height: 44,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
