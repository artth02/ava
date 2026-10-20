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
// Real voice: run the app with --dart-define=AVA_SAVE_CLIPS=reports/real_wavs
// and play; every utterance is saved with what was heard
// (`lib/core/audio/clip_recorder.dart`). Fix each clip's "transcript" in
// manifest.json, set "action", then "verified": true, and point
// AVA_BENCH_WAVS at the folder. Unverified clips are timed, not scored; a
// verified clip with a null transcript is chatter, scored only on running no
// command (action null).
//
// Environment (all optional):
//   AVA_BENCH_WAVS      folder of 16 kHz mono 16-bit WAVs + manifest.json
//                       {"a.wav": {"transcript": "...", "action": "..."}}
//                       (default reports/bench_wavs)
//   AVA_BENCH_ENGINE    sherpa (default) or whisper
//   AVA_BENCH_SHERPA    transducer (default) or moonshine
//   AVA_BENCH_MODEL     sherpa model folder (default <APPDATA>/com.ava/ava/sherpa/<that>)
//   AVA_BENCH_HOTWORDS  on: sherpa gets the app's hotwords (default off)
//   AVA_BENCH_LIBS      folder with sherpa-onnx-c-api.dll + onnxruntime.dll
//                       (default build/windows/x64/runner/Release)
//   AVA_BENCH_WHISPER_BIN    whisper-server.exe (default <APPDATA>/com.ava/ava/bin/whisper/)
//   AVA_BENCH_WHISPER_MODEL  ggml model (default <APPDATA>/com.ava/ava/models/ggml-base.en.bin)
//   AVA_BENCH_PROMPT    vocabulary: whisper gets the vocabulary prompt
//                       (`buildWhisperPrompt`: ship names + jargon); jargon:
//                       only "AVA" and `kWhisperJargon`; none (default)
//                       sends none
//   AVA_BENCH_BEAM      whisper beam size (default 5, the app's)
//   AVA_BENCH_AUDIO_CTX whisper --audio-ctx (default 0: the full 30 s window;
//                       each step is 20 ms of audio, so 512 is ~10 s)
//   AVA_BENCH_REPEAT    decodes per clip (default 5)
//   AVA_BENCH_THREADS   sherpa recogniser threads (default: what the app uses)
//   AVA_BENCH_OUT       where to write the result (default reports/bench.json)
//   AVA_BENCH_BASELINE  a previous result; the run fails when word error rate,
//                       game-term recall or intent accuracy got worse than it
//
// Measures the engine the way the app runs it (sherpa through the same worker
// isolate, whisper through whisper-server and the app's request); the intent
// stage is the offline keyword parser on the words after the call word,
// without the polite wrapper (`commandWords`). The ONNX embedding path needs
// the app's Flutter plugin and is not covered.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/pcm_worker.dart';
import 'package:ava/core/audio/sherpa_transcriber.dart';
import 'package:ava/core/audio/whisper_model.dart';
import 'package:ava/core/audio/whisper_server_transcriber.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/domain/command_address.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/ship_lexicon.dart';
import 'package:ava/game/domain/stt_hotwords.dart';
import 'package:ava/game/domain/usecases/execute_command_chain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

String _env(String key, String fallback) =>
    Platform.environment[key] ?? fallback;

double _pct(List<num> sorted, double p) => sorted.isEmpty
    ? 0
    : sorted[((sorted.length - 1) * p).round()].toDouble();

List<String> _words(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// Word error rate of [hyp] against [ref] (lower is better).
double wer(String ref, String hyp) {
  final r = _words(ref), h = _words(hyp);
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

/// Memory (working set) and CPU time so far of process [id], from Windows.
Future<({int rssMb, int cpuMs})> _usage(int id) async {
  final r = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    r'$p = Get-Process -Id ' '$id' r'; "$($p.WorkingSet64) $([int]$p.TotalProcessorTime.TotalMilliseconds)"',
  ]);
  final parts = (r.stdout as String).trim().split(' ');
  return (rssMb: int.parse(parts[0]) ~/ (1024 * 1024), cpuMs: int.parse(parts[1]));
}

/// Speech-to-text by one engine, as the app runs it.
abstract class _Engine {
  String get label;

  /// The process its work runs in: whisper-server's own, or this one for
  /// sherpa (in-process, as in the app).
  int get processId;
  Future<String> decode(Uint8List pcm);
  Future<void> dispose();
}

