import 'package:ava/core/audio/whisper_model.dart';
import 'package:ava/core/audio/whisper_server_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('inferenceUri points at the chosen port', () {
    final m = WhisperServerManager(modelPref: WhisperModelPref.standard, port: 9911);
    expect(m.inferenceUri.toString(), 'http://127.0.0.1:9911/inference');
  });

  test('dispose is a safe no-op before ensureRunning', () async {
    final m = WhisperServerManager(modelPref: WhisperModelPref.fast);
    await m.dispose(); // must not throw
    expect(m.isReady, isFalse);
  });
}
