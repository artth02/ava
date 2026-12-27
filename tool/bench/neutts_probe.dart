/// Does NeuTTS-2E sound good enough, and is it fast enough, on this machine?
///
///   flutter run -d windows --release -t tool/bench/neutts_probe.dart
///
/// From the project root, with everything in `build/neutts/` (gitignored):
///   - the backbone GGUF (`neutts-2e-Q4_0.gguf`, or any `*.gguf` there),
///   - the NeuCodec decoder (`model.onnx`, huggingface.co/neuphonic/
///     neucodec-onnx-decoder; both Hugging Face repos are gated: accept the
///     terms there and download the files by hand),
///   - the four speakers' references `<name>.codes` (int32 little-endian,
///     the `data/0` entry of the repo's `samples/<name>.pt`) and `<name>.txt`,
///   - `llama/llama-server.exe` (a llama.cpp CPU build for Windows: b13638 was used; the pinned `kLlamaCppTag` b10809 asset downloads as a 507-byte block list, 2026-12-22),
///     or `AVA_LLAMA_SERVER=<abs path>`.
///
/// Starts its own llama-server on :8181 with the backbone, feeds it the
/// prompt the official `neutts` package builds for GGUF
/// (`<|TEXT_PROMPT_START|>ref text<|EMOTION|>text<|TEXT_PROMPT_END|>
/// <|SPEECH_GENERATION_START|>` + the speaker's reference as `<|speech_N|>`
/// tokens), reads the `<|speech_N|>` tokens back (50 per second of audio),
/// and decodes them with the ONNX codec. Writes one WAV per case in
/// `reports/neutts/` to listen to, and `reports/neutts_probe.json`.
///
/// What it times, per case: the first token (prefill of the 400-token
/// reference), tokens per second, the codec, and the real-time factor
/// (seconds to make a second of audio; under 1 is faster than speech). The
/// "first sound" line is what a streamed reply would wait: first token,
/// then `kChunk` tokens at the measured rate, then decoding that chunk.
///
/// `AVA_LLAMA_THREADS` (default 4). `AVA_NEUTTS_MODEL=<file name>`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/wav_encoder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path/path.dart' as p;

const _dir = 'build/neutts';
const _port = 8181;
const _sampleRate = 24000;

/// NeuCodec frames per second of audio.
const _framesPerSecond = 50;

/// Tokens a streamed reply would decode first (about half a second of audio).
const _chunk = 25;

typedef _Case = ({String name, String text, String speaker, String emotion});

const _cases = <_Case>[
  (name: 'missile', text: 'Missile.', speaker: 'emily', emotion: 'fearful'),
  (name: 'hull-concerned', text: 'Hull at fifty five percent.', speaker: 'emily', emotion: 'neutral'),
  (name: 'shields-sharp', text: 'Shields down!', speaker: 'emily', emotion: 'angry'),
  (name: 'gear-calm', text: 'Gear down, boss.', speaker: 'emily', emotion: 'happy'),
  (name: 'arriving', text: 'Arriving in ten seconds.', speaker: 'emily', emotion: 'neutral'),
  (
    name: 'lore',
    text: 'Quantainium is mined by ship at Aaron Halo and in the Pyro belts. '
        'It sells best at Lorville, about eighty eight hundred credits a unit. '
        'Want me to point you to the closest spot?',
    speaker: 'emily',
    emotion: 'neutral',
  ),
  (name: 'voice-paul', text: 'Hull at fifty five percent.', speaker: 'paul', emotion: 'neutral'),
  (name: 'voice-sophie', text: 'Hull at fifty five percent.', speaker: 'sophie', emotion: 'neutral'),
  (name: 'voice-steven', text: 'Hull at fifty five percent.', speaker: 'steven', emotion: 'neutral'),
  (name: 'sad', text: 'Hull at fifty five percent.', speaker: 'emily', emotion: 'sad'),
  (name: 'surprised', text: 'Hull at fifty five percent.', speaker: 'emily', emotion: 'surprised'),
];

