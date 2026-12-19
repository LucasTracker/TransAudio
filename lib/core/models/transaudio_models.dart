import 'package:flutter/foundation.dart';

/// Helper formatting durations in tabular MM:SS format.
extension DurationMmSs on Duration {
  String toMmSs() {
    final totalSeconds = inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

/// Supported Gemini 3.5 Transcribe output modes.
enum TranscriptionMode {
  verbatim,
  smart;

  String get displayName => switch (this) {
    TranscriptionMode.verbatim => 'Verbatim (Timestamps)',
    TranscriptionMode.smart => 'Smart Clean',
  };

  String get description => switch (this) {
    TranscriptionMode.verbatim =>
      'Word-level MM:SS timestamps for tap-to-scrub playback',
    TranscriptionMode.smart =>
      'Cleaned prose with filler removal and smart formatting',
  };

  Duration get maxAudioDuration => switch (this) {
    TranscriptionMode.verbatim => const Duration(minutes: 30),
    TranscriptionMode.smart => const Duration(minutes: 60),
  };

  static TranscriptionMode fromStorage(String? value) {
    return switch (value) {
      'smart' => TranscriptionMode.smart,
      _ => TranscriptionMode.verbatim,
    };
  }
}

/// High-level API credential state surfaced in Preferences and guards.
enum KeyStatus {
  active,
  removed,
  demoMode;

  String get label => switch (this) {
    KeyStatus.active => 'Active',
    KeyStatus.removed => 'Removed',
    KeyStatus.demoMode => 'Demo Mode',
  };
}

@immutable
class UserProfile {
  const UserProfile({required this.fullName, this.avatarPath});

  final String fullName;
  final String? avatarPath;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'TA';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? fullName,
    String? avatarPath,
    bool clearAvatar = false,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.fullName == fullName &&
      other.avatarPath == avatarPath;

  @override
  int get hashCode => Object.hash(fullName, avatarPath);
}

/// Distinguishes imported audio files (songs/recordings) from live mic captures.
enum TranscriptSourceKind {
  song,
  voice;

  String get badgeLabel => switch (this) {
    TranscriptSourceKind.song => 'SONG',
    TranscriptSourceKind.voice => 'VOICE',
  };

  static TranscriptSourceKind fromStorage(String? value) {
    return switch (value) {
      'voice' => TranscriptSourceKind.voice,
      _ => TranscriptSourceKind.song,
    };
  }
}

@immutable
class TranscriptSegment {
  const TranscriptSegment({
    required this.startTime,
    required this.text,
    this.endTime,
  });

  final Duration startTime;
  final Duration? endTime;
  final String text;

  String get formattedTimestamp => startTime.toMmSs();

  Map<String, dynamic> toJson() => {
    'startMs': startTime.inMilliseconds,
    if (endTime != null) 'endMs': endTime!.inMilliseconds,
    'text': text,
  };

  factory TranscriptSegment.fromJson(Map<String, dynamic> json) {
    return TranscriptSegment(
      startTime: Duration(milliseconds: (json['startMs'] as num?)?.toInt() ?? 0),
      endTime: json['endMs'] != null
          ? Duration(milliseconds: (json['endMs'] as num).toInt())
          : null,
      text: json['text'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TranscriptSegment &&
      other.startTime == startTime &&
      other.endTime == endTime &&
      other.text == text;

  @override
  int get hashCode => Object.hash(startTime, endTime, text);
}

@immutable
class TranscriptSession {
  const TranscriptSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.duration,
    required this.mode,
    required this.segments,
    this.sourceKind = TranscriptSourceKind.song,
    this.audioFilePath,
    this.isAssetAudio = false,
    this.isDemo = false,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final Duration duration;
  final TranscriptionMode mode;
  final List<TranscriptSegment> segments;
  final TranscriptSourceKind sourceKind;
  final String? audioFilePath;
  final bool isAssetAudio;
  final bool isDemo;

  bool get hasTimestamps => mode == TranscriptionMode.verbatim;

  String get fullCopyText {
    if (mode == TranscriptionMode.verbatim) {
      return segments
          .map((s) => '[${s.formattedTimestamp}] ${s.text.trim()}')
          .join('\n\n');
    }
    return segments.map((s) => s.text.trim()).join('\n\n');
  }

  TranscriptSession copyWith({
    String? title,
    Duration? duration,
    List<TranscriptSegment>? segments,
    TranscriptSourceKind? sourceKind,
    String? audioFilePath,
  }) {
    return TranscriptSession(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      duration: duration ?? this.duration,
      mode: mode,
      segments: segments ?? this.segments,
      sourceKind: sourceKind ?? this.sourceKind,
      audioFilePath: audioFilePath ?? this.audioFilePath,
      isAssetAudio: isAssetAudio,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'durationMs': duration.inMilliseconds,
    'mode': mode.name,
    'sourceKind': sourceKind.name,
    'segments': segments.map((s) => s.toJson()).toList(),
    'audioFilePath': audioFilePath,
    'isAssetAudio': isAssetAudio,
    'isDemo': isDemo,
  };

  factory TranscriptSession.fromJson(Map<String, dynamic> json) {
    final rawSegments = (json['segments'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TranscriptSegment.fromJson)
        .toList();
    return TranscriptSession(
      id: json['id'] as String? ?? 'saved',
      title: json['title'] as String? ?? 'Untitled Recording',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      duration: Duration(
        milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0,
      ),
      mode: TranscriptionMode.fromStorage(json['mode'] as String?),
      sourceKind: TranscriptSourceKind.fromStorage(
        json['sourceKind'] as String?,
      ),
      segments: rawSegments,
      audioFilePath: json['audioFilePath'] as String?,
      isAssetAudio: json['isAssetAudio'] as bool? ?? false,
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }
}

@immutable
class StagedAudioFile {
  const StagedAudioFile({
    required this.filePath,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    this.duration,
    this.isAssetAudio = false,
    this.isDemo = false,
    this.fromLiveCapture = false,
  });

  final String filePath;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final Duration? duration;
  final bool isAssetAudio;
  final bool isDemo;
  final bool fromLiveCapture;

  String get formattedSize {
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    final kb = (sizeBytes / 1024).clamp(1, 9999);
    return '${kb.toStringAsFixed(0)} KB';
  }

  String get formattedDuration => duration?.toMmSs() ?? 'Ready';

  String get defaultTitle {
    final dotIndex = fileName.lastIndexOf('.');
    final base = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
    final cleaned = base
        .replaceAll(RegExp(r'[-_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Audio Recording';
    return cleaned
        .split(' ')
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }
}

enum AppErrorCode {
  e1InvalidKey('e1'),
  e2MicDenied('e2'),
  e3UnsupportedFile('e3'),
  e4Interrupted('e4'),
  e5NoSpeech('e5'),
  e6ProfileUpdateFailed('e6'),
  e7OnboardingProfileError('e7'),
  e8OnboardingKeyError('e8');

  const AppErrorCode(this.routeParam);

  final String routeParam;

  static AppErrorCode fromRouteParam(String? param) {
    return AppErrorCode.values.firstWhere(
      (e) => e.routeParam == param?.toLowerCase(),
      orElse: () => AppErrorCode.e4Interrupted,
    );
  }
}

@immutable
class AppError {
  const AppError({
    required this.code,
    this.diagnostic,
    this.detail,
    this.fileName,
    this.savedProgressPercent,
  });

  final AppErrorCode code;
  final String? diagnostic;
  final String? detail;
  final String? fileName;
  final int? savedProgressPercent;
}
