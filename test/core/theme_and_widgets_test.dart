import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('TransAudioTheme and Editorial UI Primitives', () {
    testWidgets('applies Cobalt Minimalist light color tokens', (tester) async {
      late ThemeData captured;
      await tester.pumpWidget(
        MaterialApp(
          theme: TransAudioTheme.light(),
          home: Builder(
            builder: (context) {
              captured = Theme.of(context);
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      );

      expect(captured.colorScheme.primary, TransAudioColors.primary);
      expect(captured.scaffoldBackgroundColor, TransAudioColors.background);
      expect(captured.colorScheme.surface, TransAudioColors.surface);
      expect(
        captured.colorScheme.outlineVariant,
        TransAudioColors.outlineVariant,
      );
      expect(captured.colorScheme.error, TransAudioColors.error);
    });

    testWidgets('renders EditorialHeading with Instrument Serif accent', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TransAudioTheme.light(),
          home: const EditorialScreenShell(
            child: Column(
              children: [
                EditorialHeading(
                  prefix: 'Speak now, or ',
                  accent: 'import',
                  suffix: ' a recording.',
                ),
                EditorialStepPill(label: 'STEP 1 OF 3'),
              ],
            ),
          ),
        ),
      );

      final richText = tester.widget<Text>(find.byType(Text).first);
      final rootSpan = richText.textSpan! as TextSpan;
      expect(rootSpan.style?.fontFamily, contains('InstrumentSerif'));

      final children = rootSpan.children!.cast<TextSpan>();
      final accentSpan = children[1];
      expect(accentSpan.text, 'import');
      expect(accentSpan.style?.color, TransAudioColors.primary);
      expect(accentSpan.style?.fontStyle, FontStyle.italic);

      final pillText = tester.widget<Text>(find.text('STEP 1 OF 3'));
      expect(pillText.style?.fontFamily, contains('IBMPlexMono'));
      expect(pillText.style?.color, TransAudioColors.primary);
    });

    testWidgets('CobaltPrimaryButton invokes callback and disables when loading',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: TransAudioTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                CobaltPrimaryButton(
                  label: 'Transcribe Audio',
                  onPressed: () => tapped = true,
                ),
                const CobaltPrimaryButton(
                  label: 'Busy',
                  onPressed: null,
                  isLoading: true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Transcribe Audio'));
      expect(tapped, isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
