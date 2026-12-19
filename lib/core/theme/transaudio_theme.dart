import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// TransAudio — Cobalt Minimalist design tokens extracted from Stitch.
abstract final class TransAudioColors {
  static const Color primary = Color(0xFF0047C1);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFF155EEF);
  static const Color onPrimaryContainer = Color(0xFFFFFFFF);

  static const Color secondary = Color(0xFF475C9A);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFDBE1FF);
  static const Color onSecondaryContainer = Color(0xFF142C69);

  static const Color background = Color(0xFFFFFFFF);
  static const Color onBackground = Color(0xFF191B24);
  static const Color surface = Color(0xFFFAF8FF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF2F3FF);
  static const Color surfaceContainer = Color(0xFFEDEDF9);
  static const Color surfaceContainerHigh = Color(0xFFE7E7F3);

  static const Color onSurface = Color(0xFF191B24);
  static const Color onSurfaceVariant = Color(0xFF434655);
  static const Color outline = Color(0xFF737687);
  static const Color outlineVariant = Color(0xFFDFE1F4);

  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);
}

abstract final class TransAudioSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 40;
  static const double pageMargin = 28;
}

abstract final class TransAudioRadius {
  static const double sm = 6;
  static const double base = 10;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 9999;
}

abstract final class TransAudioMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 260);
  static const Duration logoReveal = Duration(milliseconds: 700);
  static const Curve standardCurve = Curves.easeOut;
  static const Curve enterCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve revealCurve = Cubic(0.16, 1.0, 0.3, 1.0);
}

/// Editorial typography trio: Instrument Serif, Plus Jakarta Sans, IBM Plex Mono.
abstract final class TransAudioTypography {
  static TextStyle display({
    double fontSize = 38,
    double height = 42 / 38,
    Color color = TransAudioColors.onSurface,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    return GoogleFonts.instrumentSerif(
      fontSize: fontSize,
      height: height,
      fontWeight: FontWeight.w400,
      fontStyle: fontStyle,
      letterSpacing: -0.02 * fontSize,
      color: color,
    );
  }

  static TextStyle displayAccent({
    double fontSize = 38,
    double height = 42 / 38,
  }) {
    return display(
      fontSize: fontSize,
      height: height,
      color: TransAudioColors.primary,
      fontStyle: FontStyle.italic,
    );
  }

  static TextStyle headline({
    double fontSize = 26,
    double height = 32 / 26,
    Color color = TransAudioColors.onSurface,
  }) {
    return GoogleFonts.instrumentSerif(
      fontSize: fontSize,
      height: height,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.25,
      color: color,
    );
  }

  static TextStyle title({
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w600,
    Color color = TransAudioColors.onSurface,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      height: 22 / fontSize,
      fontWeight: fontWeight,
      color: color,
    );
  }

  static TextStyle bodyLg({Color color = TransAudioColors.onSurface}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 16,
      height: 26 / 16,
      fontWeight: FontWeight.w400,
      color: color,
    );
  }

  static TextStyle bodyMd({Color color = TransAudioColors.onSurfaceVariant}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 14,
      height: 22 / 14,
      fontWeight: FontWeight.w400,
      color: color,
    );
  }

  static TextStyle labelLg({Color color = TransAudioColors.onSurface}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: color,
    );
  }

  static TextStyle labelSm({
    Color color = TransAudioColors.onSurfaceVariant,
    double letterSpacing = 0.2,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w600,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle mono({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color color = TransAudioColors.primary,
  }) {
    return GoogleFonts.ibmPlexMono(
      fontSize: fontSize,
      height: 18 / fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

abstract final class TransAudioTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: TransAudioColors.primary,
      onPrimary: TransAudioColors.onPrimary,
      primaryContainer: TransAudioColors.primaryContainer,
      onPrimaryContainer: TransAudioColors.onPrimaryContainer,
      secondary: TransAudioColors.secondary,
      onSecondary: TransAudioColors.onSecondary,
      secondaryContainer: TransAudioColors.secondaryContainer,
      onSecondaryContainer: TransAudioColors.onSecondaryContainer,
      error: TransAudioColors.error,
      onError: TransAudioColors.onError,
      errorContainer: TransAudioColors.errorContainer,
      onErrorContainer: TransAudioColors.onErrorContainer,
      surface: TransAudioColors.surface,
      onSurface: TransAudioColors.onSurface,
      onSurfaceVariant: TransAudioColors.onSurfaceVariant,
      outline: TransAudioColors.outline,
      outlineVariant: TransAudioColors.outlineVariant,
      surfaceContainerLowest: TransAudioColors.surfaceContainerLowest,
      surfaceContainerLow: TransAudioColors.surfaceContainerLow,
      surfaceContainer: TransAudioColors.surfaceContainer,
      surfaceContainerHigh: TransAudioColors.surfaceContainerHigh,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: TransAudioColors.background,
      textTheme: TextTheme(
        displayLarge: TransAudioTypography.display(),
        headlineMedium: TransAudioTypography.headline(),
        titleMedium: TransAudioTypography.title(),
        bodyLarge: TransAudioTypography.bodyLg(),
        bodyMedium: TransAudioTypography.bodyMd(),
        labelLarge: TransAudioTypography.labelLg(),
        labelSmall: TransAudioTypography.labelSm(),
      ),
      dividerTheme: const DividerThemeData(
        color: TransAudioColors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TransAudioColors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TransAudioSpacing.md,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TransAudioRadius.md),
          borderSide: const BorderSide(color: TransAudioColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TransAudioRadius.md),
          borderSide: const BorderSide(color: TransAudioColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TransAudioRadius.md),
          borderSide: const BorderSide(
            color: TransAudioColors.primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TransAudioRadius.md),
          borderSide: const BorderSide(color: TransAudioColors.error),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: TransAudioColors.onSurface,
        contentTextStyle: TransAudioTypography.bodyMd(
          color: TransAudioColors.onPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TransAudioRadius.md),
        ),
      ),
    );
  }
}
