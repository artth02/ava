import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the catalogue has voices and one default overall', () {
    expect(kTtsVoiceCatalog, isNotEmpty);
    expect(defaultVoice().isDefault, isTrue);
    expect(defaultVoice().id, 'en-US-AvaNeural'); // the first flagged default
  });

  test('every engine with catalogue voices has exactly one default', () {
    for (final engine in [TtsEngine.edge, TtsEngine.kokoro]) {
      final voices = kTtsVoiceCatalog.where((v) => v.engine == engine);
      expect(voices.where((v) => v.isDefault), hasLength(1),
          reason: engine.name);
    }
  });

  test('labels read "Name · note" — a middle dot, never a long dash', () {
    for (final v in kTtsVoiceCatalog) {
      expect(v.label, contains(' · '), reason: v.id);
      expect(v.label, isNot(contains('—')), reason: v.id);
    }
  });

  test('ships both an online (Edge) and an offline (Kokoro) voice', () {
    final engines = kTtsVoiceCatalog.map((v) => v.engine).toSet();
    expect(engines, containsAll([TtsEngine.edge, TtsEngine.kokoro]));
  });

  test('every voice speaks English, American or British', () {
    expect(
      kTtsVoiceCatalog.every((v) => v.languageTag == 'en-US' || v.languageTag == 'en-GB'),
      isTrue,
    );
  });

  test('both engines offer British voices', () {
    for (final engine in [TtsEngine.edge, TtsEngine.kokoro]) {
      final british = kTtsVoiceCatalog
          .where((v) => v.engine == engine && v.languageTag == 'en-GB');
      expect(british.length, greaterThanOrEqualTo(4), reason: engine.name);
      expect(british.any((v) => v.gender == VoiceGender.female), isTrue);
      expect(british.any((v) => v.gender == VoiceGender.male), isTrue);
    }
  });

  test('catalogueVoicesFor filters by engine, default first', () {
    for (final engine in [TtsEngine.edge, TtsEngine.kokoro]) {
      final voices = catalogueVoicesFor(engine);
      expect(voices, isNotEmpty);
      expect(voices.every((v) => v.engine == engine), isTrue);
      expect(voices.first.isDefault, isTrue, reason: engine.name);
    }
  });

  test('voiceById round-trips and rejects unknowns', () {
    expect(voiceById('en-US-AvaNeural')?.engine, TtsEngine.edge);
    expect(voiceById('bf_emma')?.languageTag, 'en-GB');
    expect(voiceById('nope'), isNull);
    expect(voiceById(null), isNull);
  });

  test('voice ids are unique', () {
    final ids = kTtsVoiceCatalog.map((v) => v.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  group('sameLanguage', () {
    test('ignores the region and the separator style', () {
      expect(sameLanguage('en-US', 'en-GB'), isTrue);
      expect(sameLanguage('en_GB', 'EN-us'), isTrue);
      expect(sameLanguage('en', 'en-AU'), isTrue);
    });

    test('tells different languages apart', () {
      expect(sameLanguage('en-GB', 'fr-FR'), isFalse);
      expect(sameLanguage('pt-BR', 'es-ES'), isFalse);
    });
  });
}
