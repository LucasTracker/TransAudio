import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// 1. Launch & Logo Animation (`/splash`).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.revealDuration = TransAudioMotion.logoReveal,
  });

  final Duration revealDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.revealDuration,
    );
    _scale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: TransAudioMotion.revealCurve),
    );
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final animFuture = _controller.forward().orCancel.catchError((_) {});
    final hydrateFuture = ref.read(appConfigProvider.notifier).hydrate();
    await Future.wait([animFuture, hydrateFuture]);
    if (!mounted) return;

    final config = ref.read(appConfigProvider);
    final destination = AppRoutes.resolvePostSplashDestination(config);
    context.go(destination);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EditorialScreenShell(
      child: Column(
        children: [
          const Spacer(),
          FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandLogoMark(size: 82),
                  const SizedBox(height: TransAudioSpacing.lg),
                  Text(
                    'TransAudio',
                    style: TransAudioTypography.display(fontSize: 40),
                  ),
                  const SizedBox(height: TransAudioSpacing.xs),
                  Text(
                    'POWERED BY GEMINI 3.5 TRANSCRIBE',
                    style: TransAudioTypography.mono(
                      fontSize: 11,
                      color: TransAudioColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: TransAudioColors.primary,
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
        ],
      ),
    );
  }
}
