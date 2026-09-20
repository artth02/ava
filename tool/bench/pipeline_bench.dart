// STT + intent benchmark: latency, accuracy and UI-stall numbers you can compare
// before and after a change. Not part of `flutter test` (it lives under tool/);
// run it explicitly, from the project root:
//
//   powershell -File tool/bench/make_tts_clips.ps1          # once: synthetic clips
//   flutter test tool/bench/pipeline_bench.dart
//
// (It runs under `flutter test` only because the app's audio code imports
// Flutter plugins, which plain `dart run` cannot compile.)
//
// Environment (all optional):
//   AVA_BENCH_WAVS      folder of 16 kHz mono 16-bit WAVs + manifest.json
//                       {"a.wav": {"transcript": "...", "action": "..."}}
//                       (default reports/bench_wavs)
//   AVA_BENCH_MODEL     sherpa model folder (default <APPDATA>/com.ava/ava/sherpa/transducer)
//   AVA_BENCH_LIBS      folder with sherpa-onnx-c-api.dll + onnxruntime.dll
//                       (default build/windows/x64/runner/Release)
//   AVA_BENCH_REPEAT    decodes per clip (default 5)
//   AVA_BENCH_THREADS   recogniser threads (default: what the app uses)
//   AVA_BENCH_BASELINE  a previous reports/bench.json; the run fails when word
//                       error rate or intent accuracy got worse than it
//
// Writes reports/bench.json. Measures the sherpa engine through the same
// worker isolate the app uses; the intent stage is the offline keyword parser
// (the ONNX embedding path needs the app's Flutter plugin and is not covered).
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/pcm_worker.dart';
import 'package:ava/core/audio/sherpa_transcriber.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

String _env(String key, String fallback) =>
    Platform.environment[key] ?? fallback;

double _pct(List<num> sorted, double p) => sorted.isEmpty
    ? 0
    : sorted[((sorted.length - 1) * p).round()].toDouble();

