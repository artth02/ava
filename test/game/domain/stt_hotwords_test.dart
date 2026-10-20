import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/stt_hotwords.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds an upper-cased, scored, deduped hotwords body', () {
    final body = buildSttHotwords(kIntentCatalog, ['ship', 'Perseus', 'percy']);
    final lines = body.split('\n');

    expect(lines, isNotEmpty);
    expect(lines.every((l) => l.contains(' :')), isTrue);
    expect(lines.every((l) => l == l.toUpperCase()), isTrue);
    expect(lines.toSet().length, lines.length, reason: 'no dupes');

    expect(lines, contains('SHIP :2.5'));
    expect(lines, contains('PERSEUS :2.5'));
    // a real catalogue keyword, boosted at the keyword score
    expect(body, contains('LANDING GEAR :2.0'));
  });

  test('tolerates an empty call-word list', () {
    expect(buildSttHotwords(kIntentCatalog, const []), isNotEmpty);
  });

  test('the app\'s whisper prompt is AVA and the jargon, nothing else', () {
    expect(whisperJargonPrompt(), 'AVA, ${kWhisperJargon.join(', ')}');
  });

  group('whisper vocabulary', () {
    test('uncommon ship words first, the jargon last; plain English left out', () {
      final words = whisperVocabulary(kIntentCatalog, ['ship', 'gladius', 'cutlass black', 'ava']);
      expect(words, containsAllInOrder(['Cutlass', 'Gladius', ...kWhisperJargon]));
      expect(words.last, kWhisperJargon.last);
      expect(words.map((w) => w.toLowerCase()),
          isNot(anyOf(contains('ship'), contains('ava'))));
    });

    test('the prompt opens on AVA, keeps the end, and stays within its length', () {
      final ships = [for (var i = 0; i < 300; i++) 'shipname$i'];
      final prompt = buildWhisperPrompt(kIntentCatalog, ships, maxChars: 300);
      expect(prompt, startsWith('AVA, '));
      expect(prompt.length, lessThanOrEqualTo(300));
      expect(prompt, endsWith(kWhisperJargon.last), reason: 'whisper keeps a long prompt\'s end');
    });
  });
}
