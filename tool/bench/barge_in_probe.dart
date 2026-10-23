/// Measures barge-in on this machine's real mic and speakers: does A.V.A's own
/// voice ever trip the gate, and how fast does talking over a reply stop it.
///
///   flutter run -d windows --release -t tool/bench/barge_in_probe.dart
///
/// From the project root, with the Kokoro model installed (Voice settings) and
/// `reports/bench_wavs` made (`tool/bench/make_tts_clips.ps1`). It plays audio
/// out loud for about two minutes; keep the room quiet and don't talk.
///
///  1. **Silence** ([_silentRuns] runs): a long Kokoro reply at the reply
///     volume with the gate up and nobody talking. Every barge-in and every
///     segment the VAD hands on would be A.V.A hearing itself; the run passes
///     with none. Records how loud A.V.A reached the mic and how much headroom
///     the gate kept over it.
///  2. **Talk-over** ([_talkOverRuns] runs): the same reply, quieter, and a
///     bench clip (a synthetic voice saying a command) played over it at full
///     volume a few seconds in, as a stand-in pilot. Times the clip's start to
///     the barge-in, and the barge-in to the speaker having stopped. The
///     clip's own output latency is counted in, so a real pilot is a little
///     faster than this. On a headset the stand-in never reaches the mic: then
///     this phase says so and only the silence phase is meaningful.
///
/// `AVA_REPLY_VOLUME` (default 1.0) and `AVA_TALKOVER_VOLUME` (default 0.3,
/// the reply under the stand-in pilot) from the environment or
/// `--dart-define`. Writes `reports/barge_in_probe.json`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/kokoro_tts_speaker.dart';
import 'package:ava/core/audio/record_microphone_service.dart';
import 'package:ava/core/audio/spoken_reply_player.dart';
import 'package:ava/core/audio/tts_speaker.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _silentRuns = 2;
const _talkOverRuns = 6;

/// About 40 s of Kokoro: long enough to cross every kind of sentence a lore
/// answer has (numbers, names, lists).
const _longReply =
    'The Aegis Gladius is a light fighter with a crew of one. It carries three '
    'size three gun mounts, a size one shield generator and a size one quantum '
    'drive, and it tops out at two hundred and twenty metres per second in '
    'standard flight. You can buy it at New Deal in Lorville, in Stanton, or '
    'rent it at Astro Armada on Area Eighteen. Pilots like it for its agility: '
    'it pitches at seventy five degrees per second and rolls at two hundred and '
    'twenty. Its shields hold about eight thousand points, and its hull takes '
    'another six thousand. If you want more firepower, the Panther repeater is '
    'the most common upgrade, at around three thousand two hundred credits '
    'each, sold at Centermass in Area Eighteen and at Port Olisar. For longer '
    'trips, swap the quantum drive for an Atlas, which spools faster and '
    'reaches two hundred megametres per second. That is everything I have on '
    'the Gladius for now. Ask me about its loadout or where to sell its parts.';

String _setting(String key, String defined) =>
    Platform.environment[key] ?? defined;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Text('Measuring barge-in… keep quiet, see console.'),
      ),
    ),
  );
  unawaited(_run());
}

void _out(String s) => stderr.writeln(s);

