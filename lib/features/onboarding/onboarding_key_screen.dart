import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_profile_screen.dart';
import 'package:transaudio/services/service_providers.dart';

/// 1c. Onboarding: Gemini API Key (`/onboarding/key`).
class OnboardingKeyScreen extends ConsumerStatefulWidget {
  const OnboardingKeyScreen({super.key});

  @override
  ConsumerState<OnboardingKeyScreen> createState() =>
      _OnboardingKeyScreenState();
}

class _OnboardingKeyScreenState extends ConsumerState<OnboardingKeyScreen> {
  final _keyController = TextEditingController();
  bool _obscure = true;
  bool _validating = false;
  late TranscriptionMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = ref.read(appConfigProvider).transcriptionMode;
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _validateAndContinue() async {
    setState(() => _validating = true);
    try {
      final validator = ref.read(geminiKeyValidatorProvider);
      final result = await validator.validate(
        _keyController.text,
        isOnboarding: true,
      );
      if (!mounted) return;

      if (!result.isValid) {
        ref
            .read(lastErrorProvider.notifier)
            .setError(
              result.error ??
                  const AppError(
                    code: AppErrorCode.e8OnboardingKeyError,
                    diagnostic: 'API_KEY_INVALID',
                  ),
            );
        context.push(AppRoutes.error(AppErrorCode.e8OnboardingKeyError));
        return;
      }

      final configNotifier = ref.read(appConfigProvider.notifier);
      await configNotifier.saveApiKey(_keyController.text.trim());
      await configNotifier.setTranscriptionMode(_mode);
      if (!mounted) return;
      context.go(AppRoutes.onboardingPermissions);
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  Future<void> _enterDemoMode() async {
    await ref
        .read(appConfigProvider.notifier)
        .enableDemoMode(markOnboardingComplete: true);
    if (!mounted) return;
    context.go(AppRoutes.canvas);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(appConfigProvider).profile;

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      EditorialCircleIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back to profile setup',
                        onPressed: () =>
                            context.go(AppRoutes.onboardingProfile),
                      ),
                      const EditorialStepPill(label: 'STEP 2 OF 3'),
                    ],
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  const EditorialHeading(
                    prefix: 'Now, connect your ',
                    accent: 'Gemini',
                    suffix: ' key.',
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  Text(
                    'Your key stays private on this device and unlocks Gemini 3.5 Transcribe.',
                    style: TransAudioTypography.bodyMd(),
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  if (profile != null) ...[
                    HairlineCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          ProfileAvatarCircle(
                            initials: profile.initials,
                            avatarPath: profile.avatarPath,
                            radius: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.fullName,
                                  style: TransAudioTypography.title(
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Profile ready',
                                  style: TransAudioTypography.labelSm(
                                    color: TransAudioColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.check_circle,
                            color: TransAudioColors.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: TransAudioSpacing.lg),
                  ],
                  Text(
                    'Gemini API Key',
                    style: TransAudioTypography.labelSm(
                      color: TransAudioColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  TextField(
                    key: const Key('onboarding_key_field'),
                    controller: _keyController,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: TransAudioTypography.mono(
                      color: TransAudioColors.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: 'AIzaSy...',
                      prefixIcon: const Icon(
                        Icons.key_outlined,
                        size: 18,
                        color: TransAudioColors.onSurfaceVariant,
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'Toggle Gemini key visibility',
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: TransAudioColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  Text(
                    'Gemini 3.5 Transcribe Mode',
                    style: TransAudioTypography.labelSm(
                      color: TransAudioColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  DropdownButtonFormField<TranscriptionMode>(
                    key: const Key('onboarding_mode_dropdown'),
                    initialValue: _mode,
                    isExpanded: true,
                    items: TranscriptionMode.values
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(
                              m.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: TransAudioTypography.bodyMd(
                                color: TransAudioColors.onSurface,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _mode = value);
                    },
                  ),
                  const SizedBox(height: TransAudioSpacing.xs),
                  Text(
                    _mode.description,
                    style: TransAudioTypography.labelSm(
                      color: TransAudioColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          CobaltPrimaryButton(
            key: const Key('onboarding_key_next'),
            label: 'Next',
            trailingIcon: Icons.arrow_forward,
            isLoading: _validating,
            onPressed: _validateAndContinue,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          TextButton(
            key: const Key('try_demo_button'),
            onPressed: _validating ? null : _enterDemoMode,
            child: Text(
              'Try Demo without a key',
              style: TransAudioTypography.labelLg(
                color: TransAudioColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
