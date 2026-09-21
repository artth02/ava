import 'package:ava/core/audio/kokoro_speakers.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:ava/domain/tts_voice_presets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('there is a default preset first, and the ids are unique', () {
    expect(kVoicePresets.first.id, 'default');
    final ids = kVoicePresets.map((p) => p.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('every preset speaks with a Kokoro voice that exists and can be rendered',
      () {
    for (final p in kVoicePresets) {
      final voice = voiceById(p.voiceId);
      expect(voice, isNotNull, reason: '${p.id}: ${p.voiceId} not in the catalogue');
      expect(voice!.engine, TtsEngine.kokoro, reason: p.id);
      expect(kKokoroSpeakerIds, contains(p.voiceId), reason: p.id);
    }
  });

  test('every preset stays inside the speed and pitch ranges', () {
    for (final p in kVoicePresets) {
      expect(p.speed, inInclusiveRange(kTtsSpeedMin, kTtsSpeedMax), reason: p.id);
      expect(p.pitch, inInclusiveRange(kTtsPitchMin, kTtsPitchMax), reason: p.id);
    }
  });

  test('the tuned presets are female voices, slower and deeper than natural', () {
    for (final id in ['commanding', 'velvet', 'ironVelvet']) {
      final p = kVoicePresets.firstWhere((p) => p.id == id);
      expect(voiceById(p.voiceId)!.gender, VoiceGender.female, reason: id);
      expect(p.speed, lessThan(1.0), reason: id);
      expect(p.pitch, lessThan(0.0), reason: id);
    }
  });

  group('presetFor', () {
    test('finds the preset that exactly describes the settings', () {
      for (final p in kVoicePresets) {
        expect(presetFor(p.voiceId, p.speed, p.pitch)?.id, p.id);
      }
    });

    test('is null ("Custom") as soon as any one of the three differs', () {
      final p = kVoicePresets.firstWhere((p) => p.id == 'velvet');
      expect(presetFor(p.voiceId, p.speed + 0.05, p.pitch), isNull);
      expect(presetFor(p.voiceId, p.speed, p.pitch + 0.5), isNull);
      expect(presetFor('af_sky', p.speed, p.pitch), isNull);
    });
  });
}
