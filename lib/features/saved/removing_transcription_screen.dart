import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// 3e-b. Removing Transcription (`/saved/removing`).
///
/// Displays an animated confirmation after a saved transcription has been
/// removed and automatically returns to Saved Transcriptions (`3d` or `3f`).
class RemovingTranscriptionScreen extends ConsumerStatefulWidget {
  const RemovingTranscriptionScreen({
    super.key,
    this.autoReturnDelay = const Duration(milliseconds: 1500),
  });

  final Duration autoReturnDelay;

  @override
  ConsumerState<RemovingTranscriptionScreen> createState() =>
      _RemovingTranscriptionScreenState();
}

class _RemovingTranscriptionScreenState
    extends ConsumerState<RemovingTranscriptionScreen>
    with TickerProviderStateMixin {
  late final AnimationController _ringController;
  late final AnimationController _completeController;
  late final Animation<double> _circleAnimation;
  late final Animation<double> _checkAnimation;
  late final Animation<double> _barAnimation;

  Timer? _autoReturnTimer;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    _completeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _circleAnimation = CurvedAnimation(
      parent: _completeController,
      curve: const Interval(0.0, 0.83, curve: Curves.easeOutCubic),
    );
    _checkAnimation = CurvedAnimation(
      parent: _completeController,
      curve: const Interval(0.44, 0.94, curve: Curves.easeOutCubic),
    );
    _barAnimation = Tween<double>(begin: 0.15, end: 1.0).animate(
      CurvedAnimation(
        parent: _completeController,
        curve: const Interval(0.0, 0.94, curve: Curves.easeOutCubic),
      ),
    );

    _autoReturnTimer = Timer(widget.autoReturnDelay, _returnToSaved);
  }

  @override
  void dispose() {
    _autoReturnTimer?.cancel();
    _ringController.dispose();
    _completeController.dispose();
    super.dispose();
  }

  void _returnToSaved() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _autoReturnTimer?.cancel();
    _autoReturnTimer = null;
    context.go(AppRoutes.saved);
  }

  @override
  Widget build(BuildContext context) {
    final removed = ref.watch(lastRemovedSessionProvider);
    final itemTitle = removed?.title ?? 'Saved transcription';

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              EditorialCircleIconButton(
                key: const Key('removing_back_btn'),
                icon: Icons.arrow_back,
                tooltip: 'Back to saved transcriptions',
                onPressed: _returnToSaved,
              ),
            ],
          ),
          const Spacer(),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _ringController,
                      builder: (context, _) {
                        final t = Curves.easeOutCubic.transform(
                          _ringController.value,
                        );
                        final scale = 0.86 + (0.44 * t);
                        final opacity = (0.7 * (1.0 - t)).clamp(0.0, 0.7);
                        return Transform.scale(
                          scale: scale,
                          child: Opacity(
                            opacity: opacity,
                            child: Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: TransAudioColors.surfaceContainerLow,
                                border: Border.all(
                                  color: TransAudioColors.primary.withValues(
                                    alpha: 0.3,
                                  ),
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: TransAudioColors.surfaceContainerLow,
                        border: Border.all(
                          color: TransAudioColors.outlineVariant,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: AnimatedBuilder(
                        animation: _completeController,
                        builder: (context, _) {
                          return CustomPaint(
                            key: const Key('removing_check_graphic'),
                            size: const Size(80, 80),
                            painter: _RemovalCheckPainter(
                              circleProgress: _circleAnimation.value,
                              checkProgress: _checkAnimation.value,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TransAudioSpacing.lg),
              Text(
                'LIBRARY UPDATED · 1 ITEM CLEARED',
                key: const Key('removing_status_label'),
                textAlign: TextAlign.center,
                style: TransAudioTypography.mono(
                  fontSize: 11,
                  color: TransAudioColors.primary,
                ).copyWith(letterSpacing: 1.4),
              ),
              const SizedBox(height: TransAudioSpacing.xs),
              const EditorialHeading(
                prefix: 'Transcription ',
                accent: 'removed',
                suffix: '.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: TransAudioSpacing.xs),
              Text(
                'Cleared from your saved library. You can re-import the audio or record again anytime.',
                textAlign: TextAlign.center,
                style: TransAudioTypography.bodyMd(),
              ),
              const SizedBox(height: TransAudioSpacing.lg),
              HairlineCard(
                key: const Key('removing_status_card'),
                padding: const EdgeInsets.all(16),
                backgroundColor: TransAudioColors.surfaceContainerLow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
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
                          child: const Icon(
                            Icons.delete_sweep_outlined,
                            size: 20,
                            color: TransAudioColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            itemTitle,
                            key: const Key('removing_item_title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TransAudioTypography.title(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: TransAudioColors.outlineVariant,
                        borderRadius: BorderRadius.circular(
                          TransAudioRadius.full,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.centerLeft,
                      child: AnimatedBuilder(
                        animation: _barAnimation,
                        builder: (context, _) {
                          return FractionallySizedBox(
                            key: const Key('removing_progress_bar'),
                            widthFactor: _barAnimation.value.clamp(0.0, 1.0),
                            heightFactor: 1.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: TransAudioColors.primary,
                                borderRadius: BorderRadius.circular(
                                  TransAudioRadius.full,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _RemovalCheckPainter extends CustomPainter {
  const _RemovalCheckPainter({
    required this.circleProgress,
    required this.checkProgress,
  });

  final double circleProgress;
  final double checkProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 84.0;
    final center = Offset(42 * scale, 42 * scale);
    final radius = 36 * scale;

    final trackPaint = Paint()
      ..color = TransAudioColors.outlineVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * scale;
    canvas.drawCircle(center, radius, trackPaint);

    if (circleProgress > 0) {
      final arcPaint = Paint()
        ..color = TransAudioColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 * scale
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * circleProgress.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }

    if (checkProgress > 0) {
      final checkPath = Path()
        ..moveTo(27 * scale, 43 * scale)
        ..lineTo(37 * scale, 53 * scale)
        ..lineTo(57 * scale, 32 * scale);
      final metrics = checkPath.computeMetrics().toList();
      if (metrics.isNotEmpty) {
        final metric = metrics.first;
        final extracted = metric.extractPath(
          0,
          metric.length * checkProgress.clamp(0.0, 1.0),
        );
        final checkPaint = Paint()
          ..color = TransAudioColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(extracted, checkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RemovalCheckPainter oldDelegate) =>
      oldDelegate.circleProgress != circleProgress ||
      oldDelegate.checkProgress != checkProgress;
}
