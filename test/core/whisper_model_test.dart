import 'dart:io';

import 'package:ava/core/audio/whisper_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WhisperModelPref.fromId: legacy + unknown ids fall back to standard', () {
    expect(WhisperModelPref.fromId('fast'), WhisperModelPref.fast);
    expect(WhisperModelPref.fromId('accurate'), WhisperModelPref.accurate);
    expect(WhisperModelPref.fromId('standard'), WhisperModelPref.standard);
    expect(WhisperModelPref.fromId(null), WhisperModelPref.standard);
    // pre-English persisted values
    expect(WhisperModelPref.fromId('small'), WhisperModelPref.standard);
    expect(WhisperModelPref.fromId('turbo'), WhisperModelPref.standard);
  });

  test('fileToken maps to the .en ggml families', () {
    expect(WhisperModelPref.fast.fileToken, 'tiny.en');
    expect(WhisperModelPref.standard.fileToken, 'base.en');
    expect(WhisperModelPref.accurate.fileToken, 'small.en');
  });

  test('resolve picks the preferred .en family, else the best present',
      () async {
    final dir = Directory.systemTemp.createTempSync('ava-wm-rank');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/ggml-tiny.en.bin').writeAsBytesSync([0]);
    File('${dir.path}/ggml-base.en.bin').writeAsBytesSync([0]);
    File('${dir.path}/ggml-small.en.bin').writeAsBytesSync([0]);

    expect(await resolveWhisperModel(WhisperModelPref.fast, dirs: [dir.path]),
        endsWith('ggml-tiny.en.bin'));
    expect(await resolveWhisperModel(WhisperModelPref.standard, dirs: [dir.path]),
        endsWith('ggml-base.en.bin'));
    expect(await resolveWhisperModel(WhisperModelPref.accurate, dirs: [dir.path]),
        endsWith('ggml-small.en.bin'));

    // preference absent → best .en present wins over any multilingual leftover
    final only = Directory.systemTemp.createTempSync('ava-wm-fb');
    addTearDown(() => only.deleteSync(recursive: true));
    File('${only.path}/ggml-base.en.bin').writeAsBytesSync([0]);
    File('${only.path}/ggml-small.bin').writeAsBytesSync([0]);
    expect(await resolveWhisperModel(WhisperModelPref.fast, dirs: [only.path]),
        endsWith('ggml-base.en.bin'));
  });

  group('cleanWhisperText', () {
    test('strips [BLANK_AUDIO] and bracket noise', () {
      expect(cleanWhisperText(' [BLANK_AUDIO]'), '');
      expect(cleanWhisperText('[_TT_123] raise the gear'), 'raise the gear');
    });
    test('drops parenthetical sound-effect captions / bare punctuation', () {
      expect(cleanWhisperText('(blank_audio)'), '');
      expect(cleanWhisperText(' (dramatic music)'), '');
      expect(cleanWhisperText('(bell dings)'), '');
      expect(cleanWhisperText('  .  '), '');
    });
    test('keeps real text', () {
      expect(cleanWhisperText('  lower the landing gear  '),
          'lower the landing gear');
    });
  });

  group('filterWhisperText', () {
    test('nukes known English hallucinations, with/without punctuation', () {
      for (final g in ['Thank you.', 'thanks for watching', 'you', 'So',
        'Subtitles by the Amara.org community']) {
        expect(filterWhisperText(g), '', reason: g);
      }
    });
    test('leaves real commands alone', () {
      expect(filterWhisperText('Perseus raise the landing gear'),
          'Perseus raise the landing gear');
      // "thank you" as a substring of a real utterance is not nuked
      expect(filterWhisperText('ship thank you for the gear'),
          'ship thank you for the gear');
    });
    test('still strips bracket noise like cleanWhisperText', () {
      expect(filterWhisperText('[MÚSICA]'), '');
    });
  });

  test('whisperThreads is a sane positive number', () {
    final n = whisperThreads();
    expect(n, greaterThanOrEqualTo(1));
    expect(n, lessThanOrEqualTo(4)); // whisper.cpp's own default ceiling
  });

  test('resolveWhisperBinary returns null for a nonexistent tool', () async {
    expect(await resolveWhisperBinary('ava-not-a-real-binary-xyz'), isNull);
  });

  test('resolveWhisperModel returns null when no model is installed', () async {
    expect(
      await resolveWhisperModel(WhisperModelPref.standard, dirs: ['/no/dir']),
      isNull,
    );
  });

  test('preference picks the smallest matching (e.g. quantized) file', () async {
    final dir = Directory.systemTemp.createTempSync('ava-wm-q');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/ggml-base.en.bin').writeAsBytesSync(List.filled(2000, 0));
    File('${dir.path}/ggml-base.en-q5_1.bin')
        .writeAsBytesSync(List.filled(500, 0));

    expect(await resolveWhisperModel(WhisperModelPref.standard, dirs: [dir.path]),
        endsWith('ggml-base.en-q5_1.bin'));
  });
}
