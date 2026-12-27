import 'dart:typed_data';

/// Mono samples (−1..1) and their rate.
typedef DecodedWav = ({Float32List samples, int sampleRate});

/// Reads a 16-bit PCM WAV, mono or the first channel of several. Walks the
/// chunks rather than assuming a 44-byte header. Throws [FormatException] on
/// anything else (it is what a server sent, and a silent guess would be noise).
DecodedWav decodeWav16(Uint8List bytes) {
  if (bytes.length < 12 ||
      String.fromCharCodes(bytes, 0, 4) != 'RIFF' ||
      String.fromCharCodes(bytes, 8, 12) != 'WAVE') {
    throw const FormatException('not a WAV file');
  }
  final data = ByteData.sublistView(bytes);
  int? rate;
  int channels = 1;
  var pos = 12;
  while (pos + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes, pos, pos + 4);
    final size = data.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      final format = data.getUint16(body, Endian.little);
      channels = data.getUint16(body + 2, Endian.little);
      rate = data.getUint32(body + 4, Endian.little);
      final bits = data.getUint16(body + 14, Endian.little);
      if (format != 1 || bits != 16 || channels < 1) {
        throw FormatException('unsupported WAV (format $format, $bits bits, $channels channels)');
      }
    } else if (id == 'data') {
      if (rate == null) throw const FormatException('WAV data before its format');
      // A streaming server may leave the size at its maximum: take what is there.
      final end = (body + size).clamp(body, bytes.length);
      final frames = (end - body) ~/ (2 * channels);
      final out = Float32List(frames);
      for (var i = 0; i < frames; i++) {
        out[i] = data.getInt16(body + i * 2 * channels, Endian.little) / 32768.0;
      }
      return (samples: out, sampleRate: rate);
    }
    pos = body + size + (size.isOdd ? 1 : 0);
  }
  throw const FormatException('WAV has no data chunk');
}
