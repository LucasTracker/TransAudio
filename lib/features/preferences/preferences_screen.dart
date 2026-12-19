import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/features/onboarding/onboarding_profile_screen.dart';
import 'package:transaudio/services/service_providers.dart';

/// Concept: Split Sheet Preferences (`/preferences`).
class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key, this.onPickAvatar});

  final Future<String?> Function()? onPickAvatar;

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  late TextEditingController _keyController;
  late TranscriptionMode _mode;
  bool _obscure = true;
  bool _saving = false;
  String? _initialKey;

  @override
  void initState() {
    super.initState();
    final config = ref.read(appConfigProvider);
    _initialKey = config.apiKey ?? '';
    _keyController = TextEditingController(text: _initialKey);
    _mode = config.transcriptionMode;
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _quickChangeAvatar() async {
    try {
      String? pickedPath;
      if (widget.onPickAvatar != null) {
        pickedPath = await widget.onPickAvatar!();
      } else {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 512,
          imageQuality: 85,
        );
        pickedPath = picked?.path;
      }
      if (pickedPath == null || !mounted) return;
      final current =
          ref.read(appConfigProvider).profile ??
          const UserProfile(fullName: 'TransAudio User');
      await ref
          .read(appConfigProvider.notifier)
          .saveProfile(current.copyWith(avatarPath: pickedPath));
    } catch (_) {
      // Ignore canceled picker.
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _saving = true);
    try {
      final configNotifier = ref.read(appConfigProvider.notifier);
      final enteredKey = _keyController.text.trim();
      final keyChanged = enteredKey != (_initialKey ?? '').trim();

      if (keyChanged && enteredKey.isNotEmpty) {
        final validation = await ref
            .read(geminiKeyValidatorProvider)
            .validate(enteredKey, isOnboarding: false);
        if (!mounted) return;
        if (!validation.isValid) {
          ref
              .read(lastErrorProvider.notifier)
              .setError(
                validation.error ??
                    const AppError(
                      code: AppErrorCode.e1InvalidKey,
                      diagnostic: 'HTTP 401 · API_KEY_INVALID',
                    ),
              );
          context.push(AppRoutes.error(AppErrorCode.e1InvalidKey));
          return;
        }
        await configNotifier.saveApiKey(enteredKey);
        _initialKey = enteredKey;
      }

      await configNotifier.setTranscriptionMode(_mode);
      if (!mounted) return;
      context.go(AppRoutes.preferencesSaved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteKey() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: TransAudioColors.background,
        title: Text(
          'Remove Gemini API Key?',
          style: TransAudioTypography.title(fontSize: 18),
        ),
        content: Text(
          'Your key will be deleted from encrypted local storage. You can add a new key or switch to Demo Mode anytime.',
          style: TransAudioTypography.bodyMd(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: TransAudioTypography.labelLg(
                color: TransAudioColors.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(
            key: const Key('confirm_delete_key_btn'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete Key',
              style: TransAudioTypography.labelLg(
                color: TransAudioColors.error,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await ref.read(appConfigProvider.notifier).deleteApiKey();
    if (!mounted) return;
    context.go(AppRoutes.keyRemoved);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final profile =
        config.profile ?? const UserProfile(fullName: 'Portfolio Reviewer');

    return Scaffold(
      backgroundColor: TransAudioColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Full-bleed tinted profile band
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  decoration: const BoxDecoration(
                    color: TransAudioColors.surfaceContainerLow,
                    border: Border(
                      bottom: BorderSide(
                        color: TransAudioColors.outlineVariant,
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          EditorialCircleIconButton(
                            key: const Key('prefs_back_btn'),
                            icon: Icons.arrow_back,
                            tooltip: 'Back',
                            onPressed: () => context.go(AppRoutes.canvas),
                          ),
                          Text(
                            'Preferences',
                            style: TransAudioTypography.title(fontSize: 15),
                          ),
                          const SizedBox(width: 38),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ProfileAvatarCircle(
                            initials: profile.initials,
                            avatarPath: profile.avatarPath,
                            radius: 38,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: InkWell(
                              key: const Key('prefs_avatar_btn'),
                              onTap: _quickChangeAvatar,
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: TransAudioColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: TransAudioColors.surfaceContainerLow,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 14,
                                  color: TransAudioColors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            profile.fullName,
                            key: const Key('prefs_profile_name'),
                            style: TransAudioTypography.headline(fontSize: 24),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            key: const Key('prefs_edit_profile_btn'),
                            tooltip: 'Edit display name',
                            onPressed: () => context.push(AppRoutes.editProfile),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: TransAudioColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Swiss Tabular Ledger
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Key Status',
                              style: TransAudioTypography.labelSm(
                                color: TransAudioColors.onSurfaceVariant,
                              ),
                            ),
                            EditorialStepPill(
                              key: const Key('prefs_key_status_pill'),
                              label: config.keyStatus.label.toUpperCase(),
                              dotColor: config.hasApiKey
                                  ? TransAudioColors.primary
                                  : (config.isDemoMode
                                        ? TransAudioColors.secondary
                                        : TransAudioColors.error),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Divider(),
                        const SizedBox(height: 18),
                        if (config.isDemoMode && !config.hasApiKey) ...[
                          HairlineCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Running in Demo Mode. Connect your personal Gemini key to transcribe live speech or custom files.',
                                    style: TransAudioTypography.bodyMd(
                                      color: TransAudioColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                TextButton(
                                  key: const Key('prefs_add_key_from_demo_btn'),
                                  onPressed: () =>
                                      context.push(AppRoutes.addKey),
                                  child: Text(
                                    'Add Key',
                                    style: TransAudioTypography.labelSm(
                                      color: TransAudioColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Text(
                            'Gemini API Key',
                            style: TransAudioTypography.labelSm(
                              color: TransAudioColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('prefs_key_field'),
                            controller: _keyController,
                            obscureText: _obscure,
                            autocorrect: false,
                            enableSuggestions: false,
                            style: TransAudioTypography.mono(
                              color: TransAudioColors.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Paste Gemini key',
                              suffixIcon: IconButton(
                                tooltip: 'Toggle key visibility',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Text(
                          'Audio Engine · Gemini 3.5 Transcribe',
                          style: TransAudioTypography.labelSm(
                            color: TransAudioColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<TranscriptionMode>(
                          key: const Key('prefs_mode_dropdown'),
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
                          onChanged: (val) {
                            if (val != null) setState(() => _mode = val);
                          },
                        ),
                        const SizedBox(height: 6),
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
                // Bottom sticky action bar
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
                  decoration: const BoxDecoration(
                    color: TransAudioColors.background,
                    border: Border(
                      top: BorderSide(color: TransAudioColors.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (config.hasApiKey) ...[
                        CobaltSecondaryButton(
                          key: const Key('prefs_delete_key_btn'),
                          label: 'Delete Key',
                          fullWidth: false,
                          foregroundColor: TransAudioColors.error,
                          borderColor: TransAudioColors.errorContainer,
                          onPressed: _saving ? null : _deleteKey,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: CobaltPrimaryButton(
                          key: const Key('prefs_save_btn'),
                          label: 'Save Changes',
                          isLoading: _saving,
                          onPressed: _saveChanges,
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

/// 5b. Preferences Saved (`/preferences/saved`).
class PreferencesSavedScreen extends ConsumerWidget {
  const PreferencesSavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appConfigProvider).transcriptionMode;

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
                Icons.check_rounded,
                size: 40,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Preferences ',
            accent: 'saved',
            suffix: '.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Gemini 3.5 Transcribe is now set to ${mode.displayName}.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('prefs_saved_done_btn'),
            label: 'Back to Voice Canvas',
            trailingIcon: Icons.arrow_forward,
            onPressed: () => context.go(AppRoutes.canvas),
          ),
        ],
      ),
    );
  }
}
