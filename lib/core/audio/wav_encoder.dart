import 'dart:typed_data';

/// Packs mono float samples (−1..1) as a 16-bit PCM WAV file, ready to hand to a
/// player as bytes. Samples outside −1..1 are clipped, not wrapped.
Uint8List encodeWav16(Float32List samples, int sampleRate) {
  if (sampleRate <= 0) {
    throw ArgumentError.value(sampleRate, 'sampleRate', 'must be positive');
  }
  const headerSize = 44;
  final dataSize = samples.length * 2;
  final out = ByteData(headerSize + dataSize);

  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      out.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  out.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  out.setUint32(16, 16, Endian.little); // fmt chunk size
  out.setUint16(20, 1, Endian.little); // PCM
  out.setUint16(22, 1, Endian.little); // mono
  out.setUint32(24, sampleRate, Endian.little);
  out.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  out.setUint16(32, 2, Endian.little); // block align
  out.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  out.setUint32(40, dataSize, Endian.little);

  for (var i = 0; i < samples.length; i++) {
    final v = samples[i].clamp(-1.0, 1.0);
    out.setInt16(headerSize + i * 2, (v * 32767).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}