Future<void> _run() async {
  var code = 0;
  final report = <String, Object?>{};
  try {
    await _probe(report);
  } catch (e, st) {
    _out('[barge_in_probe] FAILED: $e\n$st');
    report['error'] = '$e';
    code = 1;
  }
  Directory('reports').createSync(recursive: true);
  File(
    'reports/barge_in_probe.json',
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  _out('[barge_in_probe] wrote reports/barge_in_probe.json');
  exit(code);
}

Future<void> _probe(Map<String, Object?> report) async {
  final replyVolume = double.parse(
    _setting(
      'AVA_REPLY_VOLUME',
      const String.fromEnvironment('AVA_REPLY_VOLUME', defaultValue: '1.0'),
    ),
  );
  final talkOverVolume = double.parse(
    _setting(
      'AVA_TALKOVER_VOLUME',
      const String.fromEnvironment('AVA_TALKOVER_VOLUME', defaultValue: '0.3'),
    ),
  );
  final appSupport = (await getApplicationSupportDirectory()).path;
  final log = ConsoleLog();
  final clips =
      Directory('reports/bench_wavs')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.wav'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (clips.isEmpty) {
    throw StateError('no reports/bench_wavs/*.wav: run make_tts_clips.ps1');
  }

  final mic = RecordMicrophoneService(log: log);
  if (!await mic.hasPermission(request: true)) {
    throw StateError('no microphone permission');
  }
  // Any segment the VAD hands on counts: what it says doesn't matter here.
  final stt = FakeSpeechTranscriber(fallback: 'heard');
  final listener = VoiceListener(mic: mic, transcriber: stt, log: log);
  final speaker = KokoroTtsSpeaker(
    log: log,
    modelDir: () async => p.join(appSupport, 'kokoro'),
  );
  if (!await speaker.isAvailable()) {
    throw StateError('Kokoro model not installed in $appSupport/kokoro');
  }
  final player = SpokenReplyPlayer(listener: listener, log: log);
  final events = <(Duration, VoiceEvent)>[];
  final clock = Stopwatch()..start();
  listener.events.listen((e) => events.add((clock.elapsed, e)));
  final levels = <double>[];
  listener.levels.listen(levels.add);

  // The mic the app is set to (Voice settings), else the system default.
  final prefs = await SharedPreferences.getInstance();
  final deviceId = Platform.environment['AVA_MIC_DEVICE'] ??
      prefs.getString('audio.input.deviceId');
  report['micDevice'] = deviceId ?? 'system default';
  _out('[barge_in_probe] mic: ${report['micDevice']}');
  await listener.start(deviceId: deviceId);
  // Warm the model and let the VAD learn the room.
  _out('[barge_in_probe] loading Kokoro, learning the room (3 s)…');
  await speaker.speak(
    'Ready.',
    voiceId: 'af_heart',
    languageTag: 'en-US',
    volume: 0,
  );
  await Future<void>.delayed(const Duration(seconds: 3));

  ReplyLine line(double volume) => (
    text: _longReply,
    voiceId: 'af_heart',
    languageTag: 'en-US',
    volume: volume,
    speed: 1.0,
    pitch: 0.0,
  );

  // 1. Silence.
  final silent = <Map<String, Object?>>[];
  for (var run = 1; run <= _silentRuns; run++) {
    events.clear();
    levels.clear();
    final sttBefore = stt.calls.length;
    final started = clock.elapsed;
    _out('[barge_in_probe] silence run $run: long reply, nobody talking…');
    final outcome = await player.play(
      speaker,
      line(replyVolume),
      bargeIn: true,
    );
    final bargeIns = events.where((e) => e.$2 is VoiceBargeIn).length;
    // Segments the VAD closed during the reply and the 2 s after it.
    await Future<void>.delayed(const Duration(seconds: 2));
    final segments = stt.calls.length - sttBefore;
    final gate = _lastGate(listener);
    final result = {
      'outcome': outcome.name,
      'seconds': ((clock.elapsed - started).inMilliseconds / 1000),
      'bargeIns': bargeIns,
      'segments': segments,
      'peakMicLevel': levels.isEmpty ? 0 : levels.reduce(math.max),
      ...gate,
      'pass': bargeIns == 0 && segments == 0,
    };
    _out('  $result');
    silent.add(result);
  }
  report['silence'] = silent;

  // 2. Talk-over.
  final talk = <Map<String, Object?>>[];
  final rng = math.Random(7);
  final pilot = AudioPlayer();
  for (var run = 1; run <= _talkOverRuns; run++) {
    events.clear();
    final clip = clips[run % clips.length];
    final delay = Duration(milliseconds: 2500 + rng.nextInt(2500));
    _out(
      '[barge_in_probe] talk-over run $run: ${p.basename(clip.path)} '
      'after ${delay.inMilliseconds} ms…',
    );
    Duration? clipAt;
    var audible = false;
    final spoken = player.play(
      _OnStart(speaker, () {
        audible = true;
        unawaited(
          Future<void>.delayed(delay).then((_) async {
            if (!audible) return;
            await pilot.play(DeviceFileSource(clip.absolute.path), volume: 1.0);
            clipAt = clock.elapsed;
          }),
        );
      }),
      line(talkOverVolume),
      bargeIn: true,
    );
    final outcome = await spoken;
    final stoppedAt = clock.elapsed;
    audible = false;
    await pilot.stop();
    final bargeIn = events
        .where((e) => e.$2 is VoiceBargeIn)
        .map((e) => e.$1)
        .firstOrNull;
    final at = clipAt;
    final result = <String, Object?>{
      'clip': p.basename(clip.path),
      ..._lastGate(listener),
      'firedAtFrame': listener.lastGate?.firedAtFrame,
      'calibratingAtFire': listener.lastGate?.isCalibrating,
      'outcome': outcome.name,
      if (bargeIn != null && at != null)
        'detectMs': (bargeIn - at).inMilliseconds,
      if (bargeIn != null) 'stopMs': (stoppedAt - bargeIn).inMilliseconds,
      if (bargeIn != null && at != null)
        'totalMs': (stoppedAt - at).inMilliseconds,
      if (bargeIn != null && at == null) 'note': 'fired before the clip',
    };
    _out('  $result');
    talk.add(result);
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  report['talkOver'] = talk;
  final totals = [
    for (final r in talk)
      if (r['totalMs'] case final int ms) ms,
  ]..sort();
  report['summary'] = {
    'replyVolume': replyVolume,
    'talkOverVolume': talkOverVolume,
    'silencePass': silent.every((r) => r['pass'] == true),
    'talkOverStopped': totals.length,
    'talkOverRuns': talk.length,
    if (totals.isNotEmpty) 'totalMsMedian': totals[totals.length ~/ 2],
    if (totals.isNotEmpty) 'totalMsMax': totals.last,
  };
  _out('[barge_in_probe] ${report['summary']}');
  await pilot.dispose();
  await listener.dispose();
  await speaker.dispose();
}

/// What the reply's gate measured: A.V.A's loudest at the mic while
/// calibrating and once armed, against the gate.
Map<String, Object?> _lastGate(VoiceListener listener) {
  final g = listener.lastGate;
  if (g == null) return const {};
  return {
    'echoPeak': g.echoPeak,
    'threshold': g.threshold,
    'loudestArmed': g.loudestArmed,
    'headroom': g.loudestArmed == 0 ? null : g.threshold / g.loudestArmed,
  };
}

/// Wraps a speaker to run [hook] when its audio starts, as well as the
/// player's own `onStart`.
class _OnStart implements TtsSpeaker {
  _OnStart(this.inner, this.hook);

  final TtsSpeaker inner;
  final void Function() hook;

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  }) => inner.speak(
    text,
    voiceId: voiceId,
    languageTag: languageTag,
    volume: volume,
    speed: speed,
    pitch: pitch,
    onStart: () {
      onStart?.call();
      hook();
    },
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');

  @override
  Future<void> stop() => inner.stop();

  @override
  Future<void> setVolume(double volume) => inner.setVolume(volume);
}
