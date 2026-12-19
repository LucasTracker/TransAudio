import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// Editorial serif headline supporting an italic Cobalt Blue accent segment.
class EditorialHeading extends StatelessWidget {
  const EditorialHeading({
    super.key,
    required this.prefix,
    this.accent,
    this.suffix = '',
    this.fontSize = 38,
    this.textAlign = TextAlign.start,
  });

  final String prefix;
  final String? accent;
  final String suffix;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final lineHeight = (fontSize + 4) / fontSize;
    return Text.rich(
      TextSpan(
        style: TransAudioTypography.display(
          fontSize: fontSize,
          height: lineHeight,
        ),
        children: [
          if (prefix.isNotEmpty) TextSpan(text: prefix),
          if (accent != null && accent!.isNotEmpty)
            TextSpan(
              text: accent,
              style: TransAudioTypography.displayAccent(
                fontSize: fontSize,
                height: lineHeight,
              ),
            ),
          if (suffix.isNotEmpty) TextSpan(text: suffix),
        ],
      ),
      textAlign: textAlign,
    );
  }
}

/// Primary Cobalt pill CTA button.
class CobaltPrimaryButton extends StatelessWidget {
  const CobaltPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.fullWidth = true,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool fullWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      height: height,
      width: fullWidth ? double.infinity : null,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: TransAudioColors.primary,
          foregroundColor: TransAudioColors.onPrimary,
          disabledBackgroundColor: TransAudioColors.primary.withValues(
            alpha: 0.4,
          ),
          disabledForegroundColor: TransAudioColors.onPrimary,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: 0,
        ),
        child: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: TransAudioColors.onPrimary,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (leadingIcon != null) ...[
                    Icon(leadingIcon, size: 18),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TransAudioTypography.labelLg(
                        color: TransAudioColors.onPrimary,
                      ),
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(trailingIcon, size: 18),
                  ],
                ],
              ),
      ),
    );
    return button;
  }
}

/// Secondary hairline outlined pill button.
class CobaltSecondaryButton extends StatelessWidget {
  const CobaltSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.foregroundColor = TransAudioColors.onSurface,
    this.borderColor = TransAudioColors.outlineVariant,
    this.fullWidth = true,
    this.height = 48,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final Color foregroundColor;
  final Color borderColor;
  final bool fullWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: fullWidth ? double.infinity : null,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: TransAudioColors.surfaceContainerLowest,
          foregroundColor: foregroundColor,
          side: BorderSide(color: borderColor),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leadingIcon != null) ...[
              Icon(leadingIcon, size: 18, color: foregroundColor),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TransAudioTypography.labelLg(color: foregroundColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 36px circular hairline icon button used in top editorial headers.
class EditorialCircleIconButton extends StatelessWidget {
  const EditorialCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor = TransAudioColors.onSurface,
    this.backgroundColor = TransAudioColors.surfaceContainerLowest,
    this.size = 38,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color iconColor;
  final Color backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: backgroundColor,
              border: Border.all(color: TransAudioColors.outlineVariant),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: (size * 0.48).clamp(15.0, 22.0), color: iconColor),
          ),
        ),
      ),
    );
  }
}

