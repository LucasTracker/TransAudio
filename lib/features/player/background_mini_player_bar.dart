import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/services/service_providers.dart';

/// Determines whether the persistent in-app mini-player may render on [path].
bool shouldShowMiniPlayerForRoute(String path) {
  if (path == AppRoutes.reader) return false;
  if (path == AppRoutes.splash) return false;
  if (path == AppRoutes.transcribing) return false;
  if (path == AppRoutes.removingSaved) return false;
  if (path.startsWith('/onboarding')) return false;
  if (path.startsWith('/error')) return false;
  return true;
}

/// Persistent Cobalt Minimalist mini-player bar styled after Stitch screen
/// `4b. Background Player Notification`.
class BackgroundMiniPlayerBar extends ConsumerStatefulWidget {
  const BackgroundMiniPlayerBar({
    super.key,
    required this.onOpenReader,
  });

  final VoidCallback onOpenReader;

  @override
  ConsumerState<BackgroundMiniPlayerBar> createState() =>
      _BackgroundMiniPlayerBarState();
}

class _BackgroundMiniPlayerBarState
    extends ConsumerState<BackgroundMiniPlayerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _eqController;

  @override
  void initState() {
    super.initState();
    _eqController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void dispose() {
    _eqController.dispose();
    super.dispose();
  }

  void _syncEqualizer(bool isPlaying) {
    if (isPlaying && !_eqController.isAnimating) {
      _eqController.repeat();
    } else if (!isPlaying && _eqController.isAnimating) {
      _eqController.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSession = ref.watch(activeSessionProvider);
    final player = ref.watch(audioPlayerProvider);
    final playbackAsync = ref.watch(audioPlaybackStateProvider);
    final playback = playbackAsync.asData?.value ?? player.currentState;

    final visible =
        activeSession != null &&
        playback.isLoaded &&
        playback.loadedSessionId != null;

    if (!visible) {
      _syncEqualizer(false);
      return const SizedBox.shrink();
    }

    _syncEqualizer(playback.isPlaying);

    final title = playback.sessionTitle ?? activeSession.title;
    final subtitle = playback.sessionSubtitle ??
        (activeSession.sourceKind == TranscriptSourceKind.song
            ? 'Saved Song'
            : 'Voice Recording');
    final totalDuration = playback.duration > Duration.zero
        ? playback.duration
        : activeSession.duration;
    final progress = totalDuration.inMilliseconds > 0
        ? (playback.position.inMilliseconds / totalDuration.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;
    final cueText = playback.activeCueText;
    final cueTime = playback.activeCueTimestamp;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: HairlineCard(
          key: const Key('background_mini_player'),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          backgroundColor: TransAudioColors.surfaceContainerLowest,
          radius: TransAudioRadius.xl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top row: Brand mark, song title/subtitle, live equalizer, close
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const Key('mini_player_open_reader_tap'),
                      onTap: widget.onOpenReader,
                      borderRadius: BorderRadius.circular(TransAudioRadius.md),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: TransAudioColors.primary,
                            ),
                            child: const Icon(
                              Icons.graphic_eq,
                              size: 16,
                              color: TransAudioColors.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  key: const Key('mini_player_title'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TransAudioTypography.headline(
                                    fontSize: 18,
                                  ),
                                ),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TransAudioTypography.labelSm(
                                    color: TransAudioColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedBuilder(
                            animation: _eqController,
                            builder: (context, _) => _MiniEqualizer(
                              isPlaying: playback.isPlaying,
                              phase: _eqController.value * 2 * math.pi,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MiniCircleIconButton(
                    key: const Key('mini_player_close_btn'),
                    icon: Icons.close_rounded,
                    size: 32,
                    label: 'Stop background playback',
                    onPressed: () => ref.read(audioPlayerProvider).stop(),
                  ),
                ],
              ),
              if (cueText != null && cueText.isNotEmpty) ...[
                const SizedBox(height: 8),
                InkWell(
                  key: const Key('mini_player_cue_tap'),
                  onTap: widget.onOpenReader,
                  borderRadius: BorderRadius.circular(TransAudioRadius.md),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: TransAudioColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(TransAudioRadius.md),
                      border: Border.all(
                        color: TransAudioColors.outlineVariant,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            cueText,
                            key: const Key('mini_player_cue_text'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TransAudioTypography.bodyMd(
                              color: TransAudioColors.onSurface,
                            ).copyWith(fontSize: 12.5, height: 1.35),
                          ),
                        ),
                        if (cueTime != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            cueTime,
                            key: const Key('mini_player_cue_time'),
                            style: TransAudioTypography.mono(
                              fontSize: 11,
                              color: TransAudioColors.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(TransAudioRadius.full),
                child: LinearProgressIndicator(
                  key: const Key('mini_player_progress'),
                  value: progress,
                  minHeight: 3,
                  backgroundColor: TransAudioColors.outlineVariant,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    TransAudioColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '${playback.position.toMmSs()} / ${totalDuration.toMmSs()}',
                    key: const Key('mini_player_time_readout'),
                    style: TransAudioTypography.mono(
                      fontSize: 11,
                      color: TransAudioColors.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  _MiniCircleIconButton(
                    key: const Key('mini_player_rewind_btn'),
                    icon: Icons.replay_10_rounded,
                    size: 34,
                    label: 'Rewind 10 seconds',
                    onPressed: () =>
                        ref.read(audioPlayerProvider).skipBackward(),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    key: const Key('mini_player_play_pause_btn'),
                    onTap: () {
                      final p = ref.read(audioPlayerProvider);
                      if (playback.isPlaying) {
                        p.pause();
                      } else {
                        p.play();
                      }
                    },
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: TransAudioColors.primary,
                      ),
                      child: Icon(
                        playback.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: TransAudioColors.onPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _MiniCircleIconButton(
                    key: const Key('mini_player_forward_btn'),
                    icon: Icons.forward_10_rounded,
                    size: 34,
                    label: 'Forward 10 seconds',
                    onPressed: () =>
                        ref.read(audioPlayerProvider).skipForward(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniCircleIconButton extends StatelessWidget {
  const _MiniCircleIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 34,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: TransAudioColors.surfaceContainerLowest,
            border: Border.all(color: TransAudioColors.outlineVariant),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: (size * 0.5).clamp(15.0, 20.0),
            color: TransAudioColors.onSurface,
          ),
        ),
      ),
    );
  }
}

class _MiniEqualizer extends StatelessWidget {
  const _MiniEqualizer({
    required this.isPlaying,
    required this.phase,
  });

  final bool isPlaying;
  final double phase;

  static const _baseHeights = [10.0, 17.0, 12.0, 15.0];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: List.generate(_baseHeights.length, (i) {
          final factor = isPlaying
              ? (0.4 + 0.6 * (0.5 + 0.5 * math.sin(phase + i * 1.1)))
              : 0.45;
          final h = (_baseHeights[i] * factor).clamp(4.0, 18.0);
          return Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
            child: Container(
              width: 3,
              height: h,
              decoration: BoxDecoration(
                color: TransAudioColors.primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          );
        }),
      ),
    );
  }
}
