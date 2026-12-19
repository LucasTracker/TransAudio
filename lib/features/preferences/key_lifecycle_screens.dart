import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/services/service_providers.dart';

/// 5c. API Key Removed (`/preferences/key-removed`).
class ApiKeyRemovedScreen extends ConsumerWidget {
  const ApiKeyRemovedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TransAudioColors.surfaceContainerLow,
                border: Border.all(
                  color: TransAudioColors.outlineVariant,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.key_off_outlined,
                size: 38,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'API key ',
            accent: 'removed',
            suffix: '.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Your Gemini key has been wiped from this device. Add a new key to transcribe your own recordings, or try Demo Mode.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('key_removed_add_new_btn'),
            label: 'Add New Key',
            trailingIcon: Icons.arrow_forward,
            onPressed: () => context.go(AppRoutes.addKey),
          ),
          const SizedBox(height: 12),
          CobaltSecondaryButton(
            key: const Key('key_removed_try_demo_btn'),
            label: 'Try Demo without a key',
            foregroundColor: TransAudioColors.primary,
            onPressed: () async {
              await ref
                  .read(appConfigProvider.notifier)
                  .enableDemoMode(markOnboardingComplete: true);
              if (context.mounted) context.go(AppRoutes.canvas);
            },
          ),
        ],
      ),
    );
  }
}

/// 5d. Add New Key (`/preferences/add-key`).
class AddNewKeyScreen extends ConsumerStatefulWidget {
  const AddNewKeyScreen({super.key});

  @override
  ConsumerState<AddNewKeyScreen> createState() => _AddNewKeyScreenState();
}

class _AddNewKeyScreenState extends ConsumerState<AddNewKeyScreen> {
  final _keyController = TextEditingController();
  bool _obscure = true;
  bool _validating = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _submitKey() async {
    setState(() => _validating = true);
    try {
      final result = await ref
          .read(geminiKeyValidatorProvider)
          .validate(_keyController.text, isOnboarding: false);
      if (!mounted) return;

      if (!result.isValid) {
        ref
            .read(lastErrorProvider.notifier)
            .setError(
              result.error ??
                  const AppError(
                    code: AppErrorCode.e1InvalidKey,
                    diagnostic: 'HTTP 401 · API_KEY_INVALID',
                  ),
            );
        context.push(AppRoutes.error(AppErrorCode.e1InvalidKey));
        return;
      }

      await ref
          .read(appConfigProvider.notifier)
          .saveApiKey(_keyController.text.trim());
      if (!mounted) return;
      context.go(AppRoutes.keyRestored);
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                icon: Icons.arrow_back,
                tooltip: 'Back',
                onPressed: () {
                  if (config.hasWorkspaceAccess) {
                    context.go(AppRoutes.preferences);
                  } else {
                    context.go(AppRoutes.keyRemoved);
                  }
                },
              ),
              Text(
                'ADD NEW KEY',
                style: TransAudioTypography.labelSm(
                  color: TransAudioColors.primary,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(width: 38),
            ],
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Connect a new ',
            accent: 'Gemini',
            suffix: ' key.',
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Your key is verified directly with Gemini 3.5 Transcribe and stored locally in encrypted storage.',
            style: TransAudioTypography.bodyMd(),
          ),
          const SizedBox(height: TransAudioSpacing.xl),
          Text(
            'Gemini API Key',
            style: TransAudioTypography.labelSm(
              color: TransAudioColors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('add_new_key_field'),
            controller: _keyController,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            style: TransAudioTypography.mono(
              color: TransAudioColors.onSurface,
            ),
            decoration: InputDecoration(
              hintText: 'AIzaSy...',
              prefixIcon: const Icon(Icons.key_outlined, size: 18),
              suffixIcon: IconButton(
                tooltip: 'Toggle key visibility',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
            ),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('add_new_key_save_btn'),
            label: 'Save API Key',
            trailingIcon: Icons.arrow_forward,
            isLoading: _validating,
            onPressed: _submitKey,
          ),
        ],
      ),
    );
  }
}

/// 5e. API Key Restored (`/preferences/key-restored`).
class ApiKeyRestoredScreen extends StatelessWidget {
  const ApiKeyRestoredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TransAudioColors.surfaceContainerLow,
                border: Border.all(color: TransAudioColors.primary, width: 2),
              ),
              child: const Icon(
                Icons.vpn_key_outlined,
                size: 38,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'API key ',
            accent: 'restored',
            suffix: '.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Gemini 3.5 Transcribe is connected and ready for live capture and file uploads.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('key_restored_canvas_btn'),
            label: 'Back to Voice Canvas',
            trailingIcon: Icons.arrow_forward,
            onPressed: () => context.go(AppRoutes.canvas),
          ),
        ],
      ),
    );
  }
}
