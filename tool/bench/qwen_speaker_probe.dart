/// The app's own Qwen path end to end on this machine: `QwenTtsSpeaker` and
/// `QwenServerManager` starting the real `tts-server` from an app-support
/// layout (`bin/qwen/tts-server.exe` unpacked from the engine zip, models in
/// `qwen/`), cloning the bundled reference, saying lines as the app would.
/// What it would play is saved in `reports/qwen/app-<n>.wav`; times go to
/// `reports/qwen_speaker_probe.json`.
///
///   AVA_QWEN_APP=(the app-support dir) flutter test tool/bench/qwen_speaker_probe.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/core/audio/qwen_files.dart';
import 'package:ava/core/audio/qwen_server_manager.dart';
import 'package:ava/core/audio/qwen_tts_speaker.dart';
import 'package:flutter_test/flutter_test.dart';

const _lines = [
  'Missile incoming! Brace! Brace!',
  'Gear down, boss. Try not to scratch the paint.',
  'Fuel at twenty percent, boss... that is not good. We need to land. Now.',
  'Arriving in ten seconds.',
];

void main() {
  final app = Platform.environment['AVA_QWEN_APP'];
  test('Qwen speaker on the real server', () async {
    final files = QwenFiles.locate(app!);
    expect(files, isNotNull, reason: 'program and models under $app');
    Directory('reports/qwen').createSync(recursive: true);
    final manager = QwenServerManager(
      files: () async => files,
      reference: () async => QwenReference(
        name: 'thursday',
        wav: File('assets/game/voices/thursday_ref.wav').readAsBytesSync(),
        text: 'Hull at fifty five percent, boss. I would stop doing that.',
      ),
      port: 8191,
    );
    var n = 0;
    final saved = <String>[];
    final speaker = QwenTtsSpeaker(
      manager: manager,
      installed: () async => true,
      playback: (wav, volume) async {
        final path = 'reports/qwen/app-${n++}.wav';
        File(path).writeAsBytesSync(wav);
        saved.add(path);
      },
    );
    final clock = Stopwatch()..start();
    final report = <Map<String, Object?>>[];
    try {
      for (final line in _lines) {
        final t0 = clock.elapsedMilliseconds;
        int? firstSound;
        await speaker.speak(line,
            voiceId: 'thursday',
            languageTag: 'en-GB',
            volume: 1,
            onStart: () => firstSound = clock.elapsedMilliseconds - t0);
        report.add({
          'line': line,
          'firstSoundMs': firstSound,
          'totalMs': clock.elapsedMilliseconds - t0,
          'files': List.of(saved),
        });
        saved.clear();
        stdout.writeln(report.last);
      }
    } finally {
      await speaker.dispose();
    }
    File('reports/qwen_speaker_probe.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
    expect(report.every((r) => r['firstSoundMs'] != null), isTrue);
  }, skip: app == null ? 'set AVA_QWEN_APP' : false, timeout: const Timeout(Duration(minutes: 5)));
}
