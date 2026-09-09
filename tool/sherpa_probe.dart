// Standalone sherpa-onnx model probe — run a model against a 16 kHz mono WAV
// without launching the app. Useful for checking a freshly-downloaded model
// folder and eyeballing latency.
//
//   dart run tool/sherpa_probe.dart <model-dir> <file.wav> [hotword ...]
//
// <model-dir> is a moonshine folder (preprocess/encode/…_decode .onnx) or a
// transducer folder (encoder/decoder/joiner .onnx + tokens.txt, plus bpe.vocab
// for hotword support).
import 'dart:io';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

Float32List _pcm16ToF32(Uint8List b) {
  final v = ByteData.sublistView(b);
  final n = b.lengthInBytes ~/ 2;
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = v.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return out;
}

String _pick(String dir, List<String> names) {
  for (final n in names) {
    if (File('$dir/$n').existsSync()) return '$dir/$n';
  }
  return '';
}

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage: dart run tool/sherpa_probe.dart <model-dir> <wav> '
        '[hotword ...]');
    exit(64);
  }
  final dir = args[0];
  final wavPath = args[1];
  final hotwords = args.skip(2).toList();

  await sherpa.initBindingsAsync();

  final isTransducer = _pick(dir, ['joiner.int8.onnx', 'joiner.onnx']).isNotEmpty;
  final bpeVocab = _pick(dir, ['bpe.vocab']);

  final sherpa.OfflineModelConfig model;
  var decoding = 'greedy_search';
  if (isTransducer) {
    decoding = 'modified_beam_search';
    model = sherpa.OfflineModelConfig(
      transducer: sherpa.OfflineTransducerModelConfig(
        encoder: _pick(dir, ['encoder.int8.onnx', 'encoder.onnx']),
        decoder: _pick(dir, ['decoder.int8.onnx', 'decoder.onnx']),
        joiner: _pick(dir, ['joiner.int8.onnx', 'joiner.onnx']),
      ),
      tokens: '$dir/tokens.txt',
      modelType: 'transducer',
      modelingUnit: bpeVocab.isEmpty ? '' : 'bpe',
      bpeVocab: bpeVocab,
      debug: false,
    );
  } else {
    model = sherpa.OfflineModelConfig(
      moonshine: sherpa.OfflineMoonshineModelConfig(
        preprocessor: _pick(dir, ['preprocess.onnx']),
        encoder: _pick(dir, ['encode.int8.onnx', 'encode.onnx']),
        uncachedDecoder: _pick(dir, ['uncached_decode.int8.onnx']),
        cachedDecoder: _pick(dir, ['cached_decode.int8.onnx']),
      ),
      tokens: '$dir/tokens.txt',
      modelType: 'moonshine',
      debug: false,
    );
  }

  var hotwordsFile = '';
  if (hotwords.isNotEmpty && isTransducer) {
    hotwordsFile = '${Directory.systemTemp.path}/ava-probe-hotwords.txt';
    File(hotwordsFile).writeAsStringSync(
      hotwords.map((h) => '${h.toUpperCase()} :2.5').join('\n'),
    );
  }

  final rec = sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(
      model: model,
      decodingMethod: decoding,
      hotwordsFile: hotwordsFile,
      hotwordsScore: 2.0,
    ),
  );

  final bytes = File(wavPath).readAsBytesSync();
  final pcm = Uint8List.sublistView(bytes, 44); // strip RIFF header
  final sw = Stopwatch()..start();
  final stream = rec.createStream();
  stream.acceptWaveform(samples: _pcm16ToF32(pcm), sampleRate: 16000);
  rec.decode(stream);
  final text = rec.getResult(stream).text;
  sw.stop();
  stream.free();
  rec.free();

  stdout.writeln('${sw.elapsedMilliseconds} ms  ::  "$text"');
}
