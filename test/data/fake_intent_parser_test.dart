import 'package:ava/data/intent/fake_intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = FakeIntentParser();

  test('matches English keywords', () async {
    final i = await parser.parse('raise the landing gear now');
    expect(i.action, 'toggle_landing_gear');
    expect(i.isActionable, isTrue);
    expect(i.confidence, greaterThan(0.5));
  });

  test('matches Portuguese keywords', () async {
    final i = await parser.parse('baixa o trem de pouso');
    expect(i.action, 'toggle_landing_gear');
  });

  test('prefers the longest keyword match', () async {
    final i = await parser.parse('run the flight ready sequence');
    expect(i.action, 'flight_ready');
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
