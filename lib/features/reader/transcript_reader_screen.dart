import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_permissions_screen.dart';
import 'package:transaudio/features/reader/transcript_scroll_sync.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/service_providers.dart';

/// Editorial Transcript Reader (`/reader`).
class TranscriptReaderScreen extends ConsumerStatefulWidget {
  const TranscriptReaderScreen({
    super.key,
    this.autoResumeSyncDelay = kManualScrollAutoResumeDelay,
  });

  final Duration autoResumeSyncDelay;

  @override
  ConsumerState<TranscriptReaderScreen> createState() =>
      _TranscriptReaderScreenState();
}

class _TranscriptReaderScreenState extends ConsumerState<TranscriptReaderScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  late final ScrollController _scrollController;
  StreamSubscription<AudioPlaybackState>? _playerSub;
  AudioPlaybackState _playback = const AudioPlaybackState();

  String? _trackedSessionId;
  List<GlobalKey> _segmentKeys = const [];
  int _lastSyncedSegmentIndex = -1;
  bool _hasCompletedInitialSync = false;
  bool _autoScrollEnabled = true;
  bool _isProgrammaticScrolling = false;
  int _programmaticScrollEpoch = 0;
  TranscriptCueDirection _activeCueDirection = TranscriptCueDirection.inView;
  Timer? _autoResumeSyncTimer;

  bool _copied = false;
  Timer? _copyResetTimer;
  bool _editingTitle = false;
  bool _requestedNotifPerm = false;
  late TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scrollController = ScrollController();
    _titleController = TextEditingController();

    final player = ref.read(audioPlayerProvider);
    _playback = player.currentState;
    if (_playback.isPlaying) {
      _waveController.repeat();
    }
    _playerSub = player.stateStream.listen((state) {
      if (!mounted) return;
      final session = ref.read(activeSessionProvider);
      final wasPlaying = _playback.isPlaying;
      setState(() => _playback = state);
      if (state.isPlaying && !_waveController.isAnimating) {
        _waveController.repeat();
      } else if (!state.isPlaying && _waveController.isAnimating) {
        _waveController.stop();
      }
      if (!state.isPlaying) {
        _cancelAutoResumeSync();
      } else if (!wasPlaying &&
          state.isPlaying &&
          !_autoScrollEnabled &&
          session != null &&
          session.hasTimestamps) {
        _scheduleAutoResumeSync();
      }
      if (session != null && session.hasTimestamps) {
        final nextIndex = _activeSegmentIndex(session, state.position);
        if (nextIndex >= 0) {
          if (_autoScrollEnabled) {
            if (nextIndex != _lastSyncedSegmentIndex) {
              _scheduleScrollToSegment(
                nextIndex,
                animate: _hasCompletedInitialSync,
              );
            }
          } else {
            _lastSyncedSegmentIndex = nextIndex;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _refreshActiveCueDirection(session, nextIndex);
            });
          }
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAudioIfNeeded());
  }

  Future<void> _loadAudioIfNeeded() async {
    final session = ref.read(activeSessionProvider);
    if (session == null) return;
    _titleController.text = session.title;

    final path = session.audioFilePath;
    if (path != null && path.isNotEmpty) {
      final player = ref.read(audioPlayerProvider);
      final ownerName = ref.read(appConfigProvider).profile?.fullName;
      try {
        await player.loadSession(session, ownerName: ownerName);
        if (mounted) {
          setState(() => _playback = player.currentState);
          if (_playback.isPlaying && !_waveController.isAnimating) {
            _waveController.repeat();
          }
        }
      } catch (_) {
        // Allow reading transcript gracefully even if local audio is unavailable.
      }
    }

    if (!mounted) return;
    final currentSession = ref.read(activeSessionProvider);
    if (currentSession != null &&
        currentSession.hasTimestamps &&
        _autoScrollEnabled) {
      final activeIndex = _activeSegmentIndex(currentSession);
      if (activeIndex >= 0) {
        _scheduleScrollToSegment(activeIndex, animate: false);
      }
    }
  }

  @override
  void dispose() {
    _copyResetTimer?.cancel();
    _autoResumeSyncTimer?.cancel();
    _playerSub?.cancel();
    _waveController.dispose();
    _scrollController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _ensureSegmentKeys(TranscriptSession session) {
    final sessionChanged = _trackedSessionId != session.id;
    if (!sessionChanged && _segmentKeys.length == session.segments.length) {
      return;
    }
    final hadPreviousSession = _trackedSessionId != null;
    _trackedSessionId = session.id;
    _segmentKeys = List<GlobalKey>.generate(
      session.segments.length,
      (_) => GlobalKey(),
    );
    if (sessionChanged) {
      _cancelAutoResumeSync();
      _lastSyncedSegmentIndex = -1;
      _hasCompletedInitialSync = false;
      _autoScrollEnabled = true;
      _isProgrammaticScrolling = false;
      _programmaticScrollEpoch++;
      _activeCueDirection = TranscriptCueDirection.inView;
      if (hadPreviousSession) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_loadAudioIfNeeded());
          }
        });
      }
    }
  }

  ({double itemTop, double itemBottom, double itemHeight})?
  _measureSegmentBounds(int index) {
    if (index < 0 || index >= _segmentKeys.length) return null;
    final ctx = _segmentKeys[index].currentContext;
    if (ctx == null) return null;
    final renderObject = ctx.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) return null;
    final itemTop = viewport.getOffsetToReveal(renderObject, 0.0).offset;
    final itemHeight = renderObject.size.height;
    return (
      itemTop: itemTop,
      itemBottom: itemTop + itemHeight,
      itemHeight: itemHeight,
    );
  }

  void _scheduleScrollToSegment(int index, {required bool animate}) {
    _lastSyncedSegmentIndex = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToSegment(index, animate: animate);
    });
  }

  void _scrollToSegment(int index, {required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final bounds = _measureSegmentBounds(index);
    if (bounds == null) return;

    _hasCompletedInitialSync = true;
    final position = _scrollController.position;
    final target = computeTargetScrollOffset(
      itemTop: bounds.itemTop,
      itemHeight: bounds.itemHeight,
      viewportHeight: position.viewportDimension,
      maxScrollExtent: position.maxScrollExtent,
      topPadding: TransAudioSpacing.md,
    );

    if ((position.pixels - target).abs() < 1.0) {
      return;
    }

    final epoch = ++_programmaticScrollEpoch;
    _isProgrammaticScrolling = true;

    if (!animate) {
      try {
        _scrollController.jumpTo(target);
      } finally {
        if (_programmaticScrollEpoch == epoch) {
          _isProgrammaticScrolling = false;
        }
      }
      return;
    }

    unawaited(
      _scrollController
          .animateTo(
            target,
            duration: TransAudioMotion.surfaceEnter,
            curve: TransAudioMotion.enterCurve,
          )
          .whenComplete(() {
            if (_programmaticScrollEpoch == epoch) {
              _isProgrammaticScrolling = false;
            }
          }),
    );
  }

  void _refreshActiveCueDirection(TranscriptSession session, int activeIndex) {
    if (!mounted || !session.hasTimestamps || !_scrollController.hasClients) {
      return;
    }
    final bounds = _measureSegmentBounds(activeIndex);
    if (bounds == null) return;
    final position = _scrollController.position;
    final nextDirection = resolveCueDirection(
      itemTop: bounds.itemTop,
      itemBottom: bounds.itemBottom,
      viewportTop: position.pixels,
      viewportBottom: position.pixels + position.viewportDimension,
    );
    if (nextDirection != _activeCueDirection) {
      setState(() => _activeCueDirection = nextDirection);
    }
  }

  void _cancelAutoResumeSync() {
    _autoResumeSyncTimer?.cancel();
    _autoResumeSyncTimer = null;
  }

  void _scheduleAutoResumeSync() {
    _cancelAutoResumeSync();
    if (!mounted || _autoScrollEnabled || !_playback.isPlaying) return;
    final session = ref.read(activeSessionProvider);
    if (session == null || !session.hasTimestamps) return;

    _autoResumeSyncTimer = Timer(widget.autoResumeSyncDelay, () {
      if (!mounted || _autoScrollEnabled || !_playback.isPlaying) return;
      _reengageAutoScrollAndSync(animate: true);
    });
  }

  bool _handleScrollNotification(
    ScrollNotification notification,
    TranscriptSession session,
    int activeIndex,
  ) {
    if (!session.hasTimestamps || activeIndex < 0) {
      return false;
    }

    final isUserDragStart =
        notification is ScrollStartNotification &&
        notification.dragDetails != null;
    final isExternalUserScroll =
        notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle &&
        !_isProgrammaticScrolling;

    if (isUserDragStart || isExternalUserScroll) {
      _cancelAutoResumeSync();
      if (isUserDragStart) {
        _programmaticScrollEpoch++;
        _isProgrammaticScrolling = false;
      }
      if (_autoScrollEnabled) {
        setState(() => _autoScrollEnabled = false);
      }
      _refreshActiveCueDirection(session, activeIndex);
      return false;
    }

    if (!_autoScrollEnabled) {
      if (notification is ScrollUpdateNotification) {
        if (notification.dragDetails != null) {
          _cancelAutoResumeSync();
        }
        _refreshActiveCueDirection(session, activeIndex);
      } else if (notification is ScrollEndNotification) {
        _refreshActiveCueDirection(session, activeIndex);
        if (_playback.isPlaying) {
          _scheduleAutoResumeSync();
        }
      }
    }
    return false;
  }

  void _reengageAutoScrollAndSync({bool animate = true}) {
    _cancelAutoResumeSync();
    final session = ref.read(activeSessionProvider);
    if (session == null || !session.hasTimestamps) return;
    if (!_autoScrollEnabled ||
        _activeCueDirection != TranscriptCueDirection.inView) {
      setState(() {
        _autoScrollEnabled = true;
        _activeCueDirection = TranscriptCueDirection.inView;
      });
    }
    final activeIndex = _activeSegmentIndex(session);
    if (activeIndex >= 0) {
      _lastSyncedSegmentIndex = activeIndex;
      if (_scrollController.hasClients) {
        _scrollToSegment(activeIndex, animate: animate);
      } else {
        _scheduleScrollToSegment(activeIndex, animate: animate);
      }
    }
  }

  Future<void> _copyTranscript(TranscriptSession session) async {
    await Clipboard.setData(ClipboardData(text: session.fullCopyText));
    _copyResetTimer?.cancel();
    if (mounted) {
      setState(() => _copied = true);
      _copyResetTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _copied = false);
      });
    }
  }

  void _startInlineTitleEdit(String currentTitle) {
    setState(() {
      _titleController.text = currentTitle;
      _editingTitle = true;
    });
  }

  void _commitTitleEdit() {
    final trimmed = _titleController.text.trim();
    if (trimmed.isNotEmpty) {
      ref.read(activeSessionProvider.notifier).renameTitle(trimmed);
    }
    setState(() => _editingTitle = false);
  }

  Future<void> _requestNotificationPermissionOnce() async {
    if (_requestedNotifPerm) return;
    _requestedNotifPerm = true;
    try {
      await ref.read(permissionBridgeProvider).requestNotifications();
    } catch (_) {
      // Notification permission denial must never block playback.
    }
  }

  Future<void> _togglePlayPause() async {
    final player = ref.read(audioPlayerProvider);
    if (_playback.isPlaying) {
      await player.pause();
    } else {
      unawaited(_requestNotificationPermissionOnce());
      await player.play();
    }
  }

  Future<void> _seekTo(Duration target) async {
    final session = ref.read(activeSessionProvider);
    if (session != null && session.hasTimestamps && !_autoScrollEnabled) {
      setState(() {
        _autoScrollEnabled = true;
        _activeCueDirection = TranscriptCueDirection.inView;
      });
    }
    await ref.read(audioPlayerProvider).seek(target);
    if (mounted) {
      _reengageAutoScrollAndSync(animate: true);
    }
  }

  Future<void> _skipBackward() async {
    final session = ref.read(activeSessionProvider);
    if (session != null && session.hasTimestamps && !_autoScrollEnabled) {
      setState(() {
        _autoScrollEnabled = true;
        _activeCueDirection = TranscriptCueDirection.inView;
      });
    }
    await ref.read(audioPlayerProvider).skipBackward();
    if (mounted) {
      _reengageAutoScrollAndSync(animate: true);
    }
  }

  Future<void> _skipForward() async {
    final session = ref.read(activeSessionProvider);
    if (session != null && session.hasTimestamps && !_autoScrollEnabled) {
      setState(() {
        _autoScrollEnabled = true;
        _activeCueDirection = TranscriptCueDirection.inView;
      });
    }
    await ref.read(audioPlayerProvider).skipForward();
    if (mounted) {
      _reengageAutoScrollAndSync(animate: true);
    }
  }

  int _activeSegmentIndex(TranscriptSession session, [Duration? position]) {
    if (!session.hasTimestamps || session.segments.isEmpty) return -1;
    final currentPos = position ?? _playback.position;
    var active = 0;
    for (var i = 0; i < session.segments.length; i++) {
      if (currentPos >= session.segments[i].startTime) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(activeSessionProvider);
    if (session == null) {
      return EditorialScreenShell(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No active transcript session.',
                style: TransAudioTypography.bodyMd(),
              ),
              const SizedBox(height: 16),
              CobaltPrimaryButton(
                label: 'Back to Voice Canvas',
                fullWidth: false,
                onPressed: () => context.go(AppRoutes.canvas),
              ),
            ],
          ),
        ),
      );
    }

    _ensureSegmentKeys(session);

    final totalDuration = _playback.duration > Duration.zero
        ? _playback.duration
        : session.duration;
    final activeIndex = _activeSegmentIndex(session);
    final progress = totalDuration.inMilliseconds > 0
        ? (_playback.position.inMilliseconds / totalDuration.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;
    final showSyncPill =
        session.hasTimestamps && !_autoScrollEnabled && activeIndex >= 0;
    final activeSyncTimestamp = _playback.position.toMmSs();

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                key: const Key('reader_back_btn'),
                icon: Icons.arrow_back,
                tooltip: 'Back to recordings',
                onPressed: () => context.go(AppRoutes.canvas),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TransAudio',
                    style: TransAudioTypography.labelLg(
                      color: TransAudioColors.primary,
                    ),
                  ),
                  if (session.isDemo) ...[
                    const SizedBox(width: 6),
                    const EditorialStepPill(label: 'DEMO'),
                  ],
                ],
              ),
              EditorialCircleIconButton(
                key: const Key('reader_copy_btn'),
                icon: _copied ? Icons.check : Icons.content_copy_outlined,
                iconColor: _copied
                    ? TransAudioColors.primary
                    : TransAudioColors.onSurface,
                tooltip: 'Copy full transcript',
                onPressed: () => _copyTranscript(session),
              ),
            ],
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          Row(
            children: [
              Text(
                _formatDate(session.createdAt),
                style: TransAudioTypography.mono(
                  fontSize: 12,
                  color: TransAudioColors.onSurfaceVariant,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '·',
                  style: TransAudioTypography.mono(
                    fontSize: 12,
                    color: TransAudioColors.outline,
                  ),
                ),
              ),
              Text(
                totalDuration.toMmSs(),
                style: TransAudioTypography.mono(
                  fontSize: 12,
                  color: TransAudioColors.primary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '·',
                  style: TransAudioTypography.mono(
                    fontSize: 12,
                    color: TransAudioColors.outline,
                  ),
                ),
              ),
              Text(
                session.mode == TranscriptionMode.verbatim
                    ? 'Verbatim'
                    : 'Smart Clean',
                style: TransAudioTypography.mono(
                  fontSize: 12,
                  color: TransAudioColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_editingTitle)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('reader_title_input'),
                    controller: _titleController,
                    autofocus: true,
                    style: TransAudioTypography.headline(fontSize: 26),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _commitTitleEdit(),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                EditorialCircleIconButton(
                  key: const Key('reader_title_save_btn'),
                  icon: Icons.check,
                  iconColor: TransAudioColors.primary,
                  tooltip: 'Save title',
                  onPressed: _commitTitleEdit,
                ),
              ],
            )
          else
            InkWell(
              key: const Key('reader_title_tap'),
              onTap: () => _startInlineTitleEdit(session.title),
              borderRadius: BorderRadius.circular(TransAudioRadius.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      session.title,
                      key: const Key('reader_title_text'),
                      style: TransAudioTypography.headline(fontSize: 28),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: TransAudioColors.outline,
                  ),
                ],
              ),
            ),
          const SizedBox(height: TransAudioSpacing.md),
          AnimatedBuilder(
            animation: _waveController,
            builder: (context, _) {
              return _SpokenWaveformVisualizer(
                isPlaying: _playback.isPlaying,
                progress: progress,
                phase: _waveController.value * 2 * math.pi,
              );
            },
          ),
          const SizedBox(height: TransAudioSpacing.md),
          const Divider(),
          Expanded(
            child: Stack(
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: (notification) => _handleScrollNotification(
                    notification,
                    session,
                    activeIndex,
                  ),
                  child: SingleChildScrollView(
                    key: const Key('reader_transcript_scroll'),
                    controller: _scrollController,
                    padding: const EdgeInsets.only(
                      top: TransAudioSpacing.md,
                      bottom: TransAudioSpacing.xl + 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var index = 0;
                          index < session.segments.length;
                          index++
                        ) ...[
                          if (index > 0) const SizedBox(height: 14),
                          _buildSegmentItem(
                            session: session,
                            index: index,
                            activeIndex: activeIndex,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: TransAudioMotion.stateChange,
                      switchInCurve: TransAudioMotion.enterCurve,
                      switchOutCurve: TransAudioMotion.standardCurve,
                      child: showSyncPill
                          ? _SyncToPlaybackPill(
                              key: const Key('reader_sync_pill'),
                              direction: _activeCueDirection,
                              timestamp: activeSyncTimestamp,
                              onTap: () =>
                                  _reengageAutoScrollAndSync(animate: true),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          // Floating Minimalist Transport Dock (aligned with Stitch 4b transport bar)
          HairlineCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            backgroundColor: TransAudioColors.surfaceContainerLowest,
            radius: TransAudioRadius.xl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    activeTrackColor: TransAudioColors.primary,
                    inactiveTrackColor: TransAudioColors.outlineVariant,
                    thumbColor: TransAudioColors.primary,
                  ),
                  child: Slider(
                    key: const Key('reader_progress_slider'),
                    value: progress,
                    onChanged: totalDuration.inMilliseconds > 0
                        ? (val) {
                            final ms =
                                (val * totalDuration.inMilliseconds).round();
                            _seekTo(Duration(milliseconds: ms));
                          }
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _playback.position.toMmSs(),
                        key: const Key('reader_active_time'),
                        style: TransAudioTypography.mono(
                          fontSize: 11,
                          color: TransAudioColors.primary,
                        ),
                      ),
                      Text(
                        totalDuration.toMmSs(),
                        key: const Key('reader_total_time'),
                        style: TransAudioTypography.mono(
                          fontSize: 11,
                          color: TransAudioColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EditorialCircleIconButton(
                      key: const Key('reader_rewind_btn'),
                      icon: Icons.replay_10_rounded,
                      size: 38,
                      tooltip: 'Rewind 10 seconds',
                      onPressed: _skipBackward,
                    ),
                    const SizedBox(width: 20),
                    InkWell(
                      key: const Key('reader_play_pause_btn'),
                      onTap: _togglePlayPause,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: TransAudioColors.primary,
                        ),
                        child: Icon(
                          _playback.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: TransAudioColors.onPrimary,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    EditorialCircleIconButton(
                      key: const Key('reader_forward_btn'),
                      icon: Icons.forward_10_rounded,
                      size: 38,
                      tooltip: 'Forward 10 seconds',
                      onPressed: _skipForward,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentItem({
    required TranscriptSession session,
    required int index,
    required int activeIndex,
  }) {
    final seg = session.segments[index];
    if (!session.hasTimestamps) {
      return Text(
        seg.text,
        key: Key('smart_paragraph_$index'),
        style: TransAudioTypography.bodyLg(),
      );
    }

    final isActive = index == activeIndex;
    return KeyedSubtree(
      key: _segmentKeys[index],
      child: InkWell(
        key: Key('segment_row_$index'),
        onTap: () => _seekTo(seg.startTime),
        borderRadius: BorderRadius.circular(TransAudioRadius.md),
        child: AnimatedContainer(
          duration: TransAudioMotion.stateChange,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: isActive
                ? TransAudioColors.surfaceContainerLow
                : Colors.transparent,
            borderRadius: BorderRadius.circular(TransAudioRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                key: Key('segment_timestamp_$index'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? TransAudioColors.primary
                      : TransAudioColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(TransAudioRadius.sm),
                ),
                child: Text(
                  seg.formattedTimestamp,
                  style: TransAudioTypography.mono(
                    fontSize: 12,
                    color: isActive
                        ? TransAudioColors.onPrimary
                        : TransAudioColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  seg.text,
                  style: TransAudioTypography.bodyLg(
                    color: isActive
                        ? TransAudioColors.onSurface
                        : TransAudioColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpokenWaveformVisualizer extends StatelessWidget {
  const _SpokenWaveformVisualizer({
    required this.isPlaying,
    required this.progress,
    required this.phase,
  });

  final bool isPlaying;
  final double progress;
  final double phase;

  static const _barCount = 28;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(_barCount, (i) {
          final ratio = i / (_barCount - 1);
          final base = 0.28 + 0.52 * math.sin(ratio * math.pi);
          final anim = isPlaying
              ? (0.55 + 0.45 * math.sin(phase + i * 0.55))
              : 0.6;
          final height = (34 * base * anim).clamp(6.0, 34.0);
          final isPlayed = ratio <= progress;

          return Container(
            width: 3.5,
            height: height,
            decoration: BoxDecoration(
              color: isPlayed
                  ? TransAudioColors.primary
                  : TransAudioColors.primary.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(99),
            ),
          );
        }),
      ),
    );
  }
}

class _SyncToPlaybackPill extends StatelessWidget {
  const _SyncToPlaybackPill({
    super.key,
    required this.direction,
    required this.timestamp,
    required this.onTap,
  });

  final TranscriptCueDirection direction;
  final String timestamp;
  final VoidCallback onTap;

  IconData get _directionIcon => switch (direction) {
    TranscriptCueDirection.above => Icons.arrow_upward_rounded,
    TranscriptCueDirection.below => Icons.arrow_downward_rounded,
    TranscriptCueDirection.inView => Icons.my_location_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Sync transcript to $timestamp',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TransAudioRadius.full),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: TransAudioColors.primary,
              borderRadius: BorderRadius.circular(TransAudioRadius.full),
              boxShadow: [
                BoxShadow(
                  color: TransAudioColors.primary.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _directionIcon,
                  key: const Key('reader_sync_pill_icon'),
                  size: 16,
                  color: TransAudioColors.onPrimary,
                ),
                const SizedBox(width: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Sync to ',
                        style: TransAudioTypography.labelSm(
                          color: TransAudioColors.onPrimary,
                        ),
                      ),
                      TextSpan(
                        text: timestamp,
                        style: TransAudioTypography.mono(
                          fontSize: 12,
                          color: TransAudioColors.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
