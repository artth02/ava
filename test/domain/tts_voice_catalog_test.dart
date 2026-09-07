import 'package:ava/domain/entities/assistant_language.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every assistant language has voices and exactly one default', () {
    for (final lang in AssistantLanguage.values) {
      final voices = voicesFor(lang.tag).toList();
      expect(voices, isNotEmpty, reason: lang.tag);
      expect(voices.where((v) => v.isDefault).length, 1, reason: lang.tag);
      expect(defaultVoiceFor(lang.tag).isDefault, isTrue);
    }
  });

  test('each language ships both an online and an offline voice', () {
    for (final lang in AssistantLanguage.values) {
      final engines = voicesFor(lang.tag).map((v) => v.engine).toSet();
      expect(engines, containsAll([TtsEngine.edge, TtsEngine.kokoro]),
          reason: lang.tag);
    }
  });

  test('voiceById round-trips and rejects unknowns', () {
    expect(voiceById('pt-BR-FranciscaNeural')?.languageTag, 'pt-BR');
    expect(voiceById('nope'), isNull);
    expect(voiceById(null), isNull);
  });

  test('voice ids are unique', () {
    final ids = kTtsVoiceCatalog.map((v) => v.id).toList();
    expect(ids.toSet().length, ids.length);
  });
}
