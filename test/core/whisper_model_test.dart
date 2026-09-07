import 'dart:io';

import 'package:ava/core/audio/whisper_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WhisperModelPref.fromId maps ids and defaults to auto', () {
    expect(WhisperModelPref.fromId('tiny'), WhisperModelPref.tiny);
    expect(WhisperModelPref.fromId('base'), WhisperModelPref.base);
    expect(WhisperModelPref.fromId('small'), WhisperModelPref.small);
    expect(WhisperModelPref.fromId('turbo'), WhisperModelPref.turbo);
    expect(WhisperModelPref.fromId(null), WhisperModelPref.auto);
    expect(WhisperModelPref.fromId('weird'), WhisperModelPref.auto);
  });

  test('beamSize: greedy on tiny, beam search elsewhere', () {
    expect(WhisperModelPref.tiny.beamSize, 1);
    expect(WhisperModelPref.base.beamSize, 5);
    expect(WhisperModelPref.small.beamSize, 5);
    expect(WhisperModelPref.turbo.beamSize, 2);
  });

  test('auto ranks turbo/large above smaller models', () async {
    final dir = Directory.systemTemp.createTempSync('ava-wm-rank');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/ggml-tiny.bin').writeAsBytesSync([0]);
    File('${dir.path}/ggml-small.bin').writeAsBytesSync([0]);
    File('${dir.path}/ggml-large-v3-turbo.bin').writeAsBytesSync([0]);

    expect(await resolveWhisperModel(WhisperModelPref.auto, dirs: [dir.path]),
        endsWith('ggml-large-v3-turbo.bin'));
    expect(await resolveWhisperModel(WhisperModelPref.small, dirs: [dir.path]),
        endsWith('ggml-small.bin'));
  });

  group('cleanWhisperText', () {
    test('strips [BLANK_AUDIO] and bracket noise', () {
      expect(cleanWhisperText(' [BLANK_AUDIO]'), '');
      expect(cleanWhisperText('[_TT_123] raise the gear'), 'raise the gear');
    });
    test('drops (blank_audio) / bare punctuation', () {
      expect(cleanWhisperText('(blank_audio)'), '');
      expect(cleanWhisperText('  .  '), '');
    });
    test('keeps real text', () {
      expect(cleanWhisperText('  lower the landing gear  '),
          'lower the landing gear');
    });
  });

  test('whisperThreads is a sane positive number', () {
    final n = whisperThreads();
    expect(n, greaterThanOrEqualTo(1));
    expect(n, lessThanOrEqualTo(16));
  });

  test('resolveWhisperBinary returns null for a nonexistent tool', () async {
    expect(await resolveWhisperBinary('ava-not-a-real-binary-xyz'), isNull);
  });

  test('resolveWhisperModel honours preference then falls back to rank',
      () async {
    final dir = Directory.systemTemp.createTempSync('ava-wm');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/ggml-tiny.bin').writeAsBytesSync([0]);
    File('${dir.path}/ggml-base.bin').writeAsBytesSync([0]);

    final tiny = await resolveWhisperModel(WhisperModelPref.tiny, dirs: [dir.path]);
    expect(tiny, endsWith('ggml-tiny.bin'));

    final base = await resolveWhisperModel(WhisperModelPref.base, dirs: [dir.path]);
    expect(base, endsWith('ggml-base.bin'));

    // auto ranks base above tiny
    final auto = await resolveWhisperModel(WhisperModelPref.auto, dirs: [dir.path]);
    expect(auto, endsWith('ggml-base.bin'));

    // preference misses → still returns something (ranked)
    final only = Directory.systemTemp.createTempSync('ava-wm2');
    addTearDown(() => only.deleteSync(recursive: true));
    File('${only.path}/ggml-tiny.bin').writeAsBytesSync([0]);
    expect(await resolveWhisperModel(WhisperModelPref.base, dirs: [only.path]),
        endsWith('ggml-tiny.bin'));

    expect(await resolveWhisperModel(WhisperModelPref.auto, dirs: ['/no/dir']),
        isNull);
  });
}
