import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = FakeIntentParser();

  test('matches English keywords', () async {
    final i = await parser.parse('raise the landing gear now');
    expect(i.action, 'toggle_landing_gear');
    expect(i.isActionable, isTrue);
    expect(i.confidence, greaterThan(0.5));
  });

  test('prefers the longest keyword match', () async {
    final i = await parser.parse('run the flight ready sequence');
    expect(i.action, 'flight_ready');
  });

  test('recovers a mis-transcribed command (edit distance)', () async {
    final i = await parser.parse('lower the landing gears');
    expect(i.action, 'toggle_landing_gear');
    expect(i.confidence, greaterThan(0.5));
  });

  test('recovers a mis-transcribed command (phonetic vowel swap)', () async {
    final i = await parser.parse('engage the quantom drive');
    expect(i.action, anyOf('quantum_mode', 'quantum_jump'));
  });

  test('short-word slips are not false positives', () async {
    // "what" vs "chat", "is" vs any 2-letter keyword
    final i = await parser.parse('what is the price of quantanium');
    expect(i.isActionable, isFalse);
  });

  test('returns noop for unrelated text', () async {
    final i = await parser.parse('what is the price of quantanium');
    expect(i.isActionable, isFalse);
    expect(i.action, 'noop');
  });

  test('empty input is not actionable', () async {
    expect((await parser.parse('   ')).isActionable, isFalse);
  });
}
