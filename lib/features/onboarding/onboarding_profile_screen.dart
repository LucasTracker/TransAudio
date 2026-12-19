import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:transaudio/core/models/transaudio_models.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// 1b. Welcome & Profile Setup (`/onboarding/profile`).
class OnboardingProfileScreen extends ConsumerStatefulWidget {
  const OnboardingProfileScreen({super.key, this.onPickAvatar});

  final Future<String?> Function()? onPickAvatar;

  @override
  ConsumerState<OnboardingProfileScreen> createState() =>
      _OnboardingProfileScreenState();
}

class _OnboardingProfileScreenState
    extends ConsumerState<OnboardingProfileScreen> {
  late final TextEditingController _nameController;
  String? _avatarPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(appConfigProvider).profile;
    _nameController = TextEditingController(text: existing?.fullName ?? '');
    _avatarPath = existing?.avatarPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      if (widget.onPickAvatar != null) {
        final path = await widget.onPickAvatar!();
        if (path != null && mounted) {
          setState(() => _avatarPath = path);
        }
        return;
      }
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() => _avatarPath = picked.path);
      }
    } catch (_) {
      // Ignore canceled picker or unsupported platform error.
    }
  }

  Future<void> _submit() async {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            const AppError(
              code: AppErrorCode.e7OnboardingProfileError,
              diagnostic: 'VALIDATION_ERROR · EMPTY_NAME',
              detail:
                  'Please enter your display name to personalize your local workspace.',
            ),
          );
      context.push(AppRoutes.error(AppErrorCode.e7OnboardingProfileError));
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(appConfigProvider.notifier)
          .saveProfile(UserProfile(fullName: trimmed, avatarPath: _avatarPath));
      if (!mounted) return;
      context.go(AppRoutes.onboardingKey);
    } catch (e) {
      if (!mounted) return;
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            AppError(
              code: AppErrorCode.e7OnboardingProfileError,
              diagnostic: 'STORAGE_ERROR · ${e.runtimeType}',
              detail: 'Could not save your local profile. Please try again.',
            ),
          );
      context.push(AppRoutes.error(AppErrorCode.e7OnboardingProfileError));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewInitials = UserProfile(
      fullName: _nameController.text.isEmpty ? 'TA' : _nameController.text,
    ).initials;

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
                      Text(
                        'TransAudio',
                        style: TransAudioTypography.labelLg(
                          color: TransAudioColors.primary,
                        ),
                      ),
                      const EditorialStepPill(label: 'STEP 1 OF 3'),
                    ],
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  const EditorialHeading(
                    prefix: 'First, let’s set up your ',
                    accent: 'profile',
                    suffix: '.',
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  Text(
                    'Add your name and photo. Next, you’ll connect your Gemini API key.',
                    style: TransAudioTypography.bodyMd(),
                  ),
                  const SizedBox(height: TransAudioSpacing.xl),
                  Center(
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileAvatarCircle(
                              avatarPath: _avatarPath,
                              initials: previewInitials,
                              radius: 48,
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Semantics(
                                button: true,
                                label: 'Upload profile photo',
                                child: InkWell(
                                  onTap: _pickPhoto,
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: TransAudioColors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: TransAudioColors.background,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 16,
                                      color: TransAudioColors.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: TransAudioSpacing.sm),
                        Text(
                          'Tap camera to upload your photo',
                          style: TransAudioTypography.labelSm(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TransAudioSpacing.xl),
                  Text(
                    'Full Name',
                    style: TransAudioTypography.labelSm(
                      color: TransAudioColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  TextField(
                    key: const Key('onboarding_name_field'),
                    controller: _nameController,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      hintText: 'Enter your full name',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          CobaltPrimaryButton(
            key: const Key('onboarding_profile_next'),
            label: 'Next',
            trailingIcon: Icons.arrow_forward,
            isLoading: _saving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

/// Shared circular local profile avatar with initials fallback.
class ProfileAvatarCircle extends StatelessWidget {
  const ProfileAvatarCircle({
    super.key,
    required this.initials,
    this.avatarPath,
    this.radius = 28,
  });

  final String initials;
  final String? avatarPath;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final hasFile =
        avatarPath != null &&
        avatarPath!.isNotEmpty &&
        File(avatarPath!).existsSync();

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: TransAudioColors.surfaceContainerLow,
        border: Border.all(color: TransAudioColors.outlineVariant, width: 1.5),
        image: hasFile
            ? DecorationImage(
                image: FileImage(File(avatarPath!)),
                fit: BoxFit.cover,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: hasFile
          ? null
          : Text(
              initials,
              style: TransAudioTypography.title(
                fontSize: radius * 0.52,
                color: TransAudioColors.primary,
              ),
            ),
    );
  }
}
