import 'package:ava/domain/tts_test_phrases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('1-5 distinct, non-trivial sample phrases', () {
    expect(kTtsTestPhrases, isNotEmpty);
    expect(kTtsTestPhrases.length, lessThanOrEqualTo(5));
    expect(kTtsTestPhrases.every((s) => s.trim().length > 10), isTrue);
    expect(kTtsTestPhrases.toSet().length, kTtsTestPhrases.length);
  });
}
