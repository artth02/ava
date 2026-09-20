import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'kokoro_speakers.dart' show KokoroAccent;

/// Mono audio a synthesiser produced.
class SynthAudio {
  const SynthAudio(this.samples, this.sampleRate);

  /// −1..1.
  final Float32List samples;
  final int sampleRate;

  bool get isEmpty => samples.isEmpty;
}

/// Turns text into audio with a Kokoro voice. The real one runs the model on a
/// worker isolate ([SherpaKokoroSynth]); tests use a stand-in.
abstract interface class KokoroSynth {
  /// Renders [text] with speaker [sid] at [speed] (1 = natural pace). Throws
  /// [StateError] when the synthesiser failed or is gone.
  Future<SynthAudio> synthesize(
    String text, {
    required int sid,
    required double speed,
  });

  Future<void> dispose();
}

/// The files of an installed `kokoro-multi-lang-v1_0` folder (sherpa-onnx).
class KokoroModelFiles {
  const KokoroModelFiles({
    required this.dir,
    required this.model,
    required this.voices,
    required this.tokens,
    required this.dataDir,
  });

  final String dir;
  final String model;
  final String voices;
  final String tokens;

  /// `espeak-ng-data/` — the phonemiser's data.
  final String dataDir;

  /// The pronunciation dictionary for [accent], or `''` when the pack has none
  /// (words then go through espeak-ng). One accent per loaded model: load both
  /// and the first file wins for every word, so American voices would speak with
  /// British phonemes (and sherpa prints a "Duplicated word" line for each).
  String lexiconFor(KokoroAccent accent) {
    final f = p.join(dir, accent.lexiconFile);
    return File(f).existsSync() ? f : '';
  }

  /// Finds the model in [dir]; null when a required file is missing, so the
  /// caller can say "not installed" instead of failing inside the native library.
  static KokoroModelFiles? locate(String dir) {
    final model = p.join(dir, 'model.onnx');
    final voices = p.join(dir, 'voices.bin');
    final tokens = p.join(dir, 'tokens.txt');
    final data = p.join(dir, 'espeak-ng-data');
    if (!File(model).existsSync() ||
        !File(voices).existsSync() ||
        !File(tokens).existsSync() ||
        !Directory(data).existsSync()) {
      return null;
    }
    return KokoroModelFiles(
      dir: dir,
      model: model,
      voices: voices,
      tokens: tokens,
      dataDir: data,
    );
  }
}
