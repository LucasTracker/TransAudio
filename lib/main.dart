import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:transaudio/app.dart';
import 'package:transaudio/core/providers/app_providers.dart';
import 'package:transaudio/core/router/app_router.dart';
import 'package:transaudio/core/theme/transaudio_theme.dart';
import 'package:transaudio/services/audio/audio_player_service.dart';
import 'package:transaudio/services/audio/transaudio_background_handler.dart';
import 'package:transaudio/services/service_providers.dart';

Future<Uri?> _prepareMediaArtworkUri() async {
  try {
    final tempDir = await getTemporaryDirectory();
    final artFile = File(p.join(tempDir.path, 'transaudio_player_art.png'));
    if (!await artFile.exists()) {
      final bytes = await rootBundle.load(
        'assets/media/transaudio_player_art.png',
      );
      await artFile.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    }
    return Uri.file(artFile.path);
  } catch (_) {
    return null;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  AudioPlayerContract? backgroundPlayer;
  Stream<bool>? notificationClicks;
  try {
    final artUri = await _prepareMediaArtworkUri();
    final handler = await AudioService.init<TransAudioHandler>(
      builder: () => TransAudioHandler(defaultArtUri: artUri),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.transaudio.transaudio.channel.audio',
        androidNotificationChannelName: 'TransAudio Playback',
        androidNotificationChannelDescription:
            'Background song playback and live transcription controls',
        androidNotificationIcon: 'drawable/ic_stat_transaudio',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidShowNotificationBadge: false,
        rewindInterval: Duration(seconds: 10),
        fastForwardInterval: Duration(seconds: 10),
        notificationColor: TransAudioColors.primary,
      ),
    );
    backgroundPlayer = BackgroundAudioPlayerService(handler);
    notificationClicks = AudioService.notificationClicked;
  } catch (_) {
    // Graceful fallback if AudioService cannot initialize on this platform.
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        screenRegistryProvider.overrideWithValue(
          buildProductionScreenRegistry(),
        ),
        if (backgroundPlayer != null)
          audioPlayerProvider.overrideWithValue(backgroundPlayer),
        if (notificationClicks != null)
          notificationClickStreamProvider.overrideWithValue(notificationClicks),
      ],
      child: const TransAudioApp(),
    ),
  );
}