/// Monospace status / step / timestamp pill.
class EditorialStepPill extends StatelessWidget {
  const EditorialStepPill({
    super.key,
    required this.label,
    this.backgroundColor = TransAudioColors.surfaceContainerLow,
    this.textColor = TransAudioColors.primary,
    this.borderColor = TransAudioColors.outlineVariant,
    this.dotColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color borderColor;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(TransAudioRadius.full),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TransAudioTypography.mono(fontSize: 11, color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flat tonal card with crisp 1px hairline outline.
class HairlineCard extends StatelessWidget {
  const HairlineCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.backgroundColor = TransAudioColors.surfaceContainerLow,
    this.borderColor = TransAudioColors.outlineVariant,
    this.radius = TransAudioRadius.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}

/// Mobile-first centered editorial scaffold matching the 390px Stitch canvas.
class EditorialScreenShell extends StatelessWidget {
  const EditorialScreenShell({
    super.key,
    required this.child,
    this.backgroundColor = TransAudioColors.background,
    this.padding = const EdgeInsets.symmetric(
      horizontal: TransAudioSpacing.pageMargin,
      vertical: TransAudioSpacing.lg,
    ),
  });

  final Widget child;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// TransAudio soundwave-and-bolt Cobalt minimalist logo mark.
class BrandLogoMark extends StatelessWidget {
  const BrandLogoMark({
    super.key,
    this.size = 76,
    this.backgroundColor = TransAudioColors.primary,
    this.foregroundColor = TransAudioColors.onPrimary,
  });

  final double size;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: CustomPaint(
        painter: _BrandWavePainter(color: foregroundColor),
      ),
    );
  }
}

class _BrandWavePainter extends CustomPainter {
  const _BrandWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Exact 160x160 Stitch soundwave + diagonal thunderbolt cut-off mark.
    canvas.save();
    final pad = size.width * 0.10;
    final drawSize = size.width - pad * 2;
    canvas.translate(pad, pad);
    canvas.scale(drawSize / 160.0, drawSize / 160.0);

    final barPaint = Paint()..color = color.withValues(alpha: 0.92);
    const bars = [
      (14.0, 68.0, 24.0),
      (28.0, 54.0, 52.0),
      (42.0, 38.0, 84.0),
      (56.0, 48.0, 64.0),
      (70.0, 26.0, 108.0),
      (84.0, 34.0, 92.0),
      (98.0, 50.0, 60.0),
      (112.0, 38.0, 84.0),
      (126.0, 56.0, 48.0),
      (140.0, 68.0, 24.0),
    ];
    for (final (x, y, h) in bars) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 8, h),
          const Radius.circular(4),
        ),
        barPaint,
      );
    }

    final boltPath = Path()
      ..moveTo(104, 20)
      ..lineTo(52, 84)
      ..lineTo(80, 84)
      ..lineTo(56, 140)
      ..lineTo(108, 76)
      ..lineTo(80, 76)
      ..close();

    final haloPaint = Paint()
      ..color = TransAudioColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(boltPath, haloPaint);
    canvas.drawPath(
      boltPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandWavePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Abstract Cobalt acoustic wave ribbon for the Voice Canvas screen.
class CobaltAcousticRibbon extends StatelessWidget {
  const CobaltAcousticRibbon({
    super.key,
    this.height = 172,
    this.phase = 0.0,
    this.amplitude = 1.0,
  });

  final double height;
  final double phase;
  final double amplitude;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: TransAudioColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(TransAudioRadius.xl),
        border: Border.all(color: TransAudioColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _AcousticRibbonPainter(phase: phase, amplitude: amplitude),
      ),
    );
  }
}

class _AcousticRibbonPainter extends CustomPainter {
  const _AcousticRibbonPainter({required this.phase, required this.amplitude});

  final double phase;
  final double amplitude;

  @override
  void paint(Canvas canvas, Size size) {
    final layers = [
      (TransAudioColors.primary.withValues(alpha: 0.18), 1.0, 0.0, 2.0),
      (TransAudioColors.primaryContainer.withValues(alpha: 0.38), 1.5, 1.3, 2.5),
      (TransAudioColors.primary, 2.0, 2.4, 3.0),
    ];

    for (final (color, freq, offset, stroke) in layers) {
      final path = Path();
      final midY = size.height * 0.52;
      for (var x = 0.0; x <= size.width; x += 3) {
        final t = x / size.width;
        final envelope = math.sin(t * math.pi);
        final y =
            midY +
            math.sin((t * math.pi * 2 * freq) + phase + offset) *
                (size.height * 0.24 * amplitude) *
                envelope;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AcousticRibbonPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.amplitude != amplitude;
}
