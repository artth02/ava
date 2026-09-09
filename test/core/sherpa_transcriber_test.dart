import 'dart:typed_data';

import 'package:ava/core/audio/sherpa_transcriber.dart';
import 'package:ava/core/audio/stt_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // No model folder is installed in CI / the test sandbox, so the recogniser
  // never builds — the transcriber must degrade quietly, never throw.
  test('not ready and returns empty when the model is absent', () async {
    final t = SherpaTranscriber(
      model: SttModel.sherpaTransducer,
      hotwords: 'GEAR :2.0',
    );
    addTearDown(t.dispose);

    expect(await t.isReady(), isFalse);
    expect(await t.transcribe(Uint8List(3200)), '');
    expect((await t.describe()).contains('sherpa'), isTrue);
  });
}
