import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:transaudio/services/audio/wav_encoder.dart';

class CapturedWavRecording {
  const CapturedWavRecording({
    required this.wavFile,
    required this.duration,
    required this.sizeBytes,
  });

  final File wavFile;
  final Duration duration;
  final int sizeBytes;
}

/// Streams raw 16-bit 16 kHz mono PCM from the device microphone while
/// simultaneously teeing bytes to a local `.wav` file for playback & E4 retry.
class LivePcmRecorder {
  LivePcmRecorder({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  static const int sampleRate = 16000;
  static const int numChannels = 1;
  static const int bitsPerSample = 16;

  final AudioRecorder _recorder;

  StreamSubscription<Uint8List>? _micSub;
  IOSink? _pcmSink;
  File? _pcmTempFile;
  int _pcmBytesWritten = 0;

  Future<bool> hasPermission() => _recorder.hasPermission();

  /// Starts capturing 16 kHz mono PCM and invokes [onPcmChunk] for each frame.
  Future<void> start({
    required void Function(Uint8List chunk) onPcmChunk,
    Directory? tempDirectory,
  }) async {
    await cancel();
    Directory dir;
    if (tempDirectory != null) {
      dir = tempDirectory;
    } else {
      try {
        final docs = await getApplicationDocumentsDirectory();
        dir = Directory(p.join(docs.path, 'recordings'));
        if (!dir.existsSync()) dir.createSync(recursive: true);
      } catch (_) {
        dir = await getTemporaryDirectory();
      }
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    _pcmTempFile = File(p.join(dir.path, 'transaudio_live_$stamp.pcm'));
    _pcmSink = _pcmTempFile!.openWrite();
    _pcmBytesWritten = 0;

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: numChannels,
      ),
    );

    _micSub = stream.listen((Uint8List chunk) {
      if (chunk.isEmpty) return;
      _pcmBytesWritten += chunk.length;
      _pcmSink?.add(chunk);
      onPcmChunk(chunk);
    });
  }

  /// Stops capturing and finalizes the teed PCM stream into a playable `.wav`.
  Future<CapturedWavRecording?> stopAndFinalizeWav() async {
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}

    await _pcmSink?.flush();
    await _pcmSink?.close();
    _pcmSink = null;

    final pcmFile = _pcmTempFile;
    _pcmTempFile = null;
    if (pcmFile == null || !await pcmFile.exists()) return null;

    final pcmBytes = await pcmFile.readAsBytes();
    try {
      await pcmFile.delete();
    } catch (_) {}

    if (pcmBytes.isEmpty) return null;

    final wavBytes = WavEncoder.wrapPcm(
      pcmBytes,
      sampleRate: sampleRate,
      numChannels: numChannels,
      bitsPerSample: bitsPerSample,
    );
    final wavPath = pcmFile.path.replaceFirst(RegExp(r'\.pcm$'), '.wav');
    final wavFile = File(wavPath);
    await wavFile.writeAsBytes(wavBytes, flush: true);

    return CapturedWavRecording(
      wavFile: wavFile,
      duration: WavEncoder.durationFromPcmLength(
        pcmBytes.length,
        sampleRate: sampleRate,
        numChannels: numChannels,
        bitsPerSample: bitsPerSample,
      ),
      sizeBytes: wavBytes.length,
    );
  }

  Future<void> cancel() async {
    await _micSub?.cancel();
    _micSub = null;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
    await _pcmSink?.close();
    _pcmSink = null;
    if (_pcmTempFile != null && await _pcmTempFile!.exists()) {
      try {
        await _pcmTempFile!.delete();
      } catch (_) {}
    }
    _pcmTempFile = null;
    _pcmBytesWritten = 0;
  }

  int get pcmBytesWritten => _pcmBytesWritten;

  Future<void> dispose() async {
    await cancel();
    await _recorder.dispose();
  }
}
