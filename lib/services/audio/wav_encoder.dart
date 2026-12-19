import 'dart:typed_data';

/// Builds a standard 44-byte RIFF/WAVE header for raw 16-bit PCM audio.
abstract final class WavEncoder {
  static Uint8List buildHeader({
    required int pcmDataLength,
    int sampleRate = 16000,
    int numChannels = 1,
    int bitsPerSample = 16,
  }) {
    final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
    final blockAlign = numChannels * (bitsPerSample ~/ 8);
    final chunkSize = 36 + pcmDataLength;

    final buffer = ByteData(44);
    // "RIFF"
    buffer.setUint8(0, 0x52);
    buffer.setUint8(1, 0x49);
    buffer.setUint8(2, 0x46);
    buffer.setUint8(3, 0x46);
    buffer.setUint32(4, chunkSize, Endian.little);
    // "WAVE"
    buffer.setUint8(8, 0x57);
    buffer.setUint8(9, 0x41);
    buffer.setUint8(10, 0x56);
    buffer.setUint8(11, 0x45);
    // "fmt "
    buffer.setUint8(12, 0x66);
    buffer.setUint8(13, 0x6D);
    buffer.setUint8(14, 0x74);
    buffer.setUint8(15, 0x20);
    buffer.setUint32(16, 16, Endian.little); // Subchunk1Size for PCM
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = PCM (1)
    buffer.setUint16(22, numChannels, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, byteRate, Endian.little);
    buffer.setUint16(32, blockAlign, Endian.little);
    buffer.setUint16(34, bitsPerSample, Endian.little);
    // "data"
    buffer.setUint8(36, 0x64);
    buffer.setUint8(37, 0x61);
    buffer.setUint8(38, 0x74);
    buffer.setUint8(39, 0x61);
    buffer.setUint32(40, pcmDataLength, Endian.little);

    return buffer.buffer.asUint8List();
  }

  /// Wraps raw PCM bytes into a complete `.wav` byte payload.
  static Uint8List wrapPcm(
    Uint8List pcmBytes, {
    int sampleRate = 16000,
    int numChannels = 1,
    int bitsPerSample = 16,
  }) {
    final header = buildHeader(
      pcmDataLength: pcmBytes.length,
      sampleRate: sampleRate,
      numChannels: numChannels,
      bitsPerSample: bitsPerSample,
    );
    final wav = Uint8List(44 + pcmBytes.length);
    wav.setRange(0, 44, header);
    wav.setRange(44, 44 + pcmBytes.length, pcmBytes);
    return wav;
  }

  /// Computes audio duration from raw PCM byte count.
  static Duration durationFromPcmLength(
    int pcmBytes, {
    int sampleRate = 16000,
    int numChannels = 1,
    int bitsPerSample = 16,
  }) {
    final bytesPerSecond = sampleRate * numChannels * (bitsPerSample ~/ 8);
    if (bytesPerSecond <= 0) return Duration.zero;
    return Duration(milliseconds: ((pcmBytes / bytesPerSecond) * 1000).round());
  }
}