/// `AVA_NEUTTS_SET=emotions`: Emily's every emotion on the same lines, to compare.
final _active = Platform.environment['AVA_NEUTTS_SET'] == 'emotions'
    ? <_Case>[
        for (final e in const ['neutral', 'happy', 'sad', 'angry', 'fearful', 'surprised', 'disgusted'])
          for (final l in const [('hull', 'Hull at fifty five percent.'), ('shields', 'Shields down, boss.'), ('arrive', 'Arriving in ten seconds.')])
            (name: 'emo-$e-${l.$1}', text: l.$2, speaker: 'emily', emotion: e),
      ]
    : _cases;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var code = 0;
  try {
    await _run();
  } catch (e, s) {
    stderr.writeln('neutts_probe failed: $e\n$s');
    code = 1;
  }
  exit(code);
}

Future<void> _run() async {
  final gguf = _backbone();
  final decoder = File(p.join(_dir, 'model.onnx'));
  if (!decoder.existsSync()) _missing('model.onnx (the NeuCodec decoder)');
  final server = _llamaServer();
  for (final s in const ['emily', 'paul', 'sophie', 'steven']) {
    for (final ext in const ['codes', 'txt']) {
      if (!File(p.join(_dir, '$s.$ext')).existsSync()) _missing('$s.$ext');
    }
  }
  Directory('reports/neutts').createSync(recursive: true);

  final session = await OnnxRuntime().createSession(decoder.path);
  stdout.writeln('decoder inputs ${session.inputNames}, outputs ${session.outputNames}');

  final threads = Platform.environment['AVA_LLAMA_THREADS'] ?? '4';
  stdout.writeln('starting llama-server ($threads threads) on ${p.basename(gguf)}');
  final started = Stopwatch()..start();
  final proc = await Process.start(server, [
    '-m', gguf,
    '--host', '127.0.0.1',
    '--port', '$_port',
    '-c', '4096',
    '-t', threads,
    '-ngl', '0',
  ]);
  final log = StringBuffer();
  proc.stdout.transform(utf8.decoder).listen(log.write);
  proc.stderr.transform(utf8.decoder).listen(log.write);
  try {
    await _waitHealthy();
    final loadMs = started.elapsedMilliseconds;
    stdout.writeln('server ready in $loadMs ms');

    final results = <Map<String, Object?>>[];
    // The first generation pays for caches and thread start: not counted.
    await _synth(session, _active.first, warm: true);
    for (final c in _active) {
      final r = await _synth(session, c);
      results.add(r);
      stdout.writeln(_line(r));
    }
    File('reports/neutts_probe.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'model': p.basename(gguf),
        'threads': threads,
        'serverLoadMs': loadMs,
        'cases': results,
      }),
    );
    stdout.writeln('WAVs in reports/neutts/, report in reports/neutts_probe.json');
  } finally {
    proc.kill();
    await session.close();
  }
}

String _line(Map<String, Object?> r) =>
    '${(r['name'] as String).padRight(16)} ${r['audioSec']} s of audio  '
    'first token ${r['firstTokenMs']} ms  ${r['tokensPerSec']} tok/s  '
    'codec ${r['decodeMs']} ms  RTF ${r['rtf']}  first sound ~${r['firstSoundMs']} ms';

Never _missing(String what) =>
    throw StateError('build/neutts/ lacks $what (see this file\'s header)');

String _backbone() {
  final named = Platform.environment['AVA_NEUTTS_MODEL'];
  if (named != null) return p.join(_dir, named);
  final found = Directory(_dir).existsSync()
      ? Directory(_dir).listSync().whereType<File>().where((f) => f.path.endsWith('.gguf')).toList()
      : <File>[];
  if (found.isEmpty) _missing('a backbone .gguf');
  return found.first.path;
}

String _llamaServer() {
  final env = Platform.environment['AVA_LLAMA_SERVER'];
  if (env != null && File(env).existsSync()) return env;
  final local = p.join(_dir, 'llama', 'llama-server.exe');
  if (File(local).existsSync()) return local;
  _missing('llama/llama-server.exe (or AVA_LLAMA_SERVER)');
}

