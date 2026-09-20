// Standalone Kokoro probe — renders a reply with every voice A.V.A lists and
// prints the real-time factor (synthesis time / audio length), so a freshly
// installed model can be checked by ear and by stopwatch without the app.
//
//   dart run tool/kokoro_probe.dart [model-dir] [out-dir] [text]
//
// model-dir defaults to the folder the app reads (downloaded from Voice settings);
// out-dir defaults to reports/kokoro. One WAV per voice lands there — listen to
// the bf_* / bm_* files first: they must sound British, and each file name says
// which voice was asked for, so a wrong id in lib/core/audio/kokoro_speakers.dart
// is audible immediately.
//
// AVA_KOKORO_PRESETS=1 renders every voice preset (lib/domain/tts_voice_presets.dart)
// and a speed x pitch grid to <out>/presets instead of the per-voice sweep.
//
// Environment (optional): AVA_KOKORO_THREADS (default: what the app uses),
// AVA_KOKORO_VOICES (comma list of voice names, default all), AVA_KOKORO_LIBS
// (folder with the app's onnxruntime.dll + sherpa-onnx-c-api.dll).
import 'dart:ffi';
import 'dart:io';

import 'package:ava/core/audio/kokoro_speakers.dart';
import 'package:ava/core/audio/kokoro_synth.dart';
import 'package:ava/core/audio/pitch_shift.dart';
import 'package:ava/core/audio/wav_encoder.dart';
import 'package:ava/domain/tts_voice_presets.dart';
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

Future<void> main(List<String> args) async {
  final dir = args.isNotEmpty ? args[0] : _defaultDir();
  final out = Directory(args.length > 1 ? args[1] : p.join('reports', 'kokoro'))
    ..createSync(recursive: true);
  final presets = Platform.environment['AVA_KOKORO_PRESETS'] == '1';
  final text = args.length > 2
      ? args[2]
      : presets
          ? 'Systems online. All weapons armed, commander.'
          : 'Gear cycled. Shields forward.';
  // The app uses min(4, cores): see kokoroThreads() in kokoro_worker.dart.
  final threads =
      int.tryParse(Platform.environment['AVA_KOKORO_THREADS'] ?? '') ??
          Platform.numberOfProcessors.clamp(1, 4);
  final only = (Platform.environment['AVA_KOKORO_VOICES'] ?? '')
      .split(',')
      .where((s) => s.isNotEmpty)
      .toSet();

  final files = KokoroModelFiles.locate(dir);
  if (files == null) {
    stderr.writeln('no Kokoro model in $dir — download it from Voice settings');
    exit(66);
  }

  _preloadRunnerLibraries();
  await sherpa.initBindingsAsync();

  // One model per accent, loaded on first use — as the app does.
  final models = <KokoroAccent, sherpa.OfflineTts>{};
  sherpa.OfflineTts load(KokoroAccent accent) => models.putIfAbsent(accent, () {
        final sw = Stopwatch()..start();
        final tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            kokoro: sherpa.OfflineTtsKokoroModelConfig(
              model: files.model,
              voices: files.voices,
              tokens: files.tokens,
              dataDir: files.dataDir,
              lexicon: files.lexiconFor(accent),
            ),
            numThreads: threads,
            debug: false,
          ),
        ));
        stdout.writeln('${accent.name} model loaded in ${sw.elapsedMilliseconds} '
            'ms · ${tts.numSpeakers} voices (A.V.A expects '
            '$kKokoroSpeakerCount) · $threads threads');
        return tts;
      });

  if (presets) {
    _renderPresets(load, out, text);
    for (final tts in models.values) {
      tts.free();
    }
    return;
  }

  for (final MapEntry(key: name, value: sid) in kKokoroSpeakerIds.entries) {
    if (only.isNotEmpty && !only.contains(name)) continue;
    final tts = load(kokoroAccentOf(name));
    final sw = Stopwatch()..start();
    final audio = tts.generate(text: text, sid: sid, speed: 1.0);
    sw.stop();
    final seconds = audio.samples.length / audio.sampleRate;
    File(p.join(out.path, '$name.wav'))
        .writeAsBytesSync(encodeWav16(audio.samples, audio.sampleRate));
    stdout.writeln('${name.padRight(12)} sid ${sid.toString().padLeft(2)}  '
        '${sw.elapsedMilliseconds.toString().padLeft(5)} ms for '
        '${seconds.toStringAsFixed(2)} s of audio  '
        '(RTF ${(sw.elapsedMilliseconds / 1000 / seconds).toStringAsFixed(2)})');
  }
  for (final tts in models.values) {
    tts.free();
  }
  stdout.writeln('WAVs in ${out.path}');
}

