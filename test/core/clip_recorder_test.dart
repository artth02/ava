import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/clip_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ava_clips_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('off unless AVA_SAVE_CLIPS is defined', () {
    expect(ClipRecorder.fromEnvironment(), isNull);
  });

  test('each utterance becomes a WAV and an unverified manifest entry', () async {
    final rec = ClipRecorder(dir);
    final pcm = Uint8List(3200); // 0.1 s of silence
    await Future.wait([rec.save(pcm, 'launch chef'), rec.save(pcm, '')]);

    final wavs = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.wav')).toList();
    expect(wavs, hasLength(2));
    expect(String.fromCharCodes(wavs.first.readAsBytesSync().sublist(0, 4)), 'RIFF');

    final manifest = jsonDecode(File('${dir.path}/manifest.json').readAsStringSync()) as Map;
    expect(manifest, hasLength(2), reason: 'saves run one at a time, none lost');
    final entries = manifest.values.cast<Map>();
    expect(entries.map((e) => e['heard']), containsAll(['launch chef', '']));
    for (final e in entries) {
      expect(e['transcript'], e['heard'], reason: 'to be corrected by hand');
      expect(e['verified'], isFalse);
      expect(e.containsKey('action'), isTrue);
    }
  });

  test('a folder that cannot be written is logged, never thrown', () async {
    final file = File('${dir.path}/not_a_dir')..writeAsStringSync('x');
    await expectLater(ClipRecorder(Directory(file.path)).save(Uint8List(2), 'x'), completes);
  });
}
