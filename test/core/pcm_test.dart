import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/pcm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pcm16Rms: silence is 0, full-scale sine is ~0.707', () {
    expect(pcm16Rms(Uint8List(2000)), 0);

    final n = 16000;
    final buf = Uint8List(n * 2);
    final bd = ByteData.sublistView(buf);
    for (var i = 0; i < n; i++) {
      bd.setInt16(
          i * 2, (math.sin(2 * math.pi * 440 * i / 16000) * 32767).round(),
          Endian.little);
    }
    expect(pcm16Rms(buf), closeTo(0.707, 0.02));
  });

  test('pcm16ToWav writes a valid 44-byte RIFF header', () {
    final pcm = Uint8List.fromList(List.filled(320, 7));
    final wav = pcm16ToWav(pcm, sampleRate: 16000, channels: 1);

    expect(wav.length, 44 + 320);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');

    final bd = ByteData.sublistView(wav);
    expect(bd.getUint16(20, Endian.little), 1); // PCM
    expect(bd.getUint16(22, Endian.little), 1); // mono
    expect(bd.getUint32(24, Endian.little), 16000); // rate
    expect(bd.getUint16(34, Endian.little), 16); // bits
    expect(bd.getUint32(40, Endian.little), 320); // data size
  });
}
