import 'dart:io';

import 'package:ava/core/audio/stt_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('fromId: new ids, legacy migration, unknown → whisperStandard', () {
    expect(SttModel.fromId('whisperFast'), SttModel.whisperFast);
    expect(SttModel.fromId('whisperAccurate'), SttModel.whisperAccurate);
    expect(SttModel.fromId('sherpaMoonshine'), SttModel.sherpaMoonshine);
    expect(SttModel.fromId('sherpaTransducer'), SttModel.sherpaTransducer);

    // pre-sherpa persisted values
    for (final legacy in ['standard', 'base', 'turbo', 'fast', 'accurate',
      'small', null, 'garbage']) {
      final m = SttModel.fromId(legacy);
      if (legacy == 'fast') {
        expect(m, SttModel.whisperFast);
      } else if (legacy == 'accurate' || legacy == 'small') {
        expect(m, SttModel.whisperAccurate);
      } else {
        expect(m, SttModel.whisperStandard, reason: '$legacy');
      }
    }
  });

  test('engine + whisperPref mapping', () {
    expect(SttModel.whisperStandard.engine, SttEngine.whisper);
    expect(SttModel.sherpaMoonshine.engine, SttEngine.sherpa);
    expect(SttModel.whisperFast.whisperPref.name, 'fast');
    expect(SttModel.whisperAccurate.whisperPref.name, 'accurate');
    expect(SttModel.sherpaTransducer.supportsHotwords, isTrue);
    expect(SttModel.sherpaMoonshine.supportsHotwords, isFalse);
  });

  test('resolveSherpaDir finds a folder with tokens.txt', () async {
    final root = Directory.systemTemp.createTempSync('ava-sherpa');
    addTearDown(() => root.deleteSync(recursive: true));
    final dir = Directory(p.join(root.path, 'transducer'))..createSync();
    File(p.join(dir.path, 'tokens.txt')).writeAsStringSync('x');

    expect(
      await resolveSherpaDir(SttModel.sherpaTransducer, dirs: [root.path]),
      dir.path,
    );
    expect(
      await resolveSherpaDir(SttModel.sherpaMoonshine, dirs: [root.path]),
      isNull,
    );
    expect(
      await resolveSherpaDir(SttModel.whisperStandard, dirs: [root.path]),
      isNull,
    );
  });
}
