/// Lowers the Qwen takes you picked by a few semitones with the app's own
/// `shiftPitch` (a resample: pitch and formants drop together, like a bigger
/// speaker, and the line gets slower by the same ratio), to hear whether
/// "deeper" can be a setting instead of another model.
///
///   dart run tool/bench/pitch_down_probe.dart [take ...]
///
/// Reads `reports/qwen/<take>.wav` (16-bit mono), writes
/// `reports/qwen/deep-<take>-m<N>.wav` for N = 2, 3, 4, 5 semitones down.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/pitch_shift.dart';
import 'package:ava/core/audio/wav_encoder.dart';

const _defaults = ['viv-dry-sharp-s2', 'viv-teasing-calm-s2'];

void main(List<String> args) {
  for (final take in args.isEmpty ? _defaults : args) {
    final file = File('reports/qwen/$take.wav');
    if (!file.existsSync()) {
      stderr.writeln('missing ${file.path}');
      exit(1);
    }
    final bytes = file.readAsBytesSync();
    final rate = ByteData.sublistView(bytes, 24, 28).getUint32(0, Endian.little);
    final pcm = ByteData.sublistView(bytes, 44);
    final samples = Float32List(pcm.lengthInBytes ~/ 2);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = pcm.getInt16(i * 2, Endian.little) / 32768;
    }
    for (final down in (Platform.environment['AVA_DOWN'] ?? '2,3,4,5').split(',').map(int.parse)) {
      final out = shiftPitch(samples, -down.toDouble());
      File('reports/qwen/deep-$take-m$down.wav').writeAsBytesSync(encodeWav16(out, rate));
      stdout.writeln('deep-$take-m$down  ${(out.length / rate).toStringAsFixed(2)} s');
    }
  }
}
