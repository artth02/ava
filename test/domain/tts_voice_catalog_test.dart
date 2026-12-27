import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the catalogue has voices and exactly one default, the British Emma', () {
    expect(kTtsVoiceCatalog, isNotEmpty);
    expect(kTtsVoiceCatalog.where((v) => v.isDefault), hasLength(1));
    expect(defaultVoice().id, 'bf_emma');
  });

  test('every voice is a Kokoro voicepack (no online or OS voices), but Thursday', () {
    for (final v in kTtsVoiceCatalog.where((v) => v.engine == TtsEngine.kokoro)) {
      expect(v.id, matches(RegExp(r'^[ab][fm]_[a-z]+$')), reason: v.id);
    }
    expect(kTtsVoiceCatalog.where((v) => v.engine == TtsEngine.qwen).map((v) => v.id),
        [kQwenThursdayVoiceId]);
  });

  test('labels read "Name · note" — a middle dot, never a long dash', () {
    for (final v in kTtsVoiceCatalog) {
      expect(v.label, contains(' · '), reason: v.id);
      expect(v.label, isNot(contains('—')), reason: v.id);
    }
  });

  test('every voice speaks English, American or British', () {
    expect(
      kTtsVoiceCatalog.every((v) => v.languageTag == 'en-US' || v.languageTag == 'en-GB'),
      isTrue,
    );
  });

  test('British voices of both genders', () {
    final british = kTtsVoiceCatalog.where((v) => v.languageTag == 'en-GB');
    expect(british.length, greaterThanOrEqualTo(4));
    expect(british.any((v) => v.gender == VoiceGender.female), isTrue);
    expect(british.any((v) => v.gender == VoiceGender.male), isTrue);
  });

  test('voiceById round-trips and rejects unknowns', () {
    expect(voiceById('bf_emma')?.languageTag, 'en-GB');
    expect(voiceById('en-US-AvaNeural'), isNull, reason: 'Edge is gone');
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
