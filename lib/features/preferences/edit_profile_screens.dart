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

/// 6. Edit Profile (`/profile/edit`).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, this.onPickAvatar});

  final Future<String?> Function()? onPickAvatar;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameController;
  String? _avatarPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(appConfigProvider).profile;
    _nameController = TextEditingController(text: profile?.fullName ?? '');
    _avatarPath = profile?.avatarPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      if (widget.onPickAvatar != null) {
        final p = await widget.onPickAvatar!();
        if (p != null && mounted) setState(() => _avatarPath = p);
        return;
      }
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        imageQuality: 85,
      );
      if (picked != null && mounted) setState(() => _avatarPath = picked.path);
    } catch (_) {}
  }

  Future<void> _save() async {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            const AppError(
              code: AppErrorCode.e6ProfileUpdateFailed,
              diagnostic: 'VALIDATION_ERROR · EMPTY_DISPLAY_NAME',
              detail: 'Display name cannot be blank. Your previous profile was preserved.',
            ),
          );
      context.push(AppRoutes.error(AppErrorCode.e6ProfileUpdateFailed));
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(appConfigProvider.notifier)
          .saveProfile(UserProfile(fullName: trimmed, avatarPath: _avatarPath));
      if (!mounted) return;
      context.go(AppRoutes.profileSaved);
    } catch (e) {
      if (!mounted) return;
      ref
          .read(lastErrorProvider.notifier)
          .setError(
            AppError(
              code: AppErrorCode.e6ProfileUpdateFailed,
              diagnostic: 'STORAGE_ERROR · ${e.runtimeType}',
              detail: 'Could not save your profile update. Please try again.',
            ),
          );
      context.push(AppRoutes.error(AppErrorCode.e6ProfileUpdateFailed));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = UserProfile(
      fullName: _nameController.text.isEmpty ? 'TA' : _nameController.text,
    ).initials;

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EditorialCircleIconButton(
                icon: Icons.arrow_back,
                tooltip: 'Back to preferences',
                onPressed: () => context.go(AppRoutes.preferences),
              ),
              Text(
                'EDIT PROFILE',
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
            prefix: 'Update your ',
            accent: 'profile',
            suffix: '.',
          ),
          const SizedBox(height: TransAudioSpacing.xl),
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ProfileAvatarCircle(
                  initials: initials,
                  avatarPath: _avatarPath,
                  radius: 46,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: InkWell(
                    onTap: _pickAvatar,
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
          const SizedBox(height: 8),
          TextField(
            key: const Key('edit_profile_name_field'),
            controller: _nameController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Enter display name'),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('edit_profile_save_btn'),
            label: 'Save Profile',
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

/// 6b. Profile Saved (`/profile/saved`).
class ProfileSavedScreen extends StatelessWidget {
  const ProfileSavedScreen({super.key});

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
                Icons.check_rounded,
                size: 40,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'Profile ',
            accent: 'saved',
            suffix: '.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Your display name and local photo have been updated on this device.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('profile_saved_back_btn'),
            label: 'Back to Preferences',
            trailingIcon: Icons.arrow_forward,
            onPressed: () => context.go(AppRoutes.preferences),
          ),
        ],
      ),
    );
  }
}
