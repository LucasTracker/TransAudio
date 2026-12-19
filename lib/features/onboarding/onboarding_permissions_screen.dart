import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_routes.dart';
import 'package:transaudio/core/theme/editorial_widgets.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';

/// Abstraction over OS permission prompts for clean widget tests.
abstract interface class PermissionBridge {
  Future<bool> requestMicrophone();
  Future<bool> hasMicrophone();
  Future<bool> requestAudioFiles();
  Future<bool> requestNotifications();
  Future<void> openSettings();
}

class DevicePermissionBridge implements PermissionBridge {
  @override
  Future<bool> requestMicrophone() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  @override
  Future<bool> hasMicrophone() async {
    final status = await Permission.microphone.status;
    return status.isGranted;
  }

  @override
  Future<bool> requestAudioFiles() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // iOS Document Picker handles file access without global storage prompt.
      return true;
    }
    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted) return true;
    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted;
  }

  @override
  Future<bool> requestNotifications() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    try {
      final status = await Permission.notification.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}

final permissionBridgeProvider = Provider<PermissionBridge>((ref) {
  return DevicePermissionBridge();
});

/// 1d. Onboarding: Permissions (`/onboarding/permissions`).
class OnboardingPermissionsScreen extends ConsumerStatefulWidget {
  const OnboardingPermissionsScreen({super.key});

  @override
  ConsumerState<OnboardingPermissionsScreen> createState() =>
      _OnboardingPermissionsScreenState();
}

class _OnboardingPermissionsScreenState
    extends ConsumerState<OnboardingPermissionsScreen> {
  bool _micAllowed = false;
  bool _folderAllowed = false;
  bool _notificationsAllowed = false;

  int get _grantedCount =>
      (_micAllowed ? 1 : 0) +
      (_folderAllowed ? 1 : 0) +
      (_notificationsAllowed ? 1 : 0);

  Future<void> _requestMic() async {
    final granted = await ref
        .read(permissionBridgeProvider)
        .requestMicrophone();
    if (mounted) setState(() => _micAllowed = granted);
  }

  Future<void> _requestFiles() async {
    final granted = await ref
        .read(permissionBridgeProvider)
        .requestAudioFiles();
    if (mounted) setState(() => _folderAllowed = granted);
  }

  Future<void> _requestNotifications() async {
    final granted = await ref
        .read(permissionBridgeProvider)
        .requestNotifications();
    if (mounted) setState(() => _notificationsAllowed = granted);
  }

  Future<void> _finish() async {
    await ref.read(appConfigProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(AppRoutes.onboardingComplete);
  }

  @override
  Widget build(BuildContext context) {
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
                        tooltip: 'Back to Gemini key setup',
                        onPressed: () => context.go(AppRoutes.onboardingKey),
                      ),
                      const EditorialStepPill(label: 'STEP 3 OF 3'),
                    ],
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  const EditorialHeading(
                    prefix: 'Allow access for ',
                    accent: 'audio',
                    suffix: '.',
                  ),
                  const SizedBox(height: TransAudioSpacing.sm),
                  Text(
                    'Grant microphone, file folder, and notification access for recording, importing, and background playback.',
                    style: TransAudioTypography.bodyMd(),
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  _PermissionCard(
                    key: const Key('perm_mic_card'),
                    icon: Icons.mic_none_outlined,
                    title: 'Microphone',
                    subtitle: 'Live audio recording',
                    allowed: _micAllowed,
                    onTap: _requestMic,
                  ),
                  const SizedBox(height: 12),
                  _PermissionCard(
                    key: const Key('perm_folder_card'),
                    icon: Icons.folder_open_outlined,
                    title: 'File Folder',
                    subtitle: 'Import audio files',
                    allowed: _folderAllowed,
                    onTap: _requestFiles,
                  ),
                  const SizedBox(height: 12),
                  _PermissionCard(
                    key: const Key('perm_notifications_card'),
                    icon: Icons.notifications_outlined,
                    title: 'Notifications',
                    subtitle: 'Background player & lyrics',
                    allowed: _notificationsAllowed,
                    onTap: _requestNotifications,
                  ),
                  const SizedBox(height: TransAudioSpacing.lg),
                  Center(
                    child: Text(
                      '$_grantedCount OF 3 PERMISSIONS GRANTED',
                      key: const Key('perm_counter_text'),
                      style: TransAudioTypography.mono(
                        fontSize: 11,
                        color: _grantedCount == 3
                            ? TransAudioColors.primary
                            : TransAudioColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.md),
          CobaltPrimaryButton(
            key: const Key('onboarding_finish_setup'),
            label: 'Finish Setup',
            trailingIcon: Icons.arrow_forward,
            onPressed: _finish,
          ),
          const SizedBox(height: 12),
          CobaltSecondaryButton(
            key: const Key('onboarding_skip_permissions'),
            label: 'Skip for now',
            foregroundColor: TransAudioColors.onSurfaceVariant,
            onPressed: _finish,
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.allowed,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool allowed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HairlineCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: TransAudioColors.background,
              border: Border.all(color: TransAudioColors.outlineVariant),
            ),
            child: Icon(icon, color: TransAudioColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TransAudioTypography.title(fontSize: 14)),
                Text(
                  subtitle,
                  style: TransAudioTypography.bodyMd(
                    color: TransAudioColors.onSurfaceVariant,
                  ).copyWith(fontSize: 12, height: 16 / 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(TransAudioRadius.full),
            child: AnimatedContainer(
              duration: TransAudioMotion.stateChange,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: allowed
                    ? TransAudioColors.primary
                    : TransAudioColors.background,
                borderRadius: BorderRadius.circular(TransAudioRadius.full),
                border: Border.all(color: TransAudioColors.primary),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (allowed) ...[
                    const Icon(
                      Icons.check,
                      size: 14,
                      color: TransAudioColors.onPrimary,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    allowed ? 'Allowed' : 'Allow',
                    style: TransAudioTypography.labelSm(
                      color: allowed
                          ? TransAudioColors.onPrimary
                          : TransAudioColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1e. Onboarding Complete (`/onboarding/complete`).
class OnboardingCompleteScreen extends ConsumerWidget {
  const OnboardingCompleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final name = config.profile?.fullName ?? 'there';

    return EditorialScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TransAudioColors.surfaceContainerLow,
                border: Border.all(
                  color: TransAudioColors.primary,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 42,
                color: TransAudioColors.primary,
              ),
            ),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          const EditorialHeading(
            prefix: 'You’re all ',
            accent: 'set',
            suffix: '.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: TransAudioSpacing.sm),
          Text(
            'Welcome, $name. Gemini 3.5 Transcribe is ready for live voice capture and imported recordings.',
            textAlign: TextAlign.center,
            style: TransAudioTypography.bodyMd(),
          ),
          const SizedBox(height: TransAudioSpacing.lg),
          Center(
            child: EditorialStepPill(
              label: 'GEMINI 3.5 TRANSCRIBE · ${config.transcriptionMode.displayName.toUpperCase()}',
              dotColor: TransAudioColors.primary,
            ),
          ),
          const Spacer(),
          CobaltPrimaryButton(
            key: const Key('onboarding_start_transcribing'),
            label: 'Start Transcribing',
            trailingIcon: Icons.arrow_forward,
            onPressed: () => context.go(AppRoutes.canvas),
          ),
        ],
      ),
    );
  }
}
