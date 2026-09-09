import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalogue has voices and exactly one overall default', () {
    expect(kTtsVoiceCatalog, isNotEmpty);
    expect(kTtsVoiceCatalog.where((v) => v.isDefault).length, 1);
    expect(defaultVoice().isDefault, isTrue);
    expect(kTtsVoiceCatalog.every((v) => v.languageTag == 'en-US'), isTrue);
  });

  test('ships both an online (Edge) and an offline (Kokoro) voice', () {
    final engines = kTtsVoiceCatalog.map((v) => v.engine).toSet();
    expect(engines, containsAll([TtsEngine.edge, TtsEngine.kokoro]));
  });

  test('catalogueVoicesFor filters by engine, default first', () {
    final edge = catalogueVoicesFor(TtsEngine.edge);
    expect(edge, isNotEmpty);
    expect(edge.every((v) => v.engine == TtsEngine.edge), isTrue);
    expect(edge.first.isDefault, isTrue);
  });

  test('voiceById round-trips and rejects unknowns', () {
    expect(voiceById('en-US-AvaNeural')?.engine, TtsEngine.edge);
    expect(voiceById('nope'), isNull);
    expect(voiceById(null), isNull);
  });

  test('voice ids are unique', () {
    final ids = kTtsVoiceCatalog.map((v) => v.id).toList();
    expect(ids.toSet().length, ids.length);
  });
}