class _SherpaEngine implements _Engine {
  _SherpaEngine(this.worker, this.label);
  final PcmWorker worker;
  @override
  final String label;
  @override
  int get processId => pid;
  @override
  Future<String> decode(Uint8List pcm) => worker.run(Uint8List.fromList(pcm));
  @override
  Future<void> dispose() => worker.dispose();
}

/// whisper.cpp's server on its own port (a running app keeps :8177), sent
/// the app's request ([whisperInferenceRequest]) and read the app's way.
class _WhisperEngine implements _Engine {
  _WhisperEngine(this.process, this.uri, this.prompt, this.label);
  final Process process;
  final Uri uri;
  final String prompt;
  final http.Client client = http.Client();
  @override
  final String label;
  @override
  int get processId => process.pid;

  static Future<_WhisperEngine> start(String bin, String model, String prompt) async {
    const port = 8187;
    // WhisperModelPref.beamSize unless AVA_BENCH_BEAM says otherwise.
    final beam = int.parse(_env('AVA_BENCH_BEAM', '5'));
    final audioCtx = int.parse(_env('AVA_BENCH_AUDIO_CTX', '0'));
    final process = await Process.start(bin, [
      '-m', model, '--port', '$port', '--host', '127.0.0.1', '-l', 'en',
      '-t', '${whisperThreads()}', '-bs', '$beam', '-bo', '$beam', '-nt',
      if (audioCtx > 0) ...['-ac', '$audioCtx'],
    ]);
    process.stdout.drain<void>();
    process.stderr.drain<void>();
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      try {
        final s = await Socket.connect('127.0.0.1', port,
            timeout: const Duration(milliseconds: 300));
        s.destroy();
        final name = model.split(RegExp(r'[\\/]')).last;
        return _WhisperEngine(process, Uri.parse('http://127.0.0.1:$port/inference'),
            prompt, 'whisper $name beam $beam${audioCtx > 0 ? ' ctx $audioCtx' : ''}${prompt.isEmpty ? '' : ' + prompt'}');
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    process.kill();
    throw StateError('whisper-server did not start ($bin)');
  }

  @override
  Future<String> decode(Uint8List pcm) async {
    final res = await http.Response.fromStream(
        await client.send(whisperInferenceRequest(uri, pcm, prompt: prompt)));
    if (res.statusCode != 200) {
      throw StateError('whisper-server HTTP ${res.statusCode}: ${res.body}');
    }
    return parseWhisperResponse(res.body);
  }

  @override
  Future<void> dispose() async {
    client.close();
    process.kill();
    await process.exitCode;
  }
}

void main() {
  test('pipeline benchmark', () async {
    final wavDir = Directory(_env('AVA_BENCH_WAVS', 'reports/bench_wavs'));
    final appData = '${Platform.environment['APPDATA']}/com.ava/ava';
    final engineName = _env('AVA_BENCH_ENGINE', 'sherpa');
    final repeat = int.parse(_env('AVA_BENCH_REPEAT', '5'));
    final threads = int.tryParse(_env('AVA_BENCH_THREADS', ''));
    final outPath = _env('AVA_BENCH_OUT', 'reports/bench.json');

    expect(wavDir.existsSync(), isTrue,
        reason: 'no clips — run tool/bench/make_tts_clips.ps1 first');
    expect(['sherpa', 'whisper'], contains(engineName), reason: 'AVA_BENCH_ENGINE');

    final lexicon = ShipLexicon.fromJson(
        File('assets/game/data/sc_ships.json').readAsStringSync());
    // Game terms: the words the vocabulary prompt is for (ship names and
    // command jargon). Their recall is the number that matters most here.
    final terms = {
      for (final v in whisperVocabulary(kIntentCatalog, lexicon.callWords)) ..._words(v),
      'ava',
    };

    // Sherpa runs in this process: its memory is what this process grows by.
    final before = engineName == 'sherpa' ? await _usage(pid) : (rssMb: 0, cpuMs: 0);

    // --- engine start, measured on the calling isolate ----------------------
    final loadSw = Stopwatch()..start();
    late _Engine engine;
    final loadStall = await _stallMs(() async {
      if (engineName == 'whisper') {
        final bin = _env('AVA_BENCH_WHISPER_BIN', '$appData/bin/whisper/whisper-server.exe');
        final model = _env('AVA_BENCH_WHISPER_MODEL', '$appData/models/ggml-base.en.bin');
        expect(File(bin).existsSync(), isTrue, reason: 'no whisper-server at $bin');
        expect(File(model).existsSync(), isTrue, reason: 'no whisper model at $model');
        final promptKind = _env('AVA_BENCH_PROMPT', 'none');
        final prompt = promptKind == 'jargon'
            ? whisperJargonPrompt()
            : promptKind == 'vocabulary'
            ? buildWhisperPrompt(kIntentCatalog, lexicon.callWords)
            : '';
        engine = await _WhisperEngine.start(bin, model, prompt);
      } else {
        final sherpaKind = _env('AVA_BENCH_SHERPA', 'transducer');
        expect(['transducer', 'moonshine'], contains(sherpaKind), reason: 'AVA_BENCH_SHERPA');
        final modelDir = _env('AVA_BENCH_MODEL', '$appData/sherpa/$sherpaKind');
        expect(Directory(modelDir).existsSync(), isTrue,
            reason: 'no sherpa model at $modelDir (set AVA_BENCH_MODEL)');
        // The test host resolves Windows' own (older) onnxruntime.dll first;
        // load the app's by full path so sherpa binds to it, as in the app.
        final abs = Directory(_env('AVA_BENCH_LIBS', 'build/windows/x64/runner/Release'))
            .absolute
            .path;
        DynamicLibrary.open('$abs/onnxruntime.dll');
        DynamicLibrary.open('$abs/sherpa-onnx-c-api.dll');
        final hotwords = _env('AVA_BENCH_HOTWORDS', 'off') == 'on'
            ? buildSttHotwords(kIntentCatalog, lexicon.callWords)
            : '';
        final worker = await PcmWorker.spawn(
          factory: sherpaJobFactory,
          config: <String, Object?>{
            'model': sherpaKind == 'moonshine' ? 'sherpaMoonshine' : 'sherpaTransducer',
            'dir': modelDir,
            'hotwords': hotwords,
            'threads': ?threads,
          },
        );
        engine = _SherpaEngine(
            worker, 'sherpa ${modelDir.split(RegExp(r'[\\/]')).last}${hotwords.isEmpty ? '' : ' + hotwords'}');
      }
    });
    final loadMs = loadSw.elapsedMilliseconds;
    final loaded = await _usage(engine.processId);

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

    const intent = FakeIntentParser();
    final decodeMs = <int>[];
    final rtf = <double>[];
    final werList = <double>[];
    final intentUs = <int>[];
    var intentRight = 0, intentTotal = 0, worstStall = 0;
    var termsSaid = 0, termsHeard = 0, unverified = 0;
    final missedTerms = <String, int>{};
    final rows = <Map<String, Object?>>[];

    final cpuBefore = (await _usage(engine.processId)).cpuMs;
    for (final clip in clips) {
      final bytes = clip.readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF',
          reason: '${clip.path} is not a WAV');
      final pcm = Uint8List.sublistView(bytes, 44);
      final audioMs = pcm.length / 2 / 16;
      final name = clip.uri.pathSegments.last;
      var meta = manifest[name] as Map<String, dynamic>?;
      if (meta != null && meta['verified'] == false) {
        unverified++;
        meta = null; // timed, not scored: its transcript is only what was heard
      }

      String text = '';
      final times = <int>[];
      for (var i = 0; i < repeat + 1; i++) {
        final sw = Stopwatch()..start();
        final stall = await _stallMs(() async {
          text = await engine.decode(pcm);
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
        // A null transcript is chatter whose words don't matter: it's only
        // scored on running no command.
        final said = meta['transcript'] as String?;
        if (said != null) {
          w = wer(said, text);
          werList.add(w);
          final heard = _words(text).toSet();
          for (final t in _words(said).where(terms.contains)) {
            termsSaid++;
            if (heard.contains(t)) {
              termsHeard++;
            } else {
              missedTerms[t] = (missedTerms[t] ?? 0) + 1;
            }
          }
        }
        final address = parseAddressedCommand(text, lexicon: lexicon);
        final words = commandWords(address.addressed ? address.command : text);
        final isw = Stopwatch()..start();
        final got = await intent.parse(words);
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
    final after = await _usage(engine.processId);
    await engine.dispose();
    // CPU time per decode, all threads together (a 4-thread decode of 100 ms
    // wall time can cost up to 400 ms of CPU). Sherpa's figure includes this
    // process's own small overhead (the stall timer).
    final cpuPerDecodeMs = (after.cpuMs - cpuBefore) / (clips.length * (repeat + 1));
    final ramMb = after.rssMb - before.rssMb;
    final ramLoadedMb = loaded.rssMb - before.rssMb;

    decodeMs.sort();
    intentUs.sort();
    final meanWer = werList.isEmpty
        ? null
        : werList.reduce((a, b) => a + b) / werList.length;
    final termRecall = termsSaid == 0 ? null : termsHeard / termsSaid;
    final result = <String, Object?>{
      'engine': engine.label,
      'clips': clips.length,
      'scored': werList.length,
      'unverified': unverified,
      'repeat': repeat,
      'threads': threads ?? 'app default',
      'modelLoadMs': loadMs,
      'modelLoadUiStallMs': loadStall,
      'ramLoadedMb': ramLoadedMb,
      'ramAfterDecodesMb': ramMb,
      'cpuMsPerDecode': cpuPerDecodeMs.round(),
      'decodeMsP50': _pct(decodeMs, 0.5),
      'decodeMsP95': _pct(decodeMs, 0.95),
      'realTimeFactorMean': double.parse(
          (rtf.reduce((a, b) => a + b) / rtf.length).toStringAsFixed(3)),
      'uiStallDuringDecodeMsMax': worstStall,
      if (meanWer != null) 'wer': double.parse(meanWer.toStringAsFixed(4)),
      if (termRecall != null) 'gameTermRecall': double.parse(termRecall.toStringAsFixed(4)),
      if (termRecall != null) 'gameTermsSaid': termsSaid,
      if (missedTerms.isNotEmpty) 'missedTerms': missedTerms,
      if (intentTotal > 0)
        'intentAccuracy': double.parse((intentRight / intentTotal).toStringAsFixed(4)),
      if (intentUs.isNotEmpty) 'intentParseUsP95': _pct(intentUs, 0.95),
      'perClip': rows,
    };

    File(outPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(result));

    // ignore: avoid_print
    print('''

  engine: ${engine.label}
  clips: ${clips.length} x $repeat decodes, ${werList.length} scored${unverified > 0 ? ', $unverified unverified (timed only)' : ''}
  model load        $loadMs ms  (UI stalled $loadStall ms)
  memory            $ramLoadedMb MB loaded, $ramMb MB after decoding
  CPU per decode    ${cpuPerDecodeMs.round()} ms (all threads)
  decode            p50 ${result['decodeMsP50']} ms   p95 ${result['decodeMsP95']} ms   real-time factor ${result['realTimeFactorMean']}
  UI stall/decode   max $worstStall ms
  word error rate   ${meanWer == null ? 'n/a (no verified manifest)' : '${(meanWer * 100).toStringAsFixed(1)}%'}
  game-term recall  ${termRecall == null ? 'n/a (no game terms said)' : '$termsHeard/$termsSaid${missedTerms.isEmpty ? '' : '  missed: $missedTerms'}'}
  intent accuracy   ${intentTotal == 0 ? 'n/a' : '$intentRight/$intentTotal'}
  wrote $outPath
''');

    // --- compare to a baseline: accuracy may not get worse ------------------
    final basePath = Platform.environment['AVA_BENCH_BASELINE'];
    if (basePath != null) {
      final base =
          jsonDecode(File(basePath).readAsStringSync()) as Map<String, dynamic>;
      // ignore: avoid_print
      print('  vs baseline (${base['engine'] ?? 'sherpa'}): decode p50 ${base['decodeMsP50']} -> '
          '${result['decodeMsP50']} ms, wer ${base['wer']} -> ${result['wer']}, '
          'game terms ${base['gameTermRecall']} -> ${result['gameTermRecall']}, '
          'intent ${base['intentAccuracy']} -> ${result['intentAccuracy']}');
      if (base['wer'] != null && meanWer != null) {
        expect(meanWer, lessThanOrEqualTo((base['wer'] as num) + 1e-9),
            reason: 'word error rate got worse');
      }
      if (base['gameTermRecall'] != null && termRecall != null) {
        expect(termRecall, greaterThanOrEqualTo((base['gameTermRecall'] as num) - 1e-9),
            reason: 'game-term recall got worse');
      }
      if (base['intentAccuracy'] != null && intentTotal > 0) {
        expect(intentRight / intentTotal,
            greaterThanOrEqualTo((base['intentAccuracy'] as num) - 1e-9),
            reason: 'intent accuracy got worse');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