/// Word error rate of [hyp] against [ref] (lower is better).
double wer(String ref, String hyp) {
  List<String> words(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final r = words(ref), h = words(hyp);
  if (r.isEmpty) return h.isEmpty ? 0 : 1;
  var prev = List<int>.generate(h.length + 1, (i) => i);
  for (var i = 1; i <= r.length; i++) {
    final cur = List<int>.filled(h.length + 1, 0)..[0] = i;
    for (var j = 1; j <= h.length; j++) {
      final sub = prev[j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1);
      cur[j] = [sub, prev[j] + 1, cur[j - 1] + 1].reduce((a, b) => a < b ? a : b);
    }
    prev = cur;
  }
  return prev[h.length] / r.length;
}

/// Longest gap between ticks of a 4 ms timer while [work] runs — how long the
/// isolate it runs on was unable to do anything else.
Future<int> _stallMs(Future<void> Function() work) async {
  var last = 0;
  var worst = 0;
  final sw = Stopwatch()..start();
  final t = Stream<void>.periodic(const Duration(milliseconds: 4)).listen((_) {
    final now = sw.elapsedMilliseconds;
    if (now - last > worst) worst = now - last;
    last = now;
  });
  await Future<void>.delayed(const Duration(milliseconds: 40));
  worst = 0;
  last = sw.elapsedMilliseconds;
  await work();
  await Future<void>.delayed(const Duration(milliseconds: 10));
  await t.cancel();
  return worst;
}

void main() {
  test('pipeline benchmark', () async {
    final wavDir = Directory(_env('AVA_BENCH_WAVS', 'reports/bench_wavs'));
    final modelDir = _env('AVA_BENCH_MODEL',
        '${Platform.environment['APPDATA']}/com.ava/ava/sherpa/transducer');
    final libs = _env('AVA_BENCH_LIBS', 'build/windows/x64/runner/Release');
    final repeat = int.parse(_env('AVA_BENCH_REPEAT', '5'));
    final threads = int.tryParse(_env('AVA_BENCH_THREADS', ''));

    expect(wavDir.existsSync(), isTrue,
        reason: 'no clips — run tool/bench/make_tts_clips.ps1 first');
    expect(Directory(modelDir).existsSync(), isTrue,
        reason: 'no sherpa model at $modelDir (set AVA_BENCH_MODEL)');

    // The test host resolves Windows' own (older) onnxruntime.dll first; load
    // the app's by full path so sherpa binds to it, as it does in the app.
    final abs = Directory(libs).absolute.path;
    DynamicLibrary.open('$abs/onnxruntime.dll');
    DynamicLibrary.open('$abs/sherpa-onnx-c-api.dll');

    final manifestFile = File('${wavDir.path}/manifest.json');
    final manifest = manifestFile.existsSync()
        ? jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>
        : <String, dynamic>{};
    final clips = wavDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.wav'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    expect(clips, isNotEmpty);

    // --- model load, measured on the calling isolate as a worker spawn ------
    final loadSw = Stopwatch()..start();
    late PcmWorker worker;
    final loadStall = await _stallMs(() async {
      worker = await PcmWorker.spawn(
        factory: sherpaJobFactory,
        config: <String, Object?>{
          'model': 'sherpaTransducer',
          'dir': modelDir,
          'hotwords': '',
          'threads': ?threads,
        },
      );
    });
    final loadMs = loadSw.elapsedMilliseconds;

    const intent = FakeIntentParser();
    final decodeMs = <int>[];
    final rtf = <double>[];
    final werList = <double>[];
    final intentUs = <int>[];
    var intentRight = 0, intentTotal = 0, worstStall = 0;
    final rows = <Map<String, Object?>>[];

    for (final clip in clips) {
      final bytes = clip.readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF',
          reason: '${clip.path} is not a WAV');
      final pcm = Uint8List.sublistView(bytes, 44);
      final audioMs = pcm.length / 2 / 16;
      final name = clip.uri.pathSegments.last;
      final meta = manifest[name] as Map<String, dynamic>?;

      String text = '';
      final times = <int>[];
      for (var i = 0; i < repeat + 1; i++) {
        final sw = Stopwatch()..start();
        final stall = await _stallMs(() async {
          text = await worker.run(Uint8List.fromList(pcm));
        });
        if (i == 0) continue; // warm-up decode
        times.add(sw.elapsedMilliseconds);
        if (stall > worstStall) worstStall = stall;
      }
      times.sort();
      final med = _pct(times, 0.5).round();
      decodeMs.add(med);
      rtf.add(med / audioMs);

      double? w;
      bool? intentOk;
      if (meta != null) {
        w = wer(meta['transcript'] as String, text);
        werList.add(w);
        final isw = Stopwatch()..start();
        final got = await intent.parse(text);
        intentUs.add(isw.elapsedMicroseconds);
        intentOk = (got.isActionable ? got.action : null) == meta['action'];
        intentTotal++;
        if (intentOk) intentRight++;
      }
      rows.add({
        'clip': name,
        'audioMs': audioMs.round(),
        'decodeMs': med,
        'text': text,
        'wer': ?(w == null ? null : double.parse(w.toStringAsFixed(3))),
        'intentOk': ?intentOk,
      });
    }
    await worker.dispose();

    decodeMs.sort();
    intentUs.sort();
    final meanWer = werList.isEmpty
        ? null
        : werList.reduce((a, b) => a + b) / werList.length;
    final result = <String, Object?>{
      'clips': clips.length,
      'repeat': repeat,
      'threads': threads ?? 'app default',
      'modelLoadMs': loadMs,
      'modelLoadUiStallMs': loadStall,
      'decodeMsP50': _pct(decodeMs, 0.5),
      'decodeMsP95': _pct(decodeMs, 0.95),
      'realTimeFactorMean': double.parse(
          (rtf.reduce((a, b) => a + b) / rtf.length).toStringAsFixed(3)),
      'uiStallDuringDecodeMsMax': worstStall,
      if (meanWer != null) 'wer': double.parse(meanWer.toStringAsFixed(4)),
      if (intentTotal > 0)
        'intentAccuracy': double.parse((intentRight / intentTotal).toStringAsFixed(4)),
      if (intentUs.isNotEmpty) 'intentParseUsP95': _pct(intentUs, 0.95),
      'perClip': rows,
    };

    Directory('reports').createSync(recursive: true);
    File('reports/bench.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(result));

    // ignore: avoid_print
    print('''

  clips: ${clips.length} x $repeat decodes    model: $modelDir
  model load        $loadMs ms  (UI stalled $loadStall ms)
  decode            p50 ${result['decodeMsP50']} ms   p95 ${result['decodeMsP95']} ms   real-time factor ${result['realTimeFactorMean']}
  UI stall/decode   max $worstStall ms
  word error rate   ${meanWer == null ? 'n/a (no manifest)' : '${(meanWer * 100).toStringAsFixed(1)}%'}
  intent accuracy   ${intentTotal == 0 ? 'n/a' : '$intentRight/$intentTotal'}
  wrote reports/bench.json
''');

    // --- compare to a baseline: accuracy may not get worse ------------------
    final basePath = Platform.environment['AVA_BENCH_BASELINE'];
    if (basePath != null) {
      final base =
          jsonDecode(File(basePath).readAsStringSync()) as Map<String, dynamic>;
      // ignore: avoid_print
      print('  vs baseline: decode p50 ${base['decodeMsP50']} -> '
          '${result['decodeMsP50']} ms, wer ${base['wer']} -> ${result['wer']}, '
          'intent ${base['intentAccuracy']} -> ${result['intentAccuracy']}');
      if (base['wer'] != null && meanWer != null) {
        expect(meanWer, lessThanOrEqualTo((base['wer'] as num) + 1e-9),
            reason: 'word error rate got worse');
      }
      if (base['intentAccuracy'] != null && intentTotal > 0) {
        expect(intentRight / intentTotal,
            greaterThanOrEqualTo((base['intentAccuracy'] as num) - 1e-9),
            reason: 'intent accuracy got worse');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
