/// Qwen3-TTS (CustomVoice, qwentts.cpp) on this machine: every preset voice
/// reading the same lines, and a few style instructions, to listen to.
///
///   dart run tool/bench/qwen_tts_probe.dart
///
/// From the project root, with `build/qwentts/` (gitignored) holding:
///   - `src/build/Release/qwen-tts.exe`: `github.com/ServeurpersoCom/
///     qwentts.cpp` (MIT) built for CPU (its `buildcpu.sh`, or a CMake
///     Ninja build with the Visual Studio Build Tools),
///   - `models/qwen-talker-1.7b-customvoice-Q8_0.gguf` and
///     `models/qwen-tokenizer-12hz-Q8_0.gguf` from
///     huggingface.co/Serveurperso/Qwen3-TTS-GGUF (Apache 2.0, not gated).
///
/// Writes one WAV per case in `reports/qwen/` and `reports/qwen_probe.json`.
/// Each case starts `qwen-tts` afresh, so its wall time includes loading the
/// 2 GB model: the first case ("warm-up", a two-word line) is that cost alone,
/// and every later case reports `net` = wall minus it, and the real-time
/// factor of `net` (seconds of work per second of audio; under 1 is faster
/// than speech). `AVA_QWEN_SET=voices|styles|seeds|thursday|vivian|vivian2|design|design2|design3|clone|all` (default all; seeds, thursday, vivian, vivian2, design, design2, design3 and clone are not in all).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const _dir = 'build/qwentts';
const _exe = '$_dir/src/build/Release/qwen-tts.exe';
const _talker = '$_dir/models/qwen-talker-1.7b-customvoice-Q8_0.gguf';
const _designTalker = '$_dir/models/qwen-talker-1.7b-voicedesign-Q8_0.gguf';
const _baseTalker = '$_dir/models/qwen-talker-1.7b-base-Q8_0.gguf';
const _codec = '$_dir/models/qwen-tokenizer-12hz-Q8_0.gguf';

const _voices = [
  'ryan', 'aiden', 'vivian', 'serena', 'sohee', 'ono_anna', 'uncle_fu', 'eric', 'dylan',
];

const _lines = <(String, String)>[
  ('hull', 'Hull at fifty five percent.'),
  ('shields', 'Shields down, boss.'),
];

/// Style instructions, tried on two voices.
const _styles = <(String, String)>[
  ('calm', 'Speak calmly and warmly, like a relaxed ship computer.'),
  ('concerned', 'Speak with quiet concern, a little faster.'),
  ('sharp', 'Speak urgently and sharply, an order.'),
];

