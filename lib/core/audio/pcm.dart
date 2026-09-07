import 'dart:math' as math;
import 'dart:typed_data';

/// Helpers for mono 16-bit little-endian PCM (the format A.V.A captures and
/// feeds to Whisper).

/// RMS amplitude of a PCM16LE buffer, normalised to 0..1.
double pcm16Rms(Uint8List bytes, [int start = 0, int? end]) {
  end ??= bytes.length;
  final view = ByteData.sublistView(bytes);
  var sumSquares = 0.0;
  var count = 0;
  for (var i = start; i + 1 < end; i += 2) {
    final s = view.getInt16(i, Endian.little) / 32768.0;
    sumSquares += s * s;
    count++;
  }
  if (count == 0) return 0;
  return math.sqrt(sumSquares / count);
}

/// Wraps raw PCM16LE samples in a 44-byte WAV (RIFF) header.
Uint8List pcm16ToWav(
  Uint8List pcm, {
  int sampleRate = 16000,
  int channels = 1,
}) {
  const headerSize = 44;
  final byteRate = sampleRate * channels * 2;
  final blockAlign = channels * 2;
  final dataSize = pcm.length;
  final out = Uint8List(headerSize + dataSize);
  final bd = ByteData.sublistView(out);

  void writeAscii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      out[offset + i] = s.codeUnitAt(i);
    }
  }

  writeAscii(0, 'RIFF');
  bd.setUint32(4, 36 + dataSize, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little); // PCM chunk size
  bd.setUint16(20, 1, Endian.little); // audio format = PCM
  bd.setUint16(22, channels, Endian.little);
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, byteRate, Endian.little);
  bd.setUint16(32, blockAlign, Endian.little);
  bd.setUint16(34, 16, Endian.little); // bits per sample
  writeAscii(36, 'data');
  bd.setUint32(40, dataSize, Endian.little);
  out.setRange(headerSize, headerSize + dataSize, pcm);
  return out;
}