Future<void> _waitHealthy() async {
  final client = HttpClient();
  final end = DateTime.now().add(const Duration(seconds: 90));
  while (DateTime.now().isBefore(end)) {
    try {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:$_port/health'));
      final res = await req.close();
      await res.drain<void>();
      if (res.statusCode == 200) return;
    } catch (_) {/* not up yet */}
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  throw StateError('llama-server did not become healthy in 90 s');
}

final _speechToken = RegExp(r'<\|speech_(\d+)\|>');

Future<Map<String, Object?>> _synth(OrtSession session, _Case c, {bool warm = false}) async {
  final ref = Int32List.sublistView(File(p.join(_dir, '${c.speaker}.codes')).readAsBytesSync());
  final refText = File(p.join(_dir, '${c.speaker}.txt')).readAsStringSync().trim();
  final refTokens = ref.map((i) => '<|speech_$i|>').join();
  final prompt = '<|TEXT_PROMPT_START|>${_normalize(refText)}<|${c.emotion.toUpperCase()}|>'
      '${_normalize(c.text)}<|TEXT_PROMPT_END|><|SPEECH_GENERATION_START|>$refTokens';

  final client = HttpClient();
  final clock = Stopwatch()..start();
  final req = await client.postUrl(Uri.parse('http://127.0.0.1:$_port/completion'));
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode({
    'prompt': prompt,
    'n_predict': 1500,
    'temperature': 1.0,
    'top_k': 50,
    'stream': true,
    'special': true,
    'cache_prompt': false,
    'stop': ['<|SPEECH_GENERATION_END|>'],
  }));
  final res = await req.close();
  if (res.statusCode != 200) {
    throw StateError('llama-server answered ${res.statusCode}: ${await utf8.decodeStream(res)}');
  }

  final ids = <int>[];
  int? firstMs;
  final sample = StringBuffer();
  await for (final line in res.transform(utf8.decoder).transform(const LineSplitter())) {
    if (!line.startsWith('data:')) continue;
    final body = jsonDecode(line.substring(5).trim()) as Map<String, dynamic>;
    final piece = (body['content'] as String?) ?? '';
    if (sample.length < 120) sample.write(piece);
    for (final m in _speechToken.allMatches(piece)) {
      firstMs ??= clock.elapsedMilliseconds;
      ids.add(int.parse(m.group(1)!));
    }
    if (body['stop'] == true) break;
  }
  final genMs = clock.elapsedMilliseconds;
  client.close();
  if (ids.isEmpty) {
    throw StateError('no <|speech_N|> tokens came back; the first output was: "$sample"');
  }

  final decode = Stopwatch()..start();
  final samples = await _decode(session, ids);
  final decodeMs = decode.elapsedMilliseconds;

  final first = Stopwatch()..start();
  await _decode(session, ids.take(_chunk).toList());
  final chunkDecodeMs = first.elapsedMilliseconds;

  final audioSec = ids.length / _framesPerSecond;
  final steadyMs = genMs - (firstMs ?? 0);
  final tps = ids.length > 1 ? (ids.length - 1) * 1000 / steadyMs : 0.0;
  if (!warm) {
    File('reports/neutts/${c.name}.wav').writeAsBytesSync(encodeWav16(samples, _sampleRate));
  }
  return {
    'name': c.name,
    'text': c.text,
    'speaker': c.speaker,
    'emotion': c.emotion,
    'tokens': ids.length,
    'audioSec': audioSec.toStringAsFixed(2),
    'firstTokenMs': firstMs,
    'generateMs': genMs,
    'tokensPerSec': tps.toStringAsFixed(1),
    'decodeMs': decodeMs,
    'rtf': ((genMs + decodeMs) / 1000 / audioSec).toStringAsFixed(2),
    'firstSoundMs': ((firstMs ?? 0) + (tps > 0 ? _chunk * 1000 / tps : 0) + chunkDecodeMs).round(),
  };
}

Future<Float32List> _decode(OrtSession session, List<int> ids) async {
  final input = await OrtValue.fromList(Int32List.fromList(ids), [1, 1, ids.length]);
  try {
    final outputs = await session.run({session.inputNames.first: input});
    try {
      final flat = await outputs[session.outputNames.first]!.asFlattenedList();
      return Float32List.fromList([for (final v in flat) (v as num).toDouble()]);
    } finally {
      for (final v in outputs.values) {
        unawaited(v.dispose());
      }
    }
  } finally {
    unawaited(input.dispose());
  }
}

/// The package's `_normalize_text`: curly quotes straight (NFKC is left out:
/// every probe line is plain ASCII).
String _normalize(String s) => s
    .replaceAll('\u2018', "'")
    .replaceAll('\u2019', "'")
    .replaceAll('\u201c', '"')
    .replaceAll('\u201d', '"');