/// Windows ships its own (old) `onnxruntime.dll` in System32, and a plain
/// `dart run` finds that one before the copy sherpa-onnx was built against —
/// which ends in "requested API version [28] is not available" and a native
/// crash. Load the app's copy first, by full path, so sherpa binds to it (the
/// same trick as tool/bench/pipeline_bench.dart). AVA_KOKORO_LIBS overrides the
/// folder (default: the app's Release, else Debug, build output).
void _preloadRunnerLibraries() {
  if (!Platform.isWindows) return;
  final candidates = [
    Platform.environment['AVA_KOKORO_LIBS'],
    'build/windows/x64/runner/Release',
    'build/windows/x64/runner/Debug',
  ].whereType<String>();
  for (final dir in candidates) {
    final abs = Directory(dir).absolute.path;
    if (File(p.join(abs, 'onnxruntime.dll')).existsSync() &&
        File(p.join(abs, 'sherpa-onnx-c-api.dll')).existsSync()) {
      DynamicLibrary.open(p.join(abs, 'onnxruntime.dll'));
      DynamicLibrary.open(p.join(abs, 'sherpa-onnx-c-api.dll'));
      return;
    }
  }
  stderr.writeln('note: no app build found — build the app once '
      '(flutter build windows) or set AVA_KOKORO_LIBS');
}

String _defaultDir() {
  if (Platform.isWindows) {
    return p.join(
        Platform.environment['APPDATA']!, 'com.ava', 'ava', 'kokoro');
  }
  final home = Platform.environment['HOME']!;
  if (Platform.isMacOS) {
    return p.join(
        home, 'Library', 'Application Support', 'com.ava.ava', 'kokoro');
  }
  final xdg = Platform.environment['XDG_DATA_HOME'];
  return p.join(xdg == null || xdg.isEmpty ? p.join(home, '.local', 'share') : xdg,
      'ava', 'kokoro');
}

/// Renders every preset, plus a speed x pitch grid for a few candidate voices, to
/// `<out>/presets/` — to compare "strong / seductive" directions by ear and to
/// tune the numbers in lib/domain/tts_voice_presets.dart. Uses the same
/// pitch-compensation as the app: the model is asked for `speed / ratio`, then the
/// audio is resampled by [shiftPitch].
void _renderPresets(
  sherpa.OfflineTts Function(KokoroAccent) load,
  Directory out,
  String text,
) {
  final dir = Directory(p.join(out.path, 'presets'))..createSync(recursive: true);

  void render(String file, String voice, double speed, double pitch) {
    final tts = load(kokoroAccentOf(voice));
    final sw = Stopwatch()..start();
    final audio = tts.generate(
        text: text,
        sid: kKokoroSpeakerIds[voice]!,
        speed: (speed / pitchRatio(pitch)).clamp(0.25, 3.0));
    sw.stop();
    File(p.join(dir.path, '$file.wav')).writeAsBytesSync(
        encodeWav16(shiftPitch(audio.samples, pitch), audio.sampleRate));
    stdout.writeln('${file.padRight(34)} ${voice.padRight(11)} '
        'speed ${speed.toStringAsFixed(2)}  pitch ${pitch.toStringAsFixed(1).padLeft(4)} st'
        '  (${sw.elapsedMilliseconds} ms)');
  }

  for (final preset in kVoicePresets) {
    render('preset_${preset.id}', preset.voiceId, preset.speed, preset.pitch);
  }
  for (final voice in ['af_kore', 'af_nova', 'af_nicole', 'af_bella', 'bf_emma']) {
    for (final speed in [0.9, 1.0]) {
      for (final pitch in [0.0, -1.5, -3.0]) {
        render('grid_${voice}_s${speed}_p$pitch', voice, speed, pitch);
      }
    }
  }
  stdout.writeln('WAVs in ${dir.path}');
}