Future<void> main() async {
  final design = (Platform.environment['AVA_QWEN_SET'] ?? '').startsWith('design') || Platform.environment['AVA_QWEN_SET'] == 'expr';
  final clone = (Platform.environment['AVA_QWEN_SET'] ?? '').startsWith('clone') || Platform.environment['AVA_QWEN_SET'] == 'moods';
  for (final f in [_exe, clone ? _baseTalker : design ? _designTalker : _talker, _codec]) {
    if (!File(f).existsSync()) {
      stderr.writeln('missing $f (see this file\'s header)');
      exit(1);
    }
  }
  Directory('reports/qwen').createSync(recursive: true);
  final set = Platform.environment['AVA_QWEN_SET'] ?? 'all';
  final results = <Map<String, Object?>>[];

  final warm = clone
      ? await _run('warm-up', 'Hello there.', '', refWav: 'reports/qwen/vd3-velvet-missile-s1.wav', refText: 'reports/qwen/ref-text.txt')
      : design
      ? await _run('warm-up', 'Hello there.', '', instruct: 'A calm woman.')
      : await _run('warm-up', 'Hello there.', 'ryan');
  final loadMs = warm['wallMs'] as int;
  stdout.writeln('load + two words: $loadMs ms');

  if (set == 'voices' || set == 'all') {
    for (final v in _voices) {
      for (final (tag, text) in _lines) {
        results.add(await _run('$v-$tag', text, v, loadMs: loadMs));
        stdout.writeln(_line(results.last));
      }
    }
  }
  if (set == 'styles' || set == 'all') {
    for (final v in const ['ryan', 'vivian']) {
      for (final (tag, instruct) in _styles) {
        results.add(await _run('style-$v-$tag', 'Shields down, boss.', v, instruct: instruct, loadMs: loadMs));
        stdout.writeln(_line(results.last));
      }
    }
  }
  if (set == 'seeds') {
    // How often does a take carry more than the words (a throat clear, a
    // breath)? Same line, many seeds, two temperatures: a take far longer
    // than its neighbours has something extra in it.
    for (final temp in const [0.9, 0.5]) {
      for (var seed = 1; seed <= 12; seed++) {
        results.add(await _run('seed-t${temp.toString().replaceAll('.', '')}-s$seed', 'Shields down, boss.', 'ryan',
            loadMs: loadMs, seed: seed, temp: temp));
        stdout.writeln(_line(results.last));
      }
    }
    // Can an instruction ask for it?
    const asks = [
      ('ask-throat', 'Clear your throat softly first, then speak calmly.'),
      ('ask-breath', 'Take a small breath before speaking, relaxed and natural.'),
      ('ask-hmm', 'Start with a short thoughtful hum, then speak dryly.'),
    ];
    for (final (tag, instruct) in asks) {
      for (var seed = 1; seed <= 3; seed++) {
        results.add(await _run('$tag-s$seed', 'Shields down, boss.', 'ryan',
            loadMs: loadMs, seed: seed, instruct: instruct));
        stdout.writeln(_line(results.last));
      }
    }
  }
  if (set == 'thursday') {
    // Female presets as Thursday: four lines, three seeds each, so a voice's
    // steadiness and its odd takes both show. Seeds are in the file names.
    const thursday = 'Speak in a dry, warm, slightly teasing British manner, like a capable ship computer.';
    const lines = [
      ('gear', 'Gear down, boss.'),
      ('hull', 'Hull at fifty five percent.'),
      ('shields', 'Shields down, boss.'),
      ('arrive', 'Arriving in ten seconds.'),
    ];
    for (final v in const ['vivian', 'serena', 'sohee', 'ono_anna']) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 3; seed++) {
          results.add(await _run('thu-$v-$tag-s$seed', text, v, instruct: thursday, loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'vivian') {
    // Vivian as Thursday: the same lines under different personality
    // instructions, two seeds each, to hear which delivery fits.
    const personalities = [
      ('dry', 'Dry, deadpan British wit. Understated and unhurried, with a faint smile in the voice.'),
      ('warm', 'Warm and fond, like a close friend who is also a brilliant engineer. Gentle British accent.'),
      ('teasing', 'Playful and teasing, confident, one eyebrow raised. Light British accent.'),
      ('crisp', 'Cool, crisp and precise, a capable British ship AI that is quietly amused.'),
      ('weary', 'Wry and a little weary, the patience of someone who has seen every mistake before. British.'),
    ];
    const lines = [
      ('calm', 'Gear down, boss. Try not to scratch the paint.'),
      ('concerned', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('sharp', 'Shields down. Move.'),
    ];
    for (final (p, instruct) in personalities) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('viv-$p-$tag-s$seed', text, 'vivian', instruct: instruct, loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'vivian2') {
    // Second round: the dry/teasing takes liked, but lower, more powerful
    // and commanding. Same lines and two seeds, compare with viv-*.
    const personalities = [
      ('command', 'Low, commanding and serious. Calm authority, every word deliberate, dry wit underneath. British.'),
      ('velvet', 'Low, smooth and sultry. Slow, confident, a velvet voice with quiet authority. British.'),
      ('power', 'Powerful, resonant and controlled, a commander\'s voice. No hurry, absolute certainty. British.'),
      ('husky', 'Husky, intimate and commanding at once. Slow and deliberate, a hint of amusement. British.'),
    ];
    const lines = [
      ('calm', 'Gear down, boss. Try not to scratch the paint.'),
      ('concerned', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('sharp', 'Shields down. Move.'),
    ];
    for (final (p, instruct) in personalities) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('v2-$p-$tag-s$seed', text, 'vivian', instruct: instruct, loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'design') {
    // VoiceDesign: no preset speaker, the voice comes from the description.
    // Same three lines, two seeds each, to compare with the vivian takes.
    const voices = [
      ('contralto', 'A woman in her early thirties with a low, rich contralto voice and a British accent. Commanding, serious and calm, with dry wit underneath.'),
      ('velvet', 'A woman with a deep, smooth, sultry voice and a British accent. Slow and confident, with quiet authority.'),
      ('captain', 'A mature woman with a deep, resonant voice and a British accent. Powerful and controlled, a starship captain giving orders.'),
      ('husky', 'A woman with a low, husky voice and a British accent. Intimate yet commanding, slow and deliberate, faintly amused.'),
      ('crisp', 'A young woman with a clear, crisp British voice. Authoritative, dry and a little teasing, like a capable ship computer.'),
    ];
    const lines = [
      ('calm', 'Gear down, boss. Try not to scratch the paint.'),
      ('concerned', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('sharp', 'Shields down. Move.'),
    ];
    for (final (p, instruct) in voices) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('vd-$p-$tag-s$seed', text, '', instruct: instruct, loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'design2') {
    // VoiceDesign, second round: much deeper wording than 'design'.
    const voices = [
      ('bass', 'A woman with a very deep, low-pitched voice in the bass-baritone range and a British accent. Chest voice, slow and weighty, utterly calm authority.'),
      ('smoky', 'A woman with a deep, smoky, low voice, lower than most women, with a British accent. Sultry, slow and commanding.'),
      ('admiral', 'A middle-aged woman with a very low, powerful, resonant voice and a British accent. A fleet admiral who never raises her voice.'),
      ('velvet', 'A woman with a deep, velvety, low-register voice, close and intimate, with a British accent. Seductive and commanding, unhurried.'),
      ('ai', 'A deep, low female voice with a British accent, calm and serious. A powerful ship AI with dry wit.'),
    ];
    const lines = [
      ('calm', 'Gear down, boss. Try not to scratch the paint.'),
      ('concerned', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('sharp', 'Shields down. Move.'),
    ];
    for (final (p, instruct) in voices) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('vd2-$p-$tag-s$seed', text, '', instruct: instruct, loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'design3') {
    // The two picks (velvet seed 1, admiral seed 2) on new lines: does the
    // same description and seed stay the same woman from one line to the next?
    const picks = [
      ('velvet', 1, 'A woman with a deep, velvety, low-register voice, close and intimate, with a British accent. Seductive and commanding, unhurried.'),
      ('admiral', 2, 'A middle-aged woman with a very low, powerful, resonant voice and a British accent. A fleet admiral who never raises her voice.'),
    ];
    const lines = [
      ('missile', 'Missile incoming. Brace.'),
      ('arrive', 'Arriving in ten seconds.'),
      ('fuel', 'Fuel at twenty percent, boss.'),
      ('quantum', 'Quantum drive spooling.'),
      ('gear', 'Landing gear down.'),
    ];
    for (final (p, seed, instruct) in picks) {
      for (final (tag, text) in lines) {
        results.add(await _run('vd3-$p-$tag-s$seed', text, '', instruct: instruct, loadMs: loadMs, seed: seed));
        stdout.writeln(_line(results.last));
      }
    }
  }
  if (set == 'expr') {
    // The velvet description with a mood and a personality spelled out, on the
    // three tone lines, two seeds each. A clone copies the delivery of its
    // reference, so these takes are what an expressive reference would be.
    const velvet = 'A woman with a deep, velvety, low-register voice, close and intimate, with a British accent.';
    const tones = [
      ('calm', 'Relaxed and fond, a smile in the voice, dry teasing wit, slow and unhurried, amused by the pilot.'),
      ('concerned', 'Worried but controlled, a little faster, tension under the calm, protective and dry, not panicking.'),
      ('sharp', 'Urgent and commanding, clipped words, an order given with steel, no time for jokes.'),
    ];
    const lines = [
      ('calm', 'Gear down, boss. Try not to scratch the paint.'),
      ('concerned', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('sharp', 'Shields down. Move.'),
    ];
    for (final (t, mood) in tones) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('ex-$t-$tag-s$seed', text, '', instruct: '$velvet $mood', loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'moods') {
    // Same cloned voice (ex-calm-concerned-s1); the mood can only come from
    // how the line is written and from sampling: punctuation, wording, temp.
    const lines = [
      ('sharp-plain', 'Shields down. Move.'),
      ('sharp-bang', 'Shields down! Move! Now!'),
      ('sharp-miss', 'Missile incoming! Brace! Brace!'),
      ('conc-plain', 'Fuel at twenty percent, boss.'),
      ('conc-worry', 'Fuel at twenty percent, boss... that is not good. We need to land. Now.'),
      ('conc-hull', 'Hull at ten percent, boss! Please, get us out of here.'),
    ];
    for (final (tag, text) in lines) {
      for (final temp in const [0.9, 1.2]) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('mo-$tag-t${temp.toString().replaceAll('.', '')}-s$seed', text, '',
              refWav: 'reports/qwen/ex-calm-concerned-s1.wav', refText: 'reports/qwen/ref-text2.txt',
              loadMs: loadMs, seed: seed, temp: temp));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  if (set == 'clone2') {
    // Base model cloning the picked expressive take (ex-calm-concerned-s1) on
    // the pack's own lines: does one reference carry voice and personality?
    const lines = [
      ('gear', 'Gear down, boss. Try not to scratch the paint.'),
      ('shields', 'Shields down. Move.'),
      ('missile', 'Missile incoming. Brace.'),
      ('arrive', 'Arriving in ten seconds.'),
      ('fuel', 'Fuel at twenty percent, boss. Do try to land before it hits zero.'),
      ('quantum', 'Quantum drive spooling. Hold on to something.'),
    ];
    for (final (tag, text) in lines) {
      for (var seed = 1; seed <= 2; seed++) {
        results.add(await _run('c2-$tag-s$seed', text, '',
            refWav: 'reports/qwen/ex-calm-concerned-s1.wav', refText: 'reports/qwen/ref-text2.txt', loadMs: loadMs, seed: seed));
        stdout.writeln(_line(results.last));
      }
    }
  }
  if (set == 'clone') {
    // Base model cloning the chosen VoiceDesign take ("velvet missile"), as
    // it is and lowered 1-2 semitones (made by pitch_down_probe.dart), on
    // lines it never said. The voice should now stay the same on every line.
    const refs = [
      ('orig', 'vd3-velvet-missile-s1'),
      ('m1', 'deep-vd3-velvet-missile-s1-m1'),
      ('m2', 'deep-vd3-velvet-missile-s1-m2'),
    ];
    const lines = [
      ('gear', 'Gear down, boss. Try not to scratch the paint.'),
      ('hull', 'Hull at fifty five percent, boss. I would stop doing that.'),
      ('shields', 'Shields down. Move.'),
      ('arrive', 'Arriving in ten seconds.'),
    ];
    for (final (r, ref) in refs) {
      for (final (tag, text) in lines) {
        for (var seed = 1; seed <= 2; seed++) {
          results.add(await _run('cl-$r-$tag-s$seed', text, '', refWav: 'reports/qwen/$ref.wav', loadMs: loadMs, seed: seed));
          stdout.writeln(_line(results.last));
        }
      }
    }
  }
  File('reports/qwen_probe_$set.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({'loadAndWarmMs': loadMs, 'cases': results}),
  );
  stdout.writeln('WAVs in reports/qwen/, report in reports/qwen_probe_$set.json');
}

String _line(Map<String, Object?> r) =>
    '${(r['name'] as String).padRight(22)} ${r['audioSec']} s of audio  wall ${r['wallMs']} ms  '
    'net ${r['netMs']} ms  RTF ${r['rtf']}';

Future<Map<String, Object?>> _run(
  String name,
  String text,
  String speaker, {
  String? instruct,
  int loadMs = 0,
  int seed = 7,
  double? temp,
  String? refWav,
  String refText = 'reports/qwen/ref-text.txt',
}) async {
  final out = 'reports/qwen/$name.wav';
  final clock = Stopwatch()..start();
  final proc = await Process.start(File(_exe).absolute.path, [
    '--model', refWav != null ? _baseTalker : speaker.isEmpty ? _designTalker : _talker,
    if (refWav != null) ...['--ref-wav', refWav, '--ref-text', refText],
    '--codec', _codec,
    if (speaker.isNotEmpty) ...['--speaker', speaker],
    '--lang', 'English',
    '--device', 'CPU',
    '--seed', '$seed',
    if (temp != null) ...['--temp', '$temp'],
    if (instruct != null) ...['--instruct', instruct],
    '-o', out,
  ]);
  proc.stdin.write(text);
  await proc.stdin.close();
  final log = StringBuffer();
  proc.stdout.transform(utf8.decoder).listen(log.write);
  proc.stderr.transform(utf8.decoder).listen(log.write);
  final code = await proc.exitCode;
  final wall = clock.elapsedMilliseconds;
  if (code != 0) {
    throw StateError('qwen-tts exited $code for $name:\n$log');
  }
  final bytes = File(out).readAsBytesSync();
  final rate = ByteData.sublistView(Uint8List.sublistView(bytes), 24, 28).getUint32(0, Endian.little);
  final audioSec = (bytes.length - 44) / 2 / rate;
  final net = (wall - loadMs).clamp(0, 1 << 30);
  return {
    'name': name,
    'speaker': speaker,
    'text': text,
    'instruct': ?instruct,
    'ref': ?refWav,
    'seed': seed,
    'temp': ?temp,
    'audioSec': audioSec.toStringAsFixed(2),
    'wallMs': wall,
    'netMs': net,
    'rtf': audioSec > 0 && loadMs > 0 ? (net / 1000 / audioSec).toStringAsFixed(2) : '-',
  };
}
