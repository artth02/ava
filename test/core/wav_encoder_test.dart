import 'dart:typed_data';

import 'package:ava/core/audio/wav_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String ascii(Uint8List b, int at, int n) =>
      String.fromCharCodes(b.sublist(at, at + n));

  test('writes a canonical 16-bit mono PCM header', () {
    final wav = encodeWav16(Float32List(100), 24000);
    final d = ByteData.sublistView(wav);

    expect(ascii(wav, 0, 4), 'RIFF');
    expect(ascii(wav, 8, 4), 'WAVE');
    expect(ascii(wav, 12, 4), 'fmt ');
    expect(d.getUint16(20, Endian.little), 1); // PCM
    expect(d.getUint16(22, Endian.little), 1); // mono
    expect(d.getUint32(24, Endian.little), 24000);
    expect(d.getUint32(28, Endian.little), 48000); // bytes per second
    expect(d.getUint16(34, Endian.little), 16);
    expect(ascii(wav, 36, 4), 'data');
    expect(d.getUint32(40, Endian.little), 200); // 100 samples x 2 bytes
    expect(d.getUint32(4, Endian.little), wav.length - 8); // RIFF size
    expect(wav.length, 44 + 200);
  });

  test('scales samples to the 16-bit range and clips what is out of range', () {
    final wav = encodeWav16(Float32List.fromList([0, 1, -1, 0.5, 2, -3]), 8000);
    final d = ByteData.sublistView(wav);
    int at(int i) => d.getInt16(44 + i * 2, Endian.little);

    expect(at(0), 0);
    expect(at(1), 32767);
    expect(at(2), -32767);
    expect(at(3), closeTo(16384, 1));
    expect(at(4), 32767, reason: '2.0 clips, it must not wrap around');
    expect(at(5), -32767);
  });

  test('no samples is a valid, empty WAV', () {
    final wav = encodeWav16(Float32List(0), 16000);
    expect(wav.length, 44);
    expect(ByteData.sublistView(wav).getUint32(40, Endian.little), 0);
  });

  test('a sample rate that is not positive is refused', () {
    expect(() => encodeWav16(Float32List(1), 0), throwsArgumentError);
  });
}
