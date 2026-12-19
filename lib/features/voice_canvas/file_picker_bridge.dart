import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PickedAudioFile {
  const PickedAudioFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
    this.mimeType,
    this.duration,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final String? mimeType;
  final Duration? duration;
}

/// Injectable file picker abstraction for clean testing.
abstract interface class FilePickerBridge {
  Future<PickedAudioFile?> pickAudioFile();
}

class DeviceFilePickerBridge implements FilePickerBridge {
  @override
  Future<PickedAudioFile?> pickAudioFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final picked = files.first;
    final path = picked.path;
    if (path == null || path.isEmpty) return null;

    var size = 0;
    final f = File(path);
    if (await f.exists()) {
      size = await f.length();
    }
    return PickedAudioFile(
      path: path,
      name: picked.name,
      sizeBytes: size,
    );
  }
}

final filePickerBridgeProvider = Provider<FilePickerBridge>((ref) {
  return DeviceFilePickerBridge();
});
